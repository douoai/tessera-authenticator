import 'dart:async';

import 'package:equatable/equatable.dart';

import 'monotonic_clock.dart';
import 'sntp_client.dart';
import 'time_sample.dart';

/// Persisted synchronization result.
final class CachedTimeOffset extends Equatable {
  const CachedTimeOffset({
    required this.offsetMilliseconds,
    required this.syncedAtEpochMilliseconds,
    this.server,
  });

  /// Offset that was valid when the value was stored.
  final int offsetMilliseconds;

  /// Unix milliseconds at which [offsetMilliseconds] was measured.
  final int syncedAtEpochMilliseconds;

  /// Server that supplied the offset, when known.
  final String? server;

  @override
  List<Object?> get props => <Object?>[
    offsetMilliseconds,
    syncedAtEpochMilliseconds,
    server,
  ];

  @override
  bool get stringify => false;
}

/// Persistence boundary for [CachedTimeOffset].
abstract interface class TimeOffsetStore {
  Future<CachedTimeOffset?> read();

  Future<void> write(CachedTimeOffset value);
}

/// Single source of truth for current time, offsets, and tick notifications.
///
/// Wall-clock movement is cross-checked against a [MonotonicClock]. A jump
/// larger than [rollbackThreshold] (for example the user changing the device
/// clock, or the clock being corrected after resume) is treated as a device
/// clock anomaly: the monotonic projection is kept for OTP counters and
/// [TimeSample.deviceClockSuspect] is reported instead of moving backwards.
final class TimeSource {
  TimeSource({
    required MonotonicClock monotonic,
    required TimeSyncProvider sntp,
    TimeOffsetStore? store,
    DateTime Function()? wallClock,
    this.tickInterval = const Duration(milliseconds: 250),
    this.rollbackThreshold = const Duration(minutes: 2),
    // The constructor parameter names are part of the public API and differ
    // intentionally from the private field names.
    // ignore: prefer_initializing_formals
  }) : _monotonic = monotonic,
       // ignore: prefer_initializing_formals
       _sntp = sntp,
       // ignore: prefer_initializing_formals
       _store = store,
       _wallClock = wallClock ?? DateTime.now {
    _reanchor();
  }

  /// Interval between samples emitted by [ticks].
  final Duration tickInterval;

  /// Maximum tolerated divergence between the wall clock and the monotonic
  /// projection before the device clock is considered suspect.
  final Duration rollbackThreshold;

  final MonotonicClock _monotonic;
  final TimeSyncProvider _sntp;
  final TimeOffsetStore? _store;
  final DateTime Function() _wallClock;
  final StreamController<TimeSample> _tickController =
      StreamController<TimeSample>.broadcast();

  Duration _offset = Duration.zero;
  TimeSyncStatus _status = TimeSyncStatus.never;
  DateTime? _syncedAt;
  String? _server;
  bool _deviceClockSuspect = false;
  bool _hasCachedOffset = false;
  bool _disposed = false;
  Timer? _timer;
  Future<void>? _initialization;

  late DateTime _anchorEffectiveUtc;
  late DateTime _anchorWall;
  late Duration _anchorMono;

  /// Broadcast stream of samples. No timer is created until [startTicking].
  Stream<TimeSample> get ticks => _tickController.stream;

  /// Current snapshot, recomputed on every access.
  TimeSample get current {
    return TimeSample(
      utcNow: _now(),
      offset: _offset,
      syncedAt: _syncedAt,
      status: _status,
      server: _server,
      deviceClockSuspect: _deviceClockSuspect,
    );
  }

  /// Loads a persisted offset, if any. Safe to call more than once.
  Future<void> initialize() {
    return _initialization ??= _loadCachedOffset();
  }

  /// Starts the single shared periodic timer.
  void startTicking() {
    if (_disposed || _timer != null) {
      return;
    }
    _timer = Timer.periodic(tickInterval, (Timer timer) {
      _emitTick();
    });
  }

  /// Stops the shared periodic timer without closing [ticks].
  void stopTicking() {
    _timer?.cancel();
    _timer = null;
  }

