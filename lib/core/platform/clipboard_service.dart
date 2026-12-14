/// Clipboard boundary with best-effort automatic clearing.
abstract interface class ClipboardService {
  /// Copies [value] and, when [autoClear] is true and [autoClearAfter] is
  /// non-null, clears the clipboard later only if it still contains that exact
  /// value.
  ///
  /// [autoClear] exists because `autoClearAfter: null` on its own is ambiguous
  /// between "use the service default" and "never clear".
  Future<void> copySensitive(
    String value, {
    Duration? autoClearAfter,
    bool autoClear = true,
  });
}
