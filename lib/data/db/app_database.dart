import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// Encrypted account rows.
///
/// Only non-sensitive coordinates are stored in clear: an opaque UUID, the
/// order index, timestamps, and two keyed HMACs used for duplicate detection.
/// Issuer, account name, OTP parameters, and the secret are inside [payload].
class AccountRecords extends Table {
  TextColumn get id => text()();

  /// AES-256-GCM ciphertext of [AccountPayloadCodec].
  BlobColumn get payload => blob()();

  BlobColumn get nonce => blob()();

  BlobColumn get mac => blob()();

  IntColumn get keyVersion => integer()();

  /// HMAC-SHA256(masterKey, normalized issuer + account name).
  BlobColumn get identityHmac => blob()();

  /// HMAC-SHA256(masterKey, secret bytes) for cross-identity duplicate warnings.
  BlobColumn get secretHmac => blob()();

  IntColumn get sortIndex => integer()();

  IntColumn get createdAt => integer()();

  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => <Set<Column<Object>>>[
    <Column<Object>>{identityHmac},
  ];
}

/// Non-sensitive key/value settings.
class SettingRecords extends Table {
  TextColumn get key => text()();

  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{key};
}

/// Local SQLite schema.
///
/// The database itself is not encrypted; secrets are encrypted per record. The
/// file is excluded from Android backup and device transfer by the manifest.
@DriftDatabase(tables: <Type>[AccountRecords, SettingRecords])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator migrator) async {
      await migrator.createAll();
    },
    onUpgrade: (Migrator migrator, int from, int to) async {
      // Version 1 is the initial schema. Future migrations must be additive and
      // tested with generated schema snapshots; never drop account rows.
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      // Overwrite freed pages so deleted ciphertext does not linger.
      await customStatement('PRAGMA secure_delete = ON');
    },
  );

  Future<List<AccountRecord>> selectAllAccounts() {
    return (select(accountRecords)
          ..orderBy(<OrderClauseGenerator<$AccountRecordsTable>>[
            (table) => OrderingTerm(expression: table.sortIndex),
          ]))
        .get();
  }

  Future<AccountRecord?> selectAccountById(String id) {
    return (select(
      accountRecords,
    )..where((table) => table.id.equals(id))).getSingleOrNull();
  }

  Future<AccountRecord?> selectAccountByIdentityHmac(Uint8List hmac) {
    return (select(
      accountRecords,
    )..where((table) => table.identityHmac.equals(hmac))).getSingleOrNull();
  }

  Future<AccountRecord?> selectAccountBySecretHmac(Uint8List hmac) {
    return (select(
      accountRecords,
    )..where((table) => table.secretHmac.equals(hmac))).getSingleOrNull();
  }

  Future<int> selectAccountCount() async {
    final expression = accountRecords.id.count();
    final row = await (selectOnly(
      accountRecords,
    )..addColumns(<Expression<Object>>[expression])).getSingle();
    return row.read(expression) ?? 0;
  }

  Future<int> nextSortIndex() async {
    final expression = accountRecords.sortIndex.max();
    final row = await (selectOnly(
      accountRecords,
    )..addColumns(<Expression<Object>>[expression])).getSingle();
    final current = row.read(expression);
    return current == null ? 0 : current + 1;
  }

  Future<void> insertAccount(AccountRecordsCompanion row) {
    return into(accountRecords).insert(row);
  }

  Future<void> updateAccount(String id, AccountRecordsCompanion row) {
    return (update(
      accountRecords,
    )..where((table) => table.id.equals(id))).write(row);
  }

  Future<void> deleteAccountById(String id) {
    return (delete(accountRecords)..where((table) => table.id.equals(id))).go();
  }

  Future<void> deleteAllAccounts() => delete(accountRecords).go();

  /// Persists a complete manual ordering in one transaction.
  Future<void> applyOrder(List<String> orderedIds) {
    return transaction(() async {
      for (var index = 0; index < orderedIds.length; index++) {
        await (update(accountRecords)
              ..where((table) => table.id.equals(orderedIds[index])))
            .write(AccountRecordsCompanion(sortIndex: Value<int>(index)));
      }
    });
  }

  Future<Map<String, String>> selectAllSettings() async {
    final rows = await select(settingRecords).get();
    return <String, String>{for (final row in rows) row.key: row.value};
  }

  Future<String?> selectSetting(String key) async {
    final row = await (select(
      settingRecords,
    )..where((table) => table.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> writeSettings(Map<String, String> values) {
    return transaction(() async {
      for (final entry in values.entries) {
        await into(settingRecords).insertOnConflictUpdate(
          SettingRecordsCompanion.insert(key: entry.key, value: entry.value),
        );
      }
    });
  }

  Future<void> deleteSettingsByPrefix(String prefix) {
    return (delete(
      settingRecords,
    )..where((table) => table.key.like('$prefix%'))).go();
  }
}
