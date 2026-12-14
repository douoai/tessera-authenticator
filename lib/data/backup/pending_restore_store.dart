import 'package:uuid/uuid.dart';

import '../../domain/entities/backup_account.dart';

/// App-scoped, in-memory hand-off between backup inspection and restore.
///
/// The store owns decrypted accounts between [BackupService.inspectBackup] and
/// [BackupService.applyRestore]. Entries are never persisted or logged, are
/// bounded by [maxEntries], and expire after [ttl]. Every path that drops an
/// entry without transferring it zeroizes the associated secrets.
final class PendingRestoreStore {
  /// Creates a store.
  ///
  /// [maxEntries] must be at least 1; the default keeps only the most recent
  /// inspection so a second preview cannot leave an older decrypt resident.
  /// [ttl] must not be negative.
  PendingRestoreStore({
    Duration ttl = const Duration(minutes: 10),
    int maxEntries = 1,
  }) : _ttl = ttl,
       _maxEntries = maxEntries {
    if (maxEntries < 1) {
      throw ArgumentError('maxEntries must be at least 1');
    }
    if (ttl.isNegative) {
      throw ArgumentError('ttl must not be negative');
    }
  }

  static const Uuid _uuid = Uuid();

  final Duration _ttl;
  final int _maxEntries;
  final Map<String, _PendingRestore> _entries = <String, _PendingRestore>{};

  /// Number of live entries after sweeping expired ones.
  int get length {
    _sweep();
    return _entries.length;
  }

  /// Stores [accounts] and returns an opaque random token.
  ///
  /// Ownership of [accounts] transfers to the store. Older entries are evicted
  /// (and zeroized) so at most [maxEntries] remain. [createdAt] is used for the
  /// TTL clock and exists for tests.
  String put(List<BackupAccountSecret> accounts, {DateTime? createdAt}) {
    final now = createdAt ?? DateTime.now();
    _sweep();
    while (_entries.length >= _maxEntries) {
      _evictOldest();
    }
    var token = _uuid.v4();
    while (_entries.containsKey(token)) {
      token = _uuid.v4();
    }
    _entries[token] = _PendingRestore(
      accounts: accounts,
      expiresAt: now.add(_ttl),
    );
    return token;
  }

  /// Removes and returns the accounts for [token].
  ///
  /// The caller takes ownership and must dispose the returned list. Returns
  /// `null` when the token is unknown or expired.
  List<BackupAccountSecret>? take(String token) {
    _sweep();
    return _entries.remove(token)?.accounts;
  }

  /// Returns the accounts for [token] without transferring ownership.
  ///
  /// Returns `null` when the token is unknown or expired. Callers must not
  /// dispose or retain the returned list.
  List<BackupAccountSecret>? peek(String token) {
    _sweep();
    return _entries[token]?.accounts;
  }

  /// Drops [token] and zeroizes its accounts. Unknown tokens are ignored.
  void discard(String token) {
    _sweep();
    _entries.remove(token)?.dispose();
  }

  /// Drops every entry and zeroizes all accounts.
  void clear() {
    for (final entry in _entries.values) {
      entry.dispose();
    }
    _entries.clear();
  }

  void _sweep() {
    final instant = DateTime.now();
    final expired = _entries.entries
        .where((entry) => !instant.isBefore(entry.value.expiresAt))
        .map((entry) => entry.key)
        .toList(growable: false);
    for (final token in expired) {
      _entries.remove(token)?.dispose();
    }
  }

  void _evictOldest() {
    String? oldestToken;
    DateTime? oldestExpiry;
    for (final entry in _entries.entries) {
      if (oldestExpiry == null ||
          entry.value.expiresAt.isBefore(oldestExpiry)) {
        oldestToken = entry.key;
        oldestExpiry = entry.value.expiresAt;
      }
    }
    if (oldestToken != null) {
      _entries.remove(oldestToken)?.dispose();
    }
  }
}

final class _PendingRestore {
  _PendingRestore({required this.accounts, required this.expiresAt});

  final List<BackupAccountSecret> accounts;
  final DateTime expiresAt;

  void dispose() {
    for (final account in accounts) {
      account.dispose();
    }
  }
}