  /// Re-anchors after the application becomes visible again.
  ///
  /// Any wall-clock change that happened while backgrounded becomes the new
  /// baseline instead of being reported as a rollback.
  void onAppResumed() {
    _deviceClockSuspect = false;
    _reanchor();
  }

  /// Records the current anchor before the application is backgrounded.
  Future<void> onAppPaused() async {
    _reanchor();
  }

  /// Synchronizes against the configured SNTP provider.
  ///
  /// Returns the accepted response, or `null` after any failure. Failures
  /// never escape: the previous offset is retained and the status becomes
  /// [TimeSyncStatus.cached] when an offset is available, otherwise
  /// [TimeSyncStatus.failed]. [force] is reserved for callers that want to
  /// bypass future sync-rate policies; this implementation always queries.
  Future<SntpResponse?> sync({bool force = false}) async {
    if (_disposed) {
      return null;
    }
    SntpResponse response;
    try {
      response = await _sntp.fetch();
    } catch (_) {
      _setStatus(
        _hasCachedOffset ? TimeSyncStatus.cached : TimeSyncStatus.failed,
      );
      return null;
    }
    final DateTime wallNow = _wallClock().toUtc();
    _offset = response.offset;
    _anchorWall = wallNow;
    _anchorEffectiveUtc = wallNow.add(_offset);
    _anchorMono = _monotonic.elapsed;
    _syncedAt = wallNow;
    _server = response.server;
    _hasCachedOffset = true;
    _deviceClockSuspect = false;
    _setStatus(TimeSyncStatus.synced);
    await _persist();
    return response;
  }

  /// Cancels the timer and closes [ticks].
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    stopTicking();
    await _tickController.close();
  }

  Future<void> _loadCachedOffset() async {
    CachedTimeOffset? cached;
    final TimeOffsetStore? store = _store;
    if (store != null) {
      try {
        cached = await store.read();
      } catch (_) {
        cached = null;
      }
    }
    if (cached != null) {
      _offset = Duration(milliseconds: cached.offsetMilliseconds);
      _syncedAt = DateTime.fromMillisecondsSinceEpoch(
        cached.syncedAtEpochMilliseconds,
        isUtc: true,
      );
      _server = cached.server;
      _hasCachedOffset = true;
      _setStatus(TimeSyncStatus.cached);
    } else {
      _offset = Duration.zero;
      _syncedAt = null;
      _server = null;
      _hasCachedOffset = false;
      _setStatus(TimeSyncStatus.never);
    }
    _deviceClockSuspect = false;
    _reanchor();
  }

  Future<void> _persist() async {
    final TimeOffsetStore? store = _store;
    final DateTime? syncedAt = _syncedAt;
    if (store == null || syncedAt == null) {
      return;
    }
    try {
      await store.write(
        CachedTimeOffset(
          offsetMilliseconds: _offset.inMilliseconds,
          syncedAtEpochMilliseconds: syncedAt.millisecondsSinceEpoch,
          server: _server,
        ),
      );
    } catch (_) {
      // The live offset is already valid; persistence failure is non-fatal.
      return;
    }
  }

  void _setStatus(TimeSyncStatus status) {
    _status = status;
  }

  void _reanchor() {
    final DateTime wallNow = _wallClock().toUtc();
    _anchorWall = wallNow;
    _anchorEffectiveUtc = wallNow.add(_offset);
    _anchorMono = _monotonic.elapsed;
  }

  DateTime _now() {
    final DateTime wallNow = _wallClock().toUtc();
    final Duration monotonicDelta = _monotonic.elapsed - _anchorMono;
    final DateTime projected = _anchorEffectiveUtc.add(monotonicDelta);
    final Duration wallDivergence =
        wallNow.difference(_anchorWall) - monotonicDelta;
    if (wallDivergence.abs() > rollbackThreshold) {
      _deviceClockSuspect = true;
      return projected;
    }
    _deviceClockSuspect = false;
    return wallNow.add(_offset);
  }

  void _emitTick() {
    if (_tickController.isClosed) {
      return;
    }
    // One `current` evaluation feeds the whole tick: code, countdown, and
    // status therefore agree for a given emitted sample.
    _tickController.add(current);
  }
}
