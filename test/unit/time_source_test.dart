import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/core/time/monotonic_clock.dart';
import 'package:tessera_authenticator/core/time/sntp_client.dart';
import 'package:tessera_authenticator/core/time/time_sample.dart';
import 'package:tessera_authenticator/core/time/time_source.dart';

final DateTime _baseUtc = DateTime.utc(2025, 1, 1, 12);

final class _FakeMonotonicClock implements MonotonicClock {
  Duration value = Duration.zero;

  @override
  Duration get elapsed => value;
}

final class _TestWallClock {
  _TestWallClock(this.value);

  DateTime value;

  DateTime now() => value;
}

final class _ElapsedMonotonicClock implements MonotonicClock {
  _ElapsedMonotonicClock(this._read);

  final Duration Function() _read;

  @override
  Duration get elapsed => _read();
}

final class _ElapsedWallClock {
  _ElapsedWallClock(this._base, this._read);

  final DateTime _base;
  final Duration Function() _read;

  DateTime now() => _base.add(_read());
}

final class _MemoryTimeOffsetStore implements TimeOffsetStore {
  _MemoryTimeOffsetStore([this.value]);

  CachedTimeOffset? value;
  int reads = 0;
  int writes = 0;

  @override
  Future<CachedTimeOffset?> read() async {
    reads += 1;
    return value;
  }

  @override
  Future<void> write(CachedTimeOffset offset) async {
    writes += 1;
    value = offset;
  }
}

final class _FakeSyncProvider implements TimeSyncProvider {
  _FakeSyncProvider(this.results);

  final List<Object> results;
  int calls = 0;

  @override
  Future<SntpResponse> fetch() async {
    final Object result = results[calls];
    calls += 1;
    if (result is SntpResponse) {
      return result;
    }
    throw result;
  }
}

SntpResponse _sntpResponse({
  int offsetMilliseconds = 0,
  String server = 'ntp.test',
}) {
  return SntpResponse(
    offset: Duration(milliseconds: offsetMilliseconds),
    delay: const Duration(milliseconds: 20),
    roundTrip: const Duration(milliseconds: 40),
    stratum: 2,
    server: server,
  );
}

TimeSample _sampleAt(DateTime utcNow) {
  return TimeSample(
    utcNow: utcNow,
    offset: Duration.zero,
    status: TimeSyncStatus.synced,
  );
}

