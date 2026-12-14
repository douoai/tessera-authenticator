/// Android FLAG_SECURE / platform screenshot-protection boundary.
abstract interface class ScreenSecurity {
  /// Applies or clears the protection flag.
  Future<void> setSecure(bool enabled);

  /// Last successfully applied value, or `null` when unsupported.
  bool? get appliedValue;
}
