import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../error/app_exception.dart';

/// Length of an SNTP packet, in bytes.
const int _sntpPacketLength = 48;

/// Standard SNTP server port.
const int _sntpPort = 123;

/// Seconds between the NTP epoch (1900-01-01) and the Unix epoch (1970-01-01).
const int _ntpEpochOffsetSeconds = 2208988800;

/// Offsets larger than this are treated as a broken server response.
const Duration _maximumPlausibleOffset = Duration(days: 3650);

/// Successful result of a single SNTP exchange.
final class SntpResponse extends Equatable {
  const SntpResponse({
    required this.offset,
    required this.delay,
    required this.roundTrip,
    required this.stratum,
    required this.server,
    this.referenceId,
  });

  /// Estimated `server time - device time`.
  final Duration offset;

  /// NTP round-trip delay: `(t4 - t1) - (t3 - t2)`.
  final Duration delay;

  /// Raw exchange duration `t4 - t1`.
  final Duration roundTrip;

  /// Server stratum (1..15).
  final int stratum;

  /// Host name that produced this response.
  final String server;

  /// Reference identifier reported by the server, as hexadecimal bytes.
  final String? referenceId;

  @override
  List<Object?> get props => <Object?>[
    offset,
    delay,
    roundTrip,
    stratum,
    server,
    referenceId,
  ];

  @override
  bool get stringify => false;
}

/// Sends an SNTP request to [host] and returns the raw response.
///
/// Implementations must return `null` for timeouts, DNS failures, socket
/// errors, and malformed datagrams shorter than 48 bytes.
abstract interface class SntpTransport {
  Future<Uint8List?> exchange(
    String host,
    Uint8List request, {
    required Duration timeout,
  });
}

/// [SntpTransport] using a one-shot UDP socket (`dart:io` only).
final class UdpSntpTransport implements SntpTransport {
  const UdpSntpTransport();

  @override
  Future<Uint8List?> exchange(
    String host,
    Uint8List request, {
    required Duration timeout,
  }) async {
    if (request.length != _sntpPacketLength) {
      return null;
    }
    final Stopwatch stopwatch = Stopwatch()..start();
    final Completer<Uint8List?> completer = Completer<Uint8List?>();
    RawDatagramSocket? socket;
    StreamSubscription<RawSocketEvent>? subscription;
    Timer? timer;
    try {
      final List<InternetAddress> addresses = await InternetAddress.lookup(
        host,
        type: InternetAddressType.IPv4,
      ).timeout(timeout);
      if (addresses.isEmpty) {
        return null;
      }
      final RawDatagramSocket bound = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        0,
      );
      socket = bound;
      subscription = bound.listen(
        (RawSocketEvent event) {
          if (event != RawSocketEvent.read &&
              event != RawSocketEvent.readClosed) {
            return;
          }
          Datagram? datagram;
          while ((datagram = bound.receive()) != null) {
            final Uint8List data = datagram!.data;
            if (data.length >= _sntpPacketLength) {
              if (!completer.isCompleted) {
                completer.complete(
                  Uint8List.fromList(data.sublist(0, _sntpPacketLength)),
                );
              }
              return;
            }
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!completer.isCompleted) {
            completer.complete(null);
          }
        },
        onDone: () {
          if (!completer.isCompleted) {
            completer.complete(null);
          }
        },
        cancelOnError: true,
      );
      bound.send(request, addresses.first, _sntpPort);
      final Duration remaining = timeout - stopwatch.elapsed;
      if (remaining <= Duration.zero) {
        return null;
      }
      timer = Timer(remaining, () {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      });
      return await completer.future;
    } on SocketException {
      return null;
    } on TimeoutException {
      return null;
    } finally {
      timer?.cancel();
      await subscription?.cancel();
      socket?.close();
    }
  }
}

/// Abstraction used by [TimeSource] to obtain a synchronized time offset.
abstract interface class TimeSyncProvider {
  Future<SntpResponse> fetch();
}

/// Minimal SNTP v4 client.
///
/// Servers are queried sequentially. Every exchange is bounded by [timeout],
/// and the response with the smallest NTP delay wins (first one on ties).
/// All failures surface as [TimeSyncException] with a stable, non-secret code.
final class SntpClient implements TimeSyncProvider {
  SntpClient({
    List<String> servers = const <String>[
      'pool.ntp.org',
      'time.google.com',
      'time.cloudflare.com',
    ],
    SntpTransport? transport,
    DateTime Function()? wallClock,
    this.timeout = const Duration(seconds: 2),
  }) : servers = List<String>.unmodifiable(servers),
       _transport = transport ?? const UdpSntpTransport(),
       _wallClock = wallClock ?? DateTime.now;

