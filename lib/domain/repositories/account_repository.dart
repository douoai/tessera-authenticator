import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/core/time/time_sample.dart';

import '../entities/account_summary.dart';
import '../entities/otp_config.dart';
import '../entities/pending_account.dart';

/// Read/write boundary for accounts.
///
/// Implementations are the only layer allowed to touch decrypted secrets. All
/// returned models are secret-free.
abstract interface class AccountRepository {
  /// Returns every account ordered by [AccountSummary.sortIndex].
  ///
  /// Throws `VaultLockedException` when the vault is locked.
  Future<List<AccountSummary>> getAll();

  Future<AccountSummary?> findById(String id);

  /// Number of persisted accounts. Available while locked.
  Future<int> count();

  /// Persists a pending account and returns its secret-free summary.
  ///
  /// Consumes [pending]'s secret draft exactly once. Throws
  /// `DuplicateAccountException` when identity or secret already exist.
  Future<AccountSummary> addFromDraft(PendingAccount pending);

  /// Updates metadata and optionally replaces the secret.
  Future<AccountSummary> update({
    required String id,
    required AccountEdit edit,
  });

  Future<void> delete(String id);

  /// Persists a full manual ordering. [orderedIds] must contain every account.
  Future<void> reorder(List<String> orderedIds);

  /// Throws `DuplicateAccountException` when the draft would duplicate another
  /// account. [excludeAccountId] is ignored when editing that account.
  Future<void> assertNotDuplicate({
    required String draftId,
    required String issuer,
    required String accountName,
    String? excludeAccountId,
  });

  /// Generates current codes for [accounts] from a single [sample].
  ///
  /// Returns an unmodifiable map keyed by account id.
  Future<Map<String, String>> generateCodes({
    required List<AccountSummary> accounts,
    required TimeSample sample,
  });

  /// Computes a code for a pending draft without consuming it.
  Future<String> previewDraftCode({
    required String draftId,
    required OtpConfig config,
    required TimeSample sample,
  });

  /// Deletes every account and clears the in-memory vault.
  Future<void> deleteAll();

  /// Stores a secret draft and returns its opaque id.
  ///
  /// Exposed here so the add/edit flows never hold secret bytes.
  Future<String> putSecretDraft(SecretBytes secret);

  /// Discards a draft that will not be used.
  Future<void> discardSecretDraft(String draftId);
}
