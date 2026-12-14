import '../../core/time/time_source.dart';
import '../db/app_database.dart';

/// Drift-backed [TimeOffsetStore].
///
/// All three values are stored under stable keys and written in one
/// transaction. An unknown server is stored as an empty string and normalized
/// back to `null` by [read].
final class TimeOffsetStoreImpl implements TimeOffsetStore {
  /// Creates a store over [database].
  // ignore: prefer_initializing_formals
  TimeOffsetStoreImpl({required AppDatabase database}) : _database = database;

  final AppDatabase _database;

  /// Signed offset in milliseconds.
  ///
  /// Negative values are valid: they mean the device clock runs ahead.
  static const String keyOffsetMilliseconds = 'time.offset_ms';

  /// Unix epoch milliseconds at which the offset was measured.
  static const String keySyncedAtEpochMilliseconds = 'time.synced_at_ms';

  /// Server that supplied the offset.
  ///
  /// The empty string means "unknown" and reads back as `null`.
  static const String keyServer = 'time.server';

  /// Every key written by [write], in a stable order.
  static const List<String> allKeys = <String>[
    keyOffsetMilliseconds,
    keySyncedAtEpochMilliseconds,
    keyServer,
  ];

  static const int _int64Min = -9223372036854775808;
  static const int _int64Max = 9223372036854775807;

  /// Canonical stored form: an optional sign followed by decimal digits.
  ///
  /// `int.tryParse` is more lenient (it accepts surrounding whitespace and a
  /// `0x` prefix), so it is only used after this check passes.
  static final RegExp _decimalPattern = RegExp(r'^[+-]?[0-9]+$');

  /// Reads the cached offset in a single snapshot.
  ///
  /// Returns `null` when the offset or sync timestamp is missing or not a
  /// valid signed 64-bit integer. An absent or empty server yields `null`.
  @override
  Future<CachedTimeOffset?> read() async {
    final Map<String, String> raw = await _database.selectAllSettings();
    final int? offset = _parseInt64(raw[keyOffsetMilliseconds]);
    final int? syncedAt = _parseInt64(raw[keySyncedAtEpochMilliseconds]);
    if (offset == null || syncedAt == null) {
      return null;
    }
    final String? server = raw[keyServer];
    return CachedTimeOffset(
      offsetMilliseconds: offset,
      syncedAtEpochMilliseconds: syncedAt,
      server: server == null || server.isEmpty ? null : server,
    );
  }

  /// Writes all three values in one transaction.
  ///
  /// A `null` [CachedTimeOffset.server] is stored as the empty string.
  @override
  Future<void> write(CachedTimeOffset value) {
    return _database.writeSettings(<String, String>{
      keyOffsetMilliseconds: value.offsetMilliseconds.toString(),
      keySyncedAtEpochMilliseconds: value.syncedAtEpochMilliseconds.toString(),
      keyServer: value.server ?? '',
    });
  }

  static int? _parseInt64(String? raw) {
    if (raw == null || !_decimalPattern.hasMatch(raw)) {
      return null;
    }
    final int? value = int.tryParse(raw);
    if (value == null || value < _int64Min || value > _int64Max) {
      return null;
    }
    return value;
  }
}