  /// Servers queried in order.
  final List<String> servers;

  /// Maximum duration of each individual exchange.
  final Duration timeout;

  final SntpTransport _transport;
  final DateTime Function() _wallClock;

  @override
  Future<SntpResponse> fetch() async {
    SntpResponse? best;
    bool sawInvalidResponse = false;
    for (final String server in servers) {
      final Uint8List request = _buildRequest();
      final int t1 = _wallClock().toUtc().microsecondsSinceEpoch;
      Uint8List? raw;
      try {
        raw = await _transport.exchange(server, request, timeout: timeout);
      } catch (_) {
        raw = null;
      }
      final int t4 = _wallClock().toUtc().microsecondsSinceEpoch;
      if (raw == null) {
        continue;
      }
      try {
        final SntpResponse candidate = _decodeResponse(
          server: server,
          raw: raw,
          t1Microseconds: t1,
          t4Microseconds: t4,
        );
        if (best == null || candidate.delay < best.delay) {
          best = candidate;
        }
      } on _InvalidSntpResponse {
        sawInvalidResponse = true;
      }
    }
    if (best != null) {
      return best;
    }
    throw TimeSyncException(
      sawInvalidResponse ? 'sntp_invalid_response' : 'sntp_unreachable',
    );
  }

  static Uint8List _buildRequest() {
    final Uint8List request = Uint8List(_sntpPacketLength);
    // LI = 0, VN = 4, Mode = 3 (client).
    request[0] = 0x23;
    return request;
  }

  static SntpResponse _decodeResponse({
    required String server,
    required Uint8List raw,
    required int t1Microseconds,
    required int t4Microseconds,
  }) {
    if (raw.length < _sntpPacketLength) {
      throw const _InvalidSntpResponse();
    }
    final int leapIndicator = raw[0] >> 6;
    final int mode = raw[0] & 0x07;
    final int stratum = raw[1];
    if (leapIndicator == 3 || mode != 4 || stratum == 0 || stratum > 15) {
      throw const _InvalidSntpResponse();
    }
    final int receiveSeconds = _readUint32(raw, 32);
    final int receiveFraction = _readUint32(raw, 36);
    final int transmitSeconds = _readUint32(raw, 40);
    final int transmitFraction = _readUint32(raw, 44);
    if (transmitSeconds == 0 && transmitFraction == 0) {
      throw const _InvalidSntpResponse();
    }
    final int t2 = _timestampToEpochMicroseconds(
      receiveSeconds,
      receiveFraction,
    );
    final int t3 = _timestampToEpochMicroseconds(
      transmitSeconds,
      transmitFraction,
    );
    final int offsetMicroseconds =
        ((t2 - t1Microseconds) + (t3 - t4Microseconds)) ~/ 2;
    final int delayMicroseconds = (t4Microseconds - t1Microseconds) - (t3 - t2);
    if (delayMicroseconds < 0 ||
        offsetMicroseconds.abs() > _maximumPlausibleOffset.inMicroseconds) {
      throw const _InvalidSntpResponse();
    }
    return SntpResponse(
      offset: Duration(microseconds: offsetMicroseconds),
      delay: Duration(microseconds: delayMicroseconds),
      roundTrip: Duration(microseconds: t4Microseconds - t1Microseconds),
      stratum: stratum,
      server: server,
      referenceId: _formatReferenceId(raw),
    );
  }

  static int _readUint32(Uint8List bytes, int offset) {
    return (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
  }

  static int _timestampToEpochMicroseconds(int seconds, int fraction) {
    if (seconds == 0 && fraction == 0) {
      return 0;
    }
    final int fractionMicroseconds = (fraction * 1000000 / 0x100000000).round();
    return (seconds - _ntpEpochOffsetSeconds) * 1000000 + fractionMicroseconds;
  }

  static String _formatReferenceId(Uint8List raw) {
    final StringBuffer buffer = StringBuffer();
    for (int index = 12; index < 16; index++) {
      buffer.write(raw[index].toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}

final class _InvalidSntpResponse implements Exception {
  const _InvalidSntpResponse();
}
