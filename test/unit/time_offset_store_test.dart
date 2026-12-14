import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/time/time_source.dart';
import 'package:tessera_authenticator/data/db/app_database.dart';
import 'package:tessera_authenticator/data/settings/time_offset_store_impl.dart';

const int _int64Min = -9223372036854775808;
const int _int64Max = 9223372036854775807;

void main() {
  late AppDatabase database;
  late TimeOffsetStoreImpl store;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    store = TimeOffsetStoreImpl(database: database);
  });

  tearDown(() async {
    await database.close();
  });

  group('read', () {
    test('returns null on an empty database', () async {
      expect(await store.read(), isNull);
    });

    test('returns null when the offset is missing', () async {
      await database.writeSettings(<String, String>{
        TimeOffsetStoreImpl.keySyncedAtEpochMilliseconds: '1700000000000',
      });

      expect(await store.read(), isNull);
    });

    test('returns null when the sync timestamp is missing', () async {
      await database.writeSettings(<String, String>{
        TimeOffsetStoreImpl.keyOffsetMilliseconds: '500',
      });

      expect(await store.read(), isNull);
    });

    test('returns null when both numeric keys are missing', () async {
      await database.writeSettings(<String, String>{
        TimeOffsetStoreImpl.keyServer: 'time.example.test',
      });

      expect(await store.read(), isNull);
    });

    test('returns null for non-integer values', () async {
      const List<String> invalid = <String>[
        'abc',
        '12.5',
        '1e3',
        '',
        ' 42',
        '42 ',
        '--1',
        '0x10',
      ];

      for (final String value in invalid) {
        await database.writeSettings(<String, String>{
          TimeOffsetStoreImpl.keyOffsetMilliseconds: value,
          TimeOffsetStoreImpl.keySyncedAtEpochMilliseconds: '1700000000000',
        });

        expect(await store.read(), isNull, reason: 'offset "$value"');
      }
    });

    test('returns null for a non-integer sync timestamp', () async {
      await database.writeSettings(<String, String>{
        TimeOffsetStoreImpl.keyOffsetMilliseconds: '500',
        TimeOffsetStoreImpl.keySyncedAtEpochMilliseconds: 'not-a-time',
      });

      expect(await store.read(), isNull);
    });

    test('returns null for values outside the signed 64-bit range', () async {
      const List<String> outOfRange = <String>[
        '9223372036854775808',
        '-9223372036854775809',
        '99999999999999999999999999',
      ];

      for (final String value in outOfRange) {
        await database.writeSettings(<String, String>{
          TimeOffsetStoreImpl.keyOffsetMilliseconds: value,
          TimeOffsetStoreImpl.keySyncedAtEpochMilliseconds: '1700000000000',
        });

        expect(await store.read(), isNull, reason: 'offset "$value"');
      }
    });

    test('normalizes an empty stored server to null', () async {
      await database.writeSettings(<String, String>{
        TimeOffsetStoreImpl.keyOffsetMilliseconds: '250',
        TimeOffsetStoreImpl.keySyncedAtEpochMilliseconds: '1700000000000',
        TimeOffsetStoreImpl.keyServer: '',
      });

      expect(
        await store.read(),
        const CachedTimeOffset(
          offsetMilliseconds: 250,
          syncedAtEpochMilliseconds: 1700000000000,
        ),
      );
    });

    test('keeps an unknown server string', () async {
      await database.writeSettings(<String, String>{
        TimeOffsetStoreImpl.keyOffsetMilliseconds: '-250',
        TimeOffsetStoreImpl.keySyncedAtEpochMilliseconds: '1700000000000',
        TimeOffsetStoreImpl.keyServer: 'time.example.test',
      });

      expect(
        await store.read(),
        const CachedTimeOffset(
          offsetMilliseconds: -250,
          syncedAtEpochMilliseconds: 1700000000000,
          server: 'time.example.test',
        ),
      );
    });
  });

  group('write', () {
    test('round-trips an offset with a server', () async {
      const CachedTimeOffset value = CachedTimeOffset(
        offsetMilliseconds: 1234,
        syncedAtEpochMilliseconds: 1700000000123,
        server: 'time.example.test',
      );

      await store.write(value);

      expect(await store.read(), value);
    });

    test('round-trips a negative offset without a server', () async {
      const CachedTimeOffset value = CachedTimeOffset(
        offsetMilliseconds: -4321,
        syncedAtEpochMilliseconds: 1700000000123,
      );

      await store.write(value);

      expect(await store.read(), value);
      expect(await database.selectSetting(TimeOffsetStoreImpl.keyServer), '');
    });

    test('stores a null server as an empty string', () async {
      await store.write(
        const CachedTimeOffset(
          offsetMilliseconds: 0,
          syncedAtEpochMilliseconds: 1700000000123,
          server: null,
        ),
      );

      final Map<String, String> raw = await database.selectAllSettings();
      expect(raw[TimeOffsetStoreImpl.keyServer], '');
    });

    test('writes exactly the three documented keys', () async {
      await store.write(
        const CachedTimeOffset(
          offsetMilliseconds: 10,
          syncedAtEpochMilliseconds: 20,
        ),
      );

      final Map<String, String> raw = await database.selectAllSettings();
      expect(raw.keys.toSet(), TimeOffsetStoreImpl.allKeys.toSet());
      expect(raw, hasLength(TimeOffsetStoreImpl.allKeys.length));
      expect(raw, <String, String>{
        TimeOffsetStoreImpl.keyOffsetMilliseconds: '10',
        TimeOffsetStoreImpl.keySyncedAtEpochMilliseconds: '20',
        TimeOffsetStoreImpl.keyServer: '',
      });
    });

    test('round-trips signed 64-bit boundary offsets', () async {
      final List<int> offsets = <int>[
        _int64Min,
        _int64Max,
        -1,
        0,
        1,
        -86400000,
        86400000,
      ];

      for (final int offset in offsets) {
        final CachedTimeOffset value = CachedTimeOffset(
          offsetMilliseconds: offset,
          syncedAtEpochMilliseconds: 1700000000123,
          server: 'time.example.test',
        );

        await store.write(value);

        expect(await store.read(), value, reason: '$offset');
      }
    });

    test('overwrites previously written values', () async {
      await store.write(
        const CachedTimeOffset(
          offsetMilliseconds: 100,
          syncedAtEpochMilliseconds: 200,
          server: 'old.example.test',
        ),
      );
      const CachedTimeOffset replacement = CachedTimeOffset(
        offsetMilliseconds: -300,
        syncedAtEpochMilliseconds: 400,
        server: 'new.example.test',
      );

      await store.write(replacement);

      expect(await store.read(), replacement);
    });

    test('a recreated store reads previously written values', () async {
      const CachedTimeOffset value = CachedTimeOffset(
        offsetMilliseconds: -987,
        syncedAtEpochMilliseconds: 1700000000123,
        server: 'time.example.test',
      );
      await store.write(value);

      final TimeOffsetStoreImpl reopened = TimeOffsetStoreImpl(
        database: database,
      );

      expect(await reopened.read(), value);
    });
  });
}
