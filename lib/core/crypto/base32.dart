import 'dart:typed_data';

/// Strict RFC 4648 base32 codec used for OTP secrets.
///
/// Decoding accepts uppercase and lowercase input and ignores ASCII spaces
/// (`0x20`) and hyphens (`0x2D`) anywhere in the input. Padding (`=`) is
/// allowed only at the end. Rejections throw [FormatException] with messages
/// that never include the rejected secret material.
final class Base32 {
  const Base32._();

  /// Standard RFC 4648 alphabet (no padding character).
  static const String alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  /// Maximum accepted input length, in characters, before normalization.
  ///
  /// This bounds both memory use and the work done by [decode] on hostile
  /// input. 8192 characters decode to at most 5120 bytes.
  static const int maxInputLength = 8192;

  static const int _spaceCodeUnit = 0x20;
  static const int _hyphenCodeUnit = 0x2D;
  static const int _paddingCodeUnit = 0x3D;

  /// Decodes [input] into raw bytes.
  ///
  /// Throws [FormatException] for empty input, oversized input, invalid
  /// characters, invalid length, misplaced padding, or non-zero trailing bits.
  static Uint8List decode(String input) {
    if (input.isEmpty) {
      throw const FormatException('empty base32 input');
    }
    if (input.length > maxInputLength) {
      throw const FormatException('base32 input is too long');
    }

    final compact = _compact(input);
    if (compact.isEmpty) {
      throw const FormatException('empty base32 input');
    }

    final paddingIndex = compact.indexOf('=');
    final String body;
    var paddingCount = 0;
    if (paddingIndex < 0) {
      body = compact;
    } else {
      body = compact.substring(0, paddingIndex);
      for (var index = paddingIndex; index < compact.length; index++) {
        if (compact.codeUnitAt(index) != _paddingCodeUnit) {
          throw const FormatException('invalid base32 padding');
        }
      }
      paddingCount = compact.length - paddingIndex;
    }

    if (body.isEmpty) {
      throw const FormatException('empty base32 input');
    }

    final remainder = body.length % 8;
    if (paddingCount == 0) {
      if (remainder == 1 || remainder == 3 || remainder == 6) {
        throw const FormatException('invalid base32 length');
      }
    } else {
      final expectedPadding = switch (remainder) {
        2 => 6,
        4 => 4,
        5 => 3,
        7 => 1,
        _ => -1,
      };
      if (expectedPadding != paddingCount) {
        throw const FormatException('invalid base32 padding');
      }
    }

    final output = Uint8List((body.length * 5) ~/ 8);
    var sourceIndex = 0;
    var outputIndex = 0;

    while (sourceIndex + 8 <= body.length) {
      final values = _readValues(body, sourceIndex, 8);
      output[outputIndex++] = (values[0] << 3) | (values[1] >> 2);
      output[outputIndex++] =
          ((values[1] & 0x03) << 6) | (values[2] << 1) | (values[3] >> 4);
      output[outputIndex++] = ((values[3] & 0x0F) << 4) | (values[4] >> 1);
      output[outputIndex++] =
          ((values[4] & 0x01) << 7) | (values[5] << 2) | (values[6] >> 3);
      output[outputIndex++] = ((values[6] & 0x07) << 5) | values[7];
      sourceIndex += 8;
    }

    switch (body.length - sourceIndex) {
      case 2:
        final pair = _readValues(body, sourceIndex, 2);
        if ((pair[1] & 0x03) != 0) {
          throw const FormatException('invalid base32 trailing bits');
        }
        output[outputIndex++] = (pair[0] << 3) | (pair[1] >> 2);
      case 4:
        final quad = _readValues(body, sourceIndex, 4);
        if ((quad[3] & 0x0F) != 0) {
          throw const FormatException('invalid base32 trailing bits');
        }
        output[outputIndex++] = (quad[0] << 3) | (quad[1] >> 2);
        output[outputIndex++] =
            ((quad[1] & 0x03) << 6) | (quad[2] << 1) | (quad[3] >> 4);
      case 5:
        final quint = _readValues(body, sourceIndex, 5);
        if ((quint[4] & 0x01) != 0) {
          throw const FormatException('invalid base32 trailing bits');
        }
        output[outputIndex++] = (quint[0] << 3) | (quint[1] >> 2);
        output[outputIndex++] =
            ((quint[1] & 0x03) << 6) | (quint[2] << 1) | (quint[3] >> 4);
        output[outputIndex++] = ((quint[3] & 0x0F) << 4) | (quint[4] >> 1);
      case 7:
        final seven = _readValues(body, sourceIndex, 7);
        if ((seven[6] & 0x07) != 0) {
          throw const FormatException('invalid base32 trailing bits');
        }
        output[outputIndex++] = (seven[0] << 3) | (seven[1] >> 2);
        output[outputIndex++] =
            ((seven[1] & 0x03) << 6) | (seven[2] << 1) | (seven[3] >> 4);
        output[outputIndex++] = ((seven[3] & 0x0F) << 4) | (seven[4] >> 1);
        output[outputIndex++] =
            ((seven[4] & 0x01) << 7) | (seven[5] << 2) | (seven[6] >> 3);
      default:
        break;
    }

    return output;
  }

