// ignore_for_file: prefer_initializing_formals

import '../../domain/services/vault_controller.dart';
import '../security/secret_vault.dart';

/// Unlocks and locks the in-memory secret vault.
final class VaultControllerImpl implements VaultController {
  VaultControllerImpl({required SecretVault vault}) : _vault = vault;

  final SecretVault _vault;

  @override
  bool get isUnlocked => _vault.isUnlocked;

  @override
  Future<void> unlock() => _vault.load();

  @override
  Future<void> lock() => _vault.lock();
}
