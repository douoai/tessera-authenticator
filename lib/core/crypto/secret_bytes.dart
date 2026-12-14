import 'dart:typed_data';

/// Immutable wrapper around raw secret key material.
///
/// The wrapper keeps secret bytes out of accidental string interpolation and
/// offers deterministic zeroization. It intentionally does not implement
/// value equality: comparing secrets is never required by business logic and
/// would make accidental retention easier.
final class SecretBytes {
  /// Creates a secret from [bytes] by taking a defensive copy.
  SecretBytes(List<int> bytes)
    : _bytes = Uint8List.fromList(bytes),
      assert(bytes.isNotEmpty, 'Secret must not be empty');

  final Uint8List _bytes;
  bool _zeroized = false;

  int get length => _bytes.length;

  bool get isZeroized => _zeroized;

  /// Direct view for cryptographic operations.
  ///
  /// Callers must not retain, mutate, or copy this buffer beyond the current
  /// operation. Use [copy] when a copy is genuinely required.
  Uint8List get view {
    _ensureLive();
    return _bytes;
  }

  /// Returns an independent copy that the caller owns and must zeroize.
  Uint8List copy() {
    _ensureLive();
    return Uint8List.fromList(_bytes);
  }

  /// Overwrites the buffer with zeroes. Safe to call more than once.
  void zeroize() {
    if (_zeroized) {
      return;
    }
    _bytes.fillRange(0, _bytes.length, 0);
    _zeroized = true;
  }

  void _ensureLive() {
    if (_zeroized) {
      throw StateError('Secret has been zeroized');
    }
  }

  @override
  String toString() => 'SecretBytes(length: $length)';
}