  /// Encodes [bytes] as uppercase standard base32.
  ///
  /// Padding is omitted unless [padding] is `true`. Bytes outside `0..255`
  /// raise an [ArgumentError].
  static String encode(List<int> bytes, {bool padding = false}) {
    final output = StringBuffer();
    var index = 0;

    while (index + 5 <= bytes.length) {
      final b0 = _byteAt(bytes, index);
      final b1 = _byteAt(bytes, index + 1);
      final b2 = _byteAt(bytes, index + 2);
      final b3 = _byteAt(bytes, index + 3);
      final b4 = _byteAt(bytes, index + 4);
      output
        ..write(alphabet[b0 >> 3])
        ..write(alphabet[((b0 & 0x07) << 2) | (b1 >> 6)])
        ..write(alphabet[(b1 >> 1) & 0x1F])
        ..write(alphabet[((b1 & 0x01) << 4) | (b2 >> 4)])
        ..write(alphabet[((b2 & 0x0F) << 1) | (b3 >> 7)])
        ..write(alphabet[(b3 >> 2) & 0x1F])
        ..write(alphabet[((b3 & 0x03) << 3) | (b4 >> 5)])
        ..write(alphabet[b4 & 0x1F]);
      index += 5;
    }

    final remainder = bytes.length - index;
    var paddingCount = 0;
    switch (remainder) {
      case 1:
        {
          final b0 = _byteAt(bytes, index);
          output
            ..write(alphabet[b0 >> 3])
            ..write(alphabet[(b0 & 0x07) << 2]);
          paddingCount = 6;
        }
      case 2:
        {
          final b0 = _byteAt(bytes, index);
          final b1 = _byteAt(bytes, index + 1);
          output
            ..write(alphabet[b0 >> 3])
            ..write(alphabet[((b0 & 0x07) << 2) | (b1 >> 6)])
            ..write(alphabet[(b1 >> 1) & 0x1F])
            ..write(alphabet[(b1 & 0x01) << 4]);
          paddingCount = 4;
        }
      case 3:
        {
          final b0 = _byteAt(bytes, index);
          final b1 = _byteAt(bytes, index + 1);
          final b2 = _byteAt(bytes, index + 2);
          output
            ..write(alphabet[b0 >> 3])
            ..write(alphabet[((b0 & 0x07) << 2) | (b1 >> 6)])
            ..write(alphabet[(b1 >> 1) & 0x1F])
            ..write(alphabet[((b1 & 0x01) << 4) | (b2 >> 4)])
            ..write(alphabet[(b2 & 0x0F) << 1]);
          paddingCount = 3;
        }
      case 4:
        {
          final b0 = _byteAt(bytes, index);
          final b1 = _byteAt(bytes, index + 1);
          final b2 = _byteAt(bytes, index + 2);
          final b3 = _byteAt(bytes, index + 3);
          output
            ..write(alphabet[b0 >> 3])
            ..write(alphabet[((b0 & 0x07) << 2) | (b1 >> 6)])
            ..write(alphabet[(b1 >> 1) & 0x1F])
            ..write(alphabet[((b1 & 0x01) << 4) | (b2 >> 4)])
            ..write(alphabet[((b2 & 0x0F) << 1) | (b3 >> 7)])
            ..write(alphabet[(b3 >> 2) & 0x1F])
            ..write(alphabet[(b3 & 0x03) << 3]);
          paddingCount = 1;
        }
      default:
        break;
    }

    if (padding) {
      for (var count = 0; count < paddingCount; count++) {
        output.write('=');
      }
    }

    return output.toString();
  }

  /// Returns [input] trimmed, without ASCII spaces or hyphens, uppercased, and
  /// without trailing `=` padding.
  ///
  /// This performs no alphabet validation; [decode] is responsible for that.
  static String normalize(String input) {
    final buffer = StringBuffer();
    final trimmed = input.trim();
    for (var index = 0; index < trimmed.length; index++) {
      final codeUnit = trimmed.codeUnitAt(index);
      if (codeUnit == _spaceCodeUnit || codeUnit == _hyphenCodeUnit) {
        continue;
      }
      buffer.writeCharCode(codeUnit);
    }

    final upper = buffer.toString().toUpperCase();
    var end = upper.length;
    while (end > 0 && upper.codeUnitAt(end - 1) == _paddingCodeUnit) {
      end--;
    }
    return upper.substring(0, end);
  }

  static String _compact(String input) {
    final buffer = StringBuffer();
    for (var index = 0; index < input.length; index++) {
      final codeUnit = input.codeUnitAt(index);
      if (codeUnit == _spaceCodeUnit || codeUnit == _hyphenCodeUnit) {
        continue;
      }
      buffer.writeCharCode(codeUnit);
    }
    return buffer.toString();
  }

  static List<int> _readValues(String body, int start, int count) {
    final values = List<int>.filled(count, 0);
    for (var index = 0; index < count; index++) {
      final value = _valueAt(body, start + index);
      if (value < 0) {
        throw const FormatException('invalid base32 character');
      }
      values[index] = value;
    }
    return values;
  }

  static int _valueAt(String input, int index) {
    final codeUnit = input.codeUnitAt(index);
    if (codeUnit >= 0x41 && codeUnit <= 0x5A) {
      return codeUnit - 0x41;
    }
    if (codeUnit >= 0x61 && codeUnit <= 0x7A) {
      return codeUnit - 0x61;
    }
    if (codeUnit >= 0x32 && codeUnit <= 0x37) {
      return codeUnit - 0x32 + 26;
    }
    return -1;
  }

  static int _byteAt(List<int> bytes, int index) {
    final value = bytes[index];
    if (value < 0 || value > 0xFF) {
      throw ArgumentError('byte value must be within 0..255');
    }
    return value;
  }
}
