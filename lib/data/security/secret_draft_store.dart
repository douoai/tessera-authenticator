import 'dart:collection';

import 'package:uuid/uuid.dart';

import '../../core/crypto/secret_bytes.dart';

/// Short-lived, in-memory storage for secrets that have been parsed or typed but
/// not yet saved.
///
/// Presentation code only ever receives the opaque draft id. The store bounds
/// memory, expires entries, and zeroizes everything it drops.
final class SecretDraftStore {
  SecretDraftStore({
    Uuid? uuid,
    this.ttl = const Duration(minutes: 10),
    this.maxDrafts = 8,
    DateTime Function()? clock,
  }) : _uuid = uuid ?? const Uuid(),
       _clock = clock ?? DateTime.now;

  final Duration ttl;
  final int maxDrafts;
  final Uuid _uuid;
  final DateTime Function() _clock;
  final LinkedHashMap<String, _DraftEntry> _entries =
      LinkedHashMap<String, _DraftEntry>();

  int get length {
    _sweep();
    return _entries.length;
  }

  /// Stores [secret] and transfers ownership to the store.
  String store(SecretBytes secret) {
    _sweep();
    while (_entries.length >= maxDrafts) {
      final oldestKey = _entries.keys.first;
      _entries.remove(oldestKey)?.secret.zeroize();
    }
    final id = _uuid.v4();
    _entries[id] = _DraftEntry(secret: secret, createdAt: _clock());
    return id;
  }

  /// Returns the secret without transferring ownership. Callers must not retain
  /// or zeroize it.
  SecretBytes? peek(String id) {
    _sweep();
    return _entries[id]?.secret;
  }

  /// Removes the entry and transfers ownership of the secret to the caller.
  SecretBytes? take(String id) {
    _sweep();
    return _entries.remove(id)?.secret;
  }

  void discard(String id) {
    _entries.remove(id)?.secret.zeroize();
  }

  void clear() {
    for (final entry in _entries.values) {
      entry.secret.zeroize();
    }
    _entries.clear();
  }

  void _sweep() {
    if (_entries.isEmpty) {
      return;
    }
    final now = _clock();
    final expired = <String>[];
    for (final entry in _entries.entries) {
      if (now.difference(entry.value.createdAt) >= ttl) {
        expired.add(entry.key);
      }
    }
    for (final key in expired) {
      _entries.remove(key)?.secret.zeroize();
    }
  }
}

final class _DraftEntry {
  const _DraftEntry({required this.secret, required this.createdAt});

  final SecretBytes secret;
  final DateTime createdAt;
}