void main() {
  group('TimeSource initialization', () {
    test('applies a cached offset and reports cached status', () async {
      final _FakeMonotonicClock monotonic = _FakeMonotonicClock();
      final _TestWallClock wall = _TestWallClock(_baseUtc);
      final DateTime cachedAt = DateTime.utc(2025, 1, 1, 11);
      final _MemoryTimeOffsetStore store = _MemoryTimeOffsetStore(
        CachedTimeOffset(
          offsetMilliseconds: 3000,
          syncedAtEpochMilliseconds: cachedAt.millisecondsSinceEpoch,
          server: 'cache.example',
        ),
      );
      final TimeSource source = TimeSource(
        monotonic: monotonic,
        sntp: _FakeSyncProvider(<Object>[]),
        store: store,
        wallClock: wall.now,
      );

      await source.initialize();

      expect(source.current.status, TimeSyncStatus.cached);
      expect(source.current.offset, const Duration(seconds: 3));
      expect(source.current.utcNow, _baseUtc.add(const Duration(seconds: 3)));
      expect(source.current.syncedAt, cachedAt);
      expect(source.current.server, 'cache.example');
      expect(source.current.deviceClockSuspect, isFalse);
      expect(store.reads, 1);

      await source.initialize();
      expect(store.reads, 1, reason: 'initialize must be idempotent');

      await source.dispose();
    });

    test('reports never and a zero offset without a cache', () async {
      final _TestWallClock wall = _TestWallClock(_baseUtc);
      final _MemoryTimeOffsetStore store = _MemoryTimeOffsetStore();
      final TimeSource source = TimeSource(
        monotonic: _FakeMonotonicClock(),
        sntp: _FakeSyncProvider(<Object>[]),
        store: store,
        wallClock: wall.now,
      );

      await source.initialize();

      expect(source.current.status, TimeSyncStatus.never);
      expect(source.current.offset, Duration.zero);
      expect(source.current.syncedAt, isNull);
      expect(source.current.server, isNull);
      expect(source.current.utcNow, _baseUtc);

      await source.dispose();
    });

    test('tolerates a failing store read', () async {
      final _TestWallClock wall = _TestWallClock(_baseUtc);
      final TimeSource source = TimeSource(
        monotonic: _FakeMonotonicClock(),
        sntp: _FakeSyncProvider(<Object>[]),
        store: _ThrowingStore(),
        wallClock: wall.now,
      );

      await source.initialize();

      expect(source.current.status, TimeSyncStatus.never);
      await source.dispose();
    });
  });

  group('TimeSource sync', () {
    test('successful sync updates, anchors, and persists the offset', () async {
      final _FakeMonotonicClock monotonic = _FakeMonotonicClock();
      final _TestWallClock wall = _TestWallClock(_baseUtc);
      final _MemoryTimeOffsetStore store = _MemoryTimeOffsetStore();
      final SntpResponse response = _sntpResponse(
        offsetMilliseconds: 5000,
        server: 'good.example',
      );
      final _FakeSyncProvider provider = _FakeSyncProvider(<Object>[response]);
      final TimeSource source = TimeSource(
        monotonic: monotonic,
        sntp: provider,
        store: store,
        wallClock: wall.now,
      );

      await source.initialize();
      final SntpResponse? result = await source.sync();

      expect(identical(result, response), isTrue);
      expect(provider.calls, 1);
      expect(source.current.status, TimeSyncStatus.synced);
      expect(source.current.offset, const Duration(seconds: 5));
      expect(source.current.utcNow, _baseUtc.add(const Duration(seconds: 5)));
      expect(source.current.syncedAt, _baseUtc);
      expect(source.current.server, 'good.example');
      expect(source.current.deviceClockSuspect, isFalse);
      expect(store.writes, 1);
      expect(store.value?.offsetMilliseconds, 5000);
      expect(
        store.value?.syncedAtEpochMilliseconds,
        _baseUtc.millisecondsSinceEpoch,
      );
      expect(store.value?.server, 'good.example');

      await source.dispose();
    });

    test('failed sync keeps the last offset and marks cached', () async {
      final _FakeMonotonicClock monotonic = _FakeMonotonicClock();
      final _TestWallClock wall = _TestWallClock(_baseUtc);
      final _MemoryTimeOffsetStore store = _MemoryTimeOffsetStore();
      final _FakeSyncProvider provider = _FakeSyncProvider(<Object>[
        _sntpResponse(offsetMilliseconds: 4000),
        const TimeSyncException('sntp_unreachable'),
      ]);
      final TimeSource source = TimeSource(
        monotonic: monotonic,
        sntp: provider,
        store: store,
        wallClock: wall.now,
      );

      await source.initialize();
      await source.sync();

      wall.value = _baseUtc.add(const Duration(seconds: 10));
      monotonic.value = const Duration(seconds: 10);

      final SntpResponse? result = await source.sync();

      expect(result, isNull);
      expect(source.current.status, TimeSyncStatus.cached);
      expect(source.current.offset, const Duration(seconds: 4));
      expect(source.current.utcNow, _baseUtc.add(const Duration(seconds: 14)));
      expect(store.writes, 1, reason: 'a failed sync must not persist');
      expect(source.current.deviceClockSuspect, isFalse);

      await source.dispose();
    });

    test('failed sync without any offset marks failed', () async {
      final _TestWallClock wall = _TestWallClock(_baseUtc);
      final TimeSource source = TimeSource(
        monotonic: _FakeMonotonicClock(),
        sntp: _FakeSyncProvider(<Object>[
          const TimeSyncException('sntp_unreachable'),
        ]),
        wallClock: wall.now,
      );

      await source.initialize();
      final SntpResponse? result = await source.sync();

      expect(result, isNull);
      expect(source.current.status, TimeSyncStatus.failed);
      expect(source.current.offset, Duration.zero);

      await source.dispose();
    });
  });

  group('TimeSource monotonic anchoring', () {
    test('detects a rolled-back wall clock and keeps the projection', () async {
      final _FakeMonotonicClock monotonic = _FakeMonotonicClock();
      final _TestWallClock wall = _TestWallClock(_baseUtc);
      final TimeSource source = TimeSource(
        monotonic: monotonic,
        sntp: _FakeSyncProvider(<Object>[]),
        wallClock: wall.now,
      );

      wall.value = _baseUtc.subtract(const Duration(minutes: 10));
      monotonic.value = const Duration(seconds: 1);

      final TimeSample sample = source.current;

      expect(sample.deviceClockSuspect, isTrue);
      expect(sample.utcNow, _baseUtc.add(const Duration(seconds: 1)));

      await source.dispose();
    });

    test('follows normal wall-clock advancement without suspicion', () async {
      final _FakeMonotonicClock monotonic = _FakeMonotonicClock();
      final _TestWallClock wall = _TestWallClock(_baseUtc);
      final TimeSource source = TimeSource(
        monotonic: monotonic,
        sntp: _FakeSyncProvider(<Object>[]),
        wallClock: wall.now,
      );

      wall.value = _baseUtc.add(const Duration(seconds: 5));
      monotonic.value = const Duration(seconds: 5);

      final TimeSample sample = source.current;

      expect(sample.deviceClockSuspect, isFalse);
      expect(sample.utcNow, _baseUtc.add(const Duration(seconds: 5)));

      await source.dispose();
    });

    test('resume re-anchors instead of reporting a rollback', () async {
      final _FakeMonotonicClock monotonic = _FakeMonotonicClock();
      final _TestWallClock wall = _TestWallClock(_baseUtc);
      final TimeSource source = TimeSource(
        monotonic: monotonic,
        sntp: _FakeSyncProvider(<Object>[]),
        wallClock: wall.now,
      );

      wall.value = _baseUtc.subtract(const Duration(minutes: 10));
      monotonic.value = const Duration(seconds: 1);
      expect(source.current.deviceClockSuspect, isTrue);

      source.onAppResumed();

      final TimeSample resumed = source.current;
      expect(resumed.deviceClockSuspect, isFalse);
      expect(resumed.utcNow, _baseUtc.subtract(const Duration(minutes: 10)));

      wall.value = _baseUtc
          .subtract(const Duration(minutes: 10))
          .add(const Duration(seconds: 2));
      monotonic.value = const Duration(seconds: 3);
      expect(
        source.current.utcNow,
        _baseUtc
            .subtract(const Duration(minutes: 10))
            .add(const Duration(seconds: 2)),
      );

      await source.dispose();
    });

    test('pause records an anchor for the next resume', () async {
      final _FakeMonotonicClock monotonic = _FakeMonotonicClock();
      final _TestWallClock wall = _TestWallClock(_baseUtc);
      final TimeSource source = TimeSource(
        monotonic: monotonic,
        sntp: _FakeSyncProvider(<Object>[]),
        wallClock: wall.now,
      );

      monotonic.value = const Duration(seconds: 5);
      wall.value = _baseUtc.add(const Duration(seconds: 5));
      await source.onAppPaused();

      expect(source.current.deviceClockSuspect, isFalse);
      expect(source.current.utcNow, _baseUtc.add(const Duration(seconds: 5)));

      await source.dispose();
    });
  });

  group('TimeSource ticks', () {
    test('does not start a timer before startTicking', () {
      fakeAsync((FakeAsync async) {
        final _ElapsedWallClock wall = _ElapsedWallClock(
          _baseUtc,
          () => async.elapsed,
        );
        final TimeSource source = TimeSource(
          monotonic: _ElapsedMonotonicClock(() => async.elapsed),
          sntp: _FakeSyncProvider(<Object>[]),
          wallClock: wall.now,
        );
        final List<TimeSample> samples = <TimeSample>[];
        source.ticks.listen(samples.add);

        async.elapse(const Duration(seconds: 1));
        expect(samples, isEmpty);

        unawaited(source.dispose());
        async.flushMicrotasks();
      });
    });

    test('emits samples every 250ms from one computation', () {
      fakeAsync((FakeAsync async) {
        final _ElapsedWallClock wall = _ElapsedWallClock(
          _baseUtc,
          () => async.elapsed,
        );
        final TimeSource source = TimeSource(
          monotonic: _ElapsedMonotonicClock(() => async.elapsed),
          sntp: _FakeSyncProvider(<Object>[]),
          wallClock: wall.now,
        );
        final List<TimeSample> samples = <TimeSample>[];
        source.ticks.listen(samples.add);
        source.startTicking();

        async.elapse(const Duration(milliseconds: 800));

        expect(samples, hasLength(3));
        expect(
          samples[0].utcNow,
          _baseUtc.add(const Duration(milliseconds: 250)),
        );
        for (int index = 1; index < samples.length; index++) {
          expect(
            samples[index].utcNow.difference(samples[index - 1].utcNow),
            const Duration(milliseconds: 250),
          );
        }

        unawaited(source.dispose());
        async.flushMicrotasks();
      });
    });

    test('startTicking twice does not create a second timer', () {
      fakeAsync((FakeAsync async) {
        final _ElapsedWallClock wall = _ElapsedWallClock(
          _baseUtc,
          () => async.elapsed,
        );
        final TimeSource source = TimeSource(
          monotonic: _ElapsedMonotonicClock(() => async.elapsed),
          sntp: _FakeSyncProvider(<Object>[]),
          wallClock: wall.now,
        );
        final List<TimeSample> samples = <TimeSample>[];
        source.ticks.listen(samples.add);

        source.startTicking();
        source.startTicking();
        async.elapse(const Duration(milliseconds: 500));

        expect(samples, hasLength(2));

        unawaited(source.dispose());
        async.flushMicrotasks();
      });
    });

    test('stopTicking stops further samples', () {
      fakeAsync((FakeAsync async) {
        final _ElapsedWallClock wall = _ElapsedWallClock(
          _baseUtc,
          () => async.elapsed,
        );
        final TimeSource source = TimeSource(
          monotonic: _ElapsedMonotonicClock(() => async.elapsed),
          sntp: _FakeSyncProvider(<Object>[]),
          wallClock: wall.now,
        );
        final List<TimeSample> samples = <TimeSample>[];
        source.ticks.listen(samples.add);

        source.startTicking();
        async.elapse(const Duration(milliseconds: 300));
        expect(samples, hasLength(1));

        source.stopTicking();
        async.elapse(const Duration(seconds: 2));
        expect(samples, hasLength(1));

        unawaited(source.dispose());
        async.flushMicrotasks();
      });
    });

    test('dispose cancels the timer and closes the stream', () async {
      final _ElapsedWallClock wall = _ElapsedWallClock(
        _baseUtc,
        () => Duration.zero,
      );
      final TimeSource source = TimeSource(
        monotonic: _FakeMonotonicClock(),
        sntp: _FakeSyncProvider(<Object>[]),
        wallClock: wall.now,
      );
      bool done = false;
      int count = 0;
      source.ticks.listen(
        (TimeSample sample) {
          count += 1;
        },
        onDone: () {
          done = true;
        },
      );

      source.startTicking();
      await source.dispose();

      expect(done, isTrue);
      expect(count, 0);
      await source.dispose();
    });
  });

  group('TimeSample', () {
    test('reports Unix seconds', () {
      final TimeSample sample = _sampleAt(
        DateTime.utc(1970, 1, 1).add(const Duration(milliseconds: 1500)),
      );

      expect(sample.unixSeconds, 1);
    });

    test('computes step boundaries without a zero countdown', () {
      final TimeSample atStart = _sampleAt(_baseUtc);

      expect(
        atStart.counterFor(period: 30, t0Seconds: 0),
        (_baseUtc.millisecondsSinceEpoch ~/ 1000) ~/ 30,
      );
      expect(atStart.secondsRemainingFor(period: 30, t0Seconds: 0), 30);
      expect(atStart.remainingFractionFor(period: 30, t0Seconds: 0), 1.0);
      expect(
        atStart.sinceStepStartFor(period: 30, t0Seconds: 0),
        Duration.zero,
      );

      final TimeSample oneSecondIn = _sampleAt(
        _baseUtc.add(const Duration(seconds: 1)),
      );
      expect(oneSecondIn.secondsRemainingFor(period: 30, t0Seconds: 0), 29);
      expect(
        oneSecondIn.remainingFractionFor(period: 30, t0Seconds: 0),
        closeTo(29 / 30, 1e-9),
      );
      expect(
        oneSecondIn.sinceStepStartFor(period: 30, t0Seconds: 0),
        const Duration(seconds: 1),
      );

      final TimeSample lastMillisecond = _sampleAt(
        _baseUtc.add(const Duration(milliseconds: 29999)),
      );
      expect(lastMillisecond.secondsRemainingFor(period: 30, t0Seconds: 0), 1);
      expect(
        lastMillisecond.remainingFractionFor(period: 30, t0Seconds: 0),
        closeTo(1 / 30000, 1e-9),
      );
      expect(
        lastMillisecond.sinceStepStartFor(period: 30, t0Seconds: 0),
        const Duration(milliseconds: 29999),
      );
    });

    test('honours t0 and longer periods', () {
      final TimeSample sample = _sampleAt(
        _baseUtc.add(const Duration(seconds: 60)),
      );

      expect(sample.counterFor(period: 60, t0Seconds: 10), isNonNegative);
      expect(sample.secondsRemainingFor(period: 60, t0Seconds: 10), 10);
      expect(
        sample.remainingFractionFor(period: 60, t0Seconds: 10),
        closeTo(10 / 60, 1e-9),
      );
      expect(
        sample.sinceStepStartFor(period: 60, t0Seconds: 10),
        const Duration(seconds: 50),
      );
    });

    test('rejects non-positive periods', () {
      final TimeSample sample = _sampleAt(_baseUtc);

      expect(
        () => sample.counterFor(period: 0, t0Seconds: 0),
        throwsArgumentError,
      );
      expect(
        () => sample.secondsRemainingFor(period: -1, t0Seconds: 0),
        throwsArgumentError,
      );
      expect(
        () => sample.remainingFractionFor(period: 0, t0Seconds: 0),
        throwsArgumentError,
      );
      expect(
        () => sample.sinceStepStartFor(period: 0, t0Seconds: 0),
        throwsArgumentError,
      );
    });

    test('is timezone independent and keeps UTC instants', () async {
      final DateTime localWall = DateTime(2025, 1, 1, 12);
      final _TestWallClock wall = _TestWallClock(localWall);
      final TimeSource source = TimeSource(
        monotonic: _FakeMonotonicClock(),
        sntp: _FakeSyncProvider(<Object>[]),
        wallClock: wall.now,
      );

      await source.initialize();

      expect(source.current.utcNow.isUtc, isTrue);
      expect(source.current.utcNow, localWall.toUtc());
      expect(
        source.current.unixSeconds,
        localWall.toUtc().millisecondsSinceEpoch ~/ 1000,
      );

      await source.dispose();
    });
  });
}

final class _ThrowingStore implements TimeOffsetStore {
  @override
  Future<CachedTimeOffset?> read() async {
    throw const TimeSyncException('store_read_failed');
  }

  @override
  Future<void> write(CachedTimeOffset value) async {
    throw const TimeSyncException('store_write_failed');
  }
}
