import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/core/time/sntp_client.dart';

const int _ntpEpochOffsetSeconds = 2208988800;

final DateTime _baseUtc = DateTime.utc(2025, 1, 1, 12);

final class _TestWallClock {
  _TestWallClock(this.value);

  DateTime value;

  DateTime now() => value;
}

final class _ServerPlan {
  const _ServerPlan({
    required this.offset,
    required this.roundTrip,
    required this.processing,
  });

  final Duration offset;
  final Duration roundTrip;
  final Duration processing;
}

/// Simulates a server whose clock is [offset] ahead of the client.
///
/// The client reads t1 before calling and t4 after the call returns, so the
/// transport advances the shared wall clock by [roundTrip] to emulate a real
/// exchange while writing t2/t3 relative to the starting instant.
final class _SimulatedTransport implements SntpTransport {
  _SimulatedTransport(this.clock, this.plans);

  final _TestWallClock clock;
  final Map<String, _ServerPlan> plans;
  final List<String> hosts = <String>[];
  final List<Uint8List> requests = <Uint8List>[];

  @override
  Future<Uint8List?> exchange(
    String host,
    Uint8List request, {
    required Duration timeout,
  }) async {
    hosts.add(host);
    requests.add(Uint8List.fromList(request));
    final _ServerPlan? plan = plans[host];
    if (plan == null) {
      return null;
    }
    final DateTime start = clock.value;
    final int oneWayMicroseconds =
        (plan.roundTrip - plan.processing).inMicroseconds ~/ 2;
    final DateTime receive = start
        .add(Duration(microseconds: oneWayMicroseconds))
        .add(plan.offset);
    final DateTime transmit = receive.add(plan.processing);
    clock.value = start.add(plan.roundTrip);
    return buildNtpResponse(receive: receive, transmit: transmit);
  }
}

final class _StaticTransport implements SntpTransport {
  _StaticTransport(this.packet);

  final Uint8List? packet;

  @override
  Future<Uint8List?> exchange(
    String host,
    Uint8List request, {
    required Duration timeout,
  }) async {
    final Uint8List? current = packet;
    return current == null ? null : Uint8List.fromList(current);
  }
}

Uint8List buildNtpResponse({
  required DateTime receive,
  required DateTime transmit,
  int leapIndicator = 0,
  int version = 4,
  int mode = 4,
  int stratum = 2,
  List<int> referenceId = const <int>[0xc0, 0x00, 0x02, 0x01],
}) {
  final Uint8List bytes = Uint8List(48);
  bytes[0] =
      ((leapIndicator & 0x03) << 6) | ((version & 0x07) << 3) | (mode & 0x07);
  bytes[1] = stratum;
  bytes.setRange(12, 16, referenceId);
  _writeTimestamp(bytes, 32, receive);
  _writeTimestamp(bytes, 40, transmit);
  return bytes;
}

void _writeTimestamp(Uint8List buffer, int offset, DateTime value) {
  final int epochMicroseconds = value.toUtc().microsecondsSinceEpoch;
  final int seconds = epochMicroseconds ~/ 1000000 + _ntpEpochOffsetSeconds;
  final int fractionMicroseconds = epochMicroseconds % 1000000;
  final int fraction = (fractionMicroseconds * 0x100000000 / 1000000).round();
  final ByteData data = ByteData.sublistView(buffer);
  data.setUint32(offset, seconds, Endian.big);
  data.setUint32(offset + 4, fraction, Endian.big);
}

SntpClient _clientWithPacket(Uint8List? packet) {
  return SntpClient(
    servers: const <String>['test.example'],
    transport: _StaticTransport(packet),
    wallClock: () => _baseUtc,
  );
}

Matcher _timeSyncCode(String code) {
  return isA<TimeSyncException>().having(
    (TimeSyncException error) => error.code,
    'code',
    code,
  );
}

