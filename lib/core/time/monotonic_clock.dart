/// Source of monotonically increasing elapsed time.
///
/// Time-dependent OTP rendering uses this instead of [DateTime] so that
/// device wall-clock adjustments can never move an already displayed counter
/// backwards.
abstract interface class MonotonicClock {
  /// Time elapsed since this clock was created.
  Duration get elapsed;
}

/// [MonotonicClock] backed by a [Stopwatch] that is started immediately.
final class StopwatchMonotonicClock implements MonotonicClock {
  StopwatchMonotonicClock() : _stopwatch = Stopwatch()..start();

  final Stopwatch _stopwatch;

  @override
  Duration get elapsed => _stopwatch.elapsed;
}
