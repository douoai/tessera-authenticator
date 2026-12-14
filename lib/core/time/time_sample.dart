import 'package:equatable/equatable.dart';

/// Freshness of the time currently exposed by a time source.
enum TimeSyncStatus {
  /// No synchronization has ever succeeded and no cached offset exists.
  never,

  /// The offset was verified against an SNTP server during this session.
  synced,

  /// The offset comes from a previously persisted synchronization.
  cached,

  /// The most recent synchronization attempt failed.
  failed,

  /// Time synchronization is switched off by the user.
  disabled,
}

/// Immutable snapshot of the effective current time.
///
/// All [DateTime] values are UTC; callers that need local time format
/// [utcNow] explicitly. The sample deliberately contains no secret material.
final class TimeSample extends Equatable {
  TimeSample({
    required this.utcNow,
    required this.offset,
    required this.status,
    this.syncedAt,
    this.server,
    this.deviceClockSuspect = false,
  }) : assert(utcNow.isUtc, 'utcNow must be UTC'),
       assert(syncedAt == null || syncedAt.isUtc, 'syncedAt must be UTC');

  /// Best estimate of the current UTC instant.
  final DateTime utcNow;

  /// Offset that was added to the device clock to obtain [utcNow].
  final Duration offset;

  /// When the offset was last verified, in UTC.
  final DateTime? syncedAt;

  /// Freshness of [offset].
  final TimeSyncStatus status;

  /// SNTP server that supplied [offset], when known.
  final String? server;

  /// True when the device wall clock diverged from the monotonic projection
  /// beyond the configured threshold.
  final bool deviceClockSuspect;

  /// Whole Unix seconds of [utcNow].
  int get unixSeconds => utcNow.millisecondsSinceEpoch ~/ 1000;

  /// TOTP counter of the step containing [utcNow].
  int counterFor({required int period, required int t0Seconds}) {
    _checkPeriod(period);
    return (unixSeconds - t0Seconds) ~/ period;
  }

  /// Whole seconds remaining in the current step, in `1..period`.
  ///
  /// Computed from milliseconds so a value of one is reported while any part
  /// of the final second remains, never zero.
  int secondsRemainingFor({required int period, required int t0Seconds}) {
    final int remainingMilliseconds = _remainingMilliseconds(
      period: period,
      t0Seconds: t0Seconds,
    );
    return (remainingMilliseconds + 999) ~/ 1000;
  }

  /// Fraction of the current step still remaining, in `0..1`.
  double remainingFractionFor({required int period, required int t0Seconds}) {
    final int periodMilliseconds = _checkPeriod(period);
    final int remainingMilliseconds = _remainingMilliseconds(
      period: period,
      t0Seconds: t0Seconds,
    );
    return remainingMilliseconds / periodMilliseconds;
  }

  /// Time elapsed since the start of the current step.
  Duration sinceStepStartFor({required int period, required int t0Seconds}) {
    return Duration(
      milliseconds: _elapsedInStepMilliseconds(
        period: period,
        t0Seconds: t0Seconds,
      ),
    );
  }

  @override
  List<Object?> get props => <Object?>[
    utcNow,
    offset,
    status,
    syncedAt,
    server,
    deviceClockSuspect,
  ];

  /// Never include mutable values in diagnostics.
  @override
  bool get stringify => false;

  int _remainingMilliseconds({required int period, required int t0Seconds}) {
    final int periodMilliseconds = _checkPeriod(period);
    final int elapsed = _elapsedInStepMilliseconds(
      period: period,
      t0Seconds: t0Seconds,
    );
    return periodMilliseconds - elapsed;
  }

  int _elapsedInStepMilliseconds({
    required int period,
    required int t0Seconds,
  }) {
    final int periodMilliseconds = _checkPeriod(period);
    final int elapsedMilliseconds =
        utcNow.millisecondsSinceEpoch - t0Seconds * 1000;
    // Dart's `%` on ints is Euclidean for a positive divisor, so the result
    // is always in `0..periodMilliseconds - 1`.
    return elapsedMilliseconds % periodMilliseconds;
  }

  static int _checkPeriod(int period) {
    if (period <= 0) {
      throw ArgumentError.value(period, 'period', 'must be greater than zero');
    }
    return period * 1000;
  }
}