void main() {
  group('SntpClient', () {
    test('parses a valid response and computes offset and delay', () async {
      final _TestWallClock clock = _TestWallClock(_baseUtc);
      final _SimulatedTransport transport = _SimulatedTransport(clock, {
        'a.example': const _ServerPlan(
          offset: Duration(seconds: 5),
          roundTrip: Duration(milliseconds: 40),
          processing: Duration(milliseconds: 10),
        ),
      });
      final SntpClient client = SntpClient(
        servers: const <String>['a.example'],
        transport: transport,
        wallClock: clock.now,
      );

      final SntpResponse response = await client.fetch();

      expect(response.offset, const Duration(seconds: 5));
      expect(response.delay, const Duration(milliseconds: 30));
      expect(response.roundTrip, const Duration(milliseconds: 40));
      expect(response.stratum, 2);
      expect(response.server, 'a.example');
      expect(response.referenceId, 'c0000201');
      expect(clock.value, _baseUtc.add(const Duration(milliseconds: 40)));
    });

    test('supports a negative offset', () async {
      final _TestWallClock clock = _TestWallClock(_baseUtc);
      final _SimulatedTransport transport = _SimulatedTransport(clock, {
        'a.example': const _ServerPlan(
          offset: Duration(seconds: -2),
          roundTrip: Duration(milliseconds: 40),
          processing: Duration(milliseconds: 10),
        ),
      });
      final SntpClient client = SntpClient(
        servers: const <String>['a.example'],
        transport: transport,
        wallClock: clock.now,
      );

      final SntpResponse response = await client.fetch();

      expect(response.offset, const Duration(seconds: -2));
      expect(response.delay, const Duration(milliseconds: 30));
    });

    test('chooses the smallest delay across sequential servers', () async {
      final _TestWallClock clock = _TestWallClock(_baseUtc);
      final _SimulatedTransport transport = _SimulatedTransport(clock, {
        'slow.example': const _ServerPlan(
          offset: Duration(seconds: 1),
          roundTrip: Duration(milliseconds: 200),
          processing: Duration(milliseconds: 100),
        ),
        'fast.example': const _ServerPlan(
          offset: Duration(seconds: 2),
          roundTrip: Duration(milliseconds: 40),
          processing: Duration(milliseconds: 30),
        ),
        'medium.example': const _ServerPlan(
          offset: Duration(seconds: 3),
          roundTrip: Duration(milliseconds: 40),
          processing: Duration(milliseconds: 25),
        ),
      });
      final SntpClient client = SntpClient(
        servers: const <String>[
          'slow.example',
          'fast.example',
          'medium.example',
        ],
        transport: transport,
        wallClock: clock.now,
      );

      final SntpResponse response = await client.fetch();

      expect(response.server, 'fast.example');
      expect(response.offset, const Duration(seconds: 2));
      expect(response.delay, const Duration(milliseconds: 10));
      expect(transport.hosts, <String>[
        'slow.example',
        'fast.example',
        'medium.example',
      ]);
    });

    test('breaks delay ties using the first server', () async {
      final _TestWallClock clock = _TestWallClock(_baseUtc);
      final _SimulatedTransport transport = _SimulatedTransport(clock, {
        'first.example': const _ServerPlan(
          offset: Duration(seconds: 1),
          roundTrip: Duration(milliseconds: 40),
          processing: Duration(milliseconds: 30),
        ),
        'second.example': const _ServerPlan(
          offset: Duration(seconds: 2),
          roundTrip: Duration(milliseconds: 20),
          processing: Duration(milliseconds: 10),
        ),
      });
      final SntpClient client = SntpClient(
        servers: const <String>['first.example', 'second.example'],
        transport: transport,
        wallClock: clock.now,
      );

      final SntpResponse response = await client.fetch();

      expect(response.server, 'first.example');
      expect(response.delay, const Duration(milliseconds: 10));
    });

    test('falls back to a later server when one times out', () async {
      final _TestWallClock clock = _TestWallClock(_baseUtc);
      final _SimulatedTransport transport = _SimulatedTransport(clock, {
        'dead.example': const _ServerPlan(
          offset: Duration.zero,
          roundTrip: Duration(milliseconds: 40),
          processing: Duration(milliseconds: 10),
        ),
        'live.example': const _ServerPlan(
          offset: Duration(seconds: 7),
          roundTrip: Duration(milliseconds: 40),
          processing: Duration(milliseconds: 10),
        ),
      });
      transport.plans.remove('dead.example');
      final SntpClient client = SntpClient(
        servers: const <String>['dead.example', 'live.example'],
        transport: transport,
        wallClock: clock.now,
      );

      final SntpResponse response = await client.fetch();

      expect(response.server, 'live.example');
      expect(response.offset, const Duration(seconds: 7));
      expect(transport.hosts, <String>['dead.example', 'live.example']);
    });

    test('throws sntp_unreachable when every server fails', () async {
      final SntpClient client = SntpClient(
        servers: const <String>['dead.example', 'also-dead.example'],
        transport: _StaticTransport(null),
        wallClock: () => _baseUtc,
      );

      await expectLater(
        client.fetch(),
        throwsA(_timeSyncCode('sntp_unreachable')),
      );
    });

    test(
      'throws sntp_invalid_response when every response is invalid',
      () async {
        final Uint8List packet = buildNtpResponse(
          receive: _baseUtc,
          transmit: _baseUtc.add(const Duration(milliseconds: 10)),
          leapIndicator: 3,
        );
        final SntpClient client = SntpClient(
          servers: const <String>['bad.example'],
          transport: _StaticTransport(packet),
          wallClock: () => _baseUtc,
        );

        await expectLater(
          client.fetch(),
          throwsA(_timeSyncCode('sntp_invalid_response')),
        );
      },
    );

    test('sends a 48-byte version 4, mode 3 client request', () async {
      final _TestWallClock clock = _TestWallClock(_baseUtc);
      final _SimulatedTransport transport = _SimulatedTransport(clock, {});
      final SntpClient client = SntpClient(
        servers: const <String>['capture.example'],
        transport: transport,
        wallClock: clock.now,
      );

      await expectLater(
        client.fetch(),
        throwsA(_timeSyncCode('sntp_unreachable')),
      );

      expect(transport.requests, hasLength(1));
      final Uint8List request = transport.requests.single;
      expect(request, hasLength(48));
      expect(request[0] >> 6, 0, reason: 'leap indicator must be 0');
      expect((request[0] >> 3) & 0x07, 4, reason: 'version must be 4');
      expect(request[0] & 0x07, 3, reason: 'mode must be client (3)');
      expect(request.sublist(1), everyElement(0));
    });

    group('response validation', () {
      test('rejects leap indicator 3', () async {
        final Uint8List packet = buildNtpResponse(
          receive: _baseUtc,
          transmit: _baseUtc.add(const Duration(milliseconds: 10)),
          leapIndicator: 3,
        );

        await expectLater(
          _clientWithPacket(packet).fetch(),
          throwsA(_timeSyncCode('sntp_invalid_response')),
        );
      });

      test('rejects server mode 3', () async {
        final Uint8List packet = buildNtpResponse(
          receive: _baseUtc,
          transmit: _baseUtc.add(const Duration(milliseconds: 10)),
          mode: 3,
        );

        await expectLater(
          _clientWithPacket(packet).fetch(),
          throwsA(_timeSyncCode('sntp_invalid_response')),
        );
      });

      test('rejects stratum 0', () async {
        final Uint8List packet = buildNtpResponse(
          receive: _baseUtc,
          transmit: _baseUtc.add(const Duration(milliseconds: 10)),
          stratum: 0,
        );

        await expectLater(
          _clientWithPacket(packet).fetch(),
          throwsA(_timeSyncCode('sntp_invalid_response')),
        );
      });

      test('rejects stratum greater than 15', () async {
        final Uint8List packet = buildNtpResponse(
          receive: _baseUtc,
          transmit: _baseUtc.add(const Duration(milliseconds: 10)),
          stratum: 16,
        );

        await expectLater(
          _clientWithPacket(packet).fetch(),
          throwsA(_timeSyncCode('sntp_invalid_response')),
        );
      });

      test('rejects a zero transmit timestamp', () async {
        final Uint8List packet = buildNtpResponse(
          receive: _baseUtc,
          transmit: _baseUtc.add(const Duration(milliseconds: 10)),
        );
        packet.fillRange(40, 48, 0);

        await expectLater(
          _clientWithPacket(packet).fetch(),
          throwsA(_timeSyncCode('sntp_invalid_response')),
        );
      });

      test('rejects a short packet', () async {
        await expectLater(
          _clientWithPacket(Uint8List(20)).fetch(),
          throwsA(_timeSyncCode('sntp_invalid_response')),
        );
      });

      test('rejects a negative computed delay', () async {
        final Uint8List packet = buildNtpResponse(
          receive: _baseUtc.add(const Duration(milliseconds: 100)),
          transmit: _baseUtc.add(const Duration(milliseconds: 200)),
        );

        await expectLater(
          _clientWithPacket(packet).fetch(),
          throwsA(_timeSyncCode('sntp_invalid_response')),
        );
      });

      test('rejects an implausibly large offset', () async {
        final DateTime distant = DateTime.utc(1990);
        final Uint8List packet = buildNtpResponse(
          receive: distant,
          transmit: distant.add(const Duration(milliseconds: 10)),
        );

        await expectLater(
          _clientWithPacket(packet).fetch(),
          throwsA(_timeSyncCode('sntp_invalid_response')),
        );
      });
    });
  });
}
