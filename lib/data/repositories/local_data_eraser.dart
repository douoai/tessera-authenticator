import 'package:tessera_authenticator/data/db/app_database.dart';
import 'package:tessera_authenticator/data/security/key_manager.dart';
import 'package:tessera_authenticator/data/security/secret_draft_store.dart';
import 'package:tessera_authenticator/data/security/secret_vault.dart';

/// Erases every local account, preference, and the master key.
///
/// This is intentionally a separate data-layer service so the UI cannot perform
/// a partial reset.
final class LocalDataEraser {
  LocalDataEraser({
    required AppDatabase database,
    required KeyManager keyManager,
    required SecretVault vault,
    required SecretDraftStore drafts,
  }) : _database = database,
       _keyManager = keyManager,
       _vault = vault,
       _drafts = drafts;

  final AppDatabase _database;
  final KeyManager _keyManager;
  final SecretVault _vault;
  final SecretDraftStore _drafts;

  Future<void> eraseAll() async {
    await _vault.lock();
    await _database.deleteAllAccounts();
    await _database.deleteSettingsByPrefix('');
    await _keyManager.reset();
    _drafts.clear();
  }
}
