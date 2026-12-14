/// Controls whether decrypted account material is available in memory.
abstract interface class VaultController {
  bool get isUnlocked;

  /// Derives the cipher (creating or loading the master key if necessary) and
  /// decrypts every account into memory.
  Future<void> unlock();

  /// Zeroizes decrypted secrets and drops the in-memory key.
  Future<void> lock();
}
