import 'dart:developer' as developer;

import '../error/app_exception.dart';

/// Sink that receives already-rendered, redacted log lines.
abstract interface class LogSink {
  /// Writes one complete, single-line record.
  void write(String line);
}

/// Writes records to the Dart developer log under the `tessera` logger.
///
/// This sink never writes to stdout and never bypasses [SecureLogger]'s
/// redaction rules.
final class DeveloperLogSink implements LogSink {
  /// Creates a developer-log sink.
  const DeveloperLogSink();

  @override
  void write(String line) {
    developer.log(line, name: 'tessera');
  }
}

/// Structured logger that refuses to emit secret material.
///
/// Only scalar field values are retained. Values that look like TOTP URIs,
/// base32 secrets, base64 blobs, or long hexadecimal strings are replaced with
/// `<redacted>`, as are values of fields whose names mention secrets, passwords,
/// tokens, or keys. Exception values are represented by their runtime type and,
/// for [AppException], their stable [AppException.code]; exception messages and
/// payloads are never read.
final class SecureLogger {
  /// Creates a logger.
  ///
  /// [maxFieldLength] bounds the length of ordinary string field values.
  SecureLogger({LogSink? sink, this.enabled = true, this.maxFieldLength = 120})
    : _sink = sink ?? const DeveloperLogSink(),
      assert(maxFieldLength >= 0, 'maxFieldLength must not be negative');

  /// Whether records are emitted at all.
  final bool enabled;

  /// Maximum number of characters kept for ordinary string values.
  final int maxFieldLength;

  final LogSink _sink;

  static const String _redacted = '<redacted>';
  static const String _nonScalar = '<non-scalar>';

  static final RegExp _otpauthPattern = RegExp(
    'otpauth://',
    caseSensitive: false,
  );
  static final RegExp _base32Pattern = RegExp(r'[A-Z2-7](?:[ ]*[A-Z2-7]){15,}');
  static final RegExp _base64Pattern = RegExp(
    r'(?:[A-Za-z0-9+/_\-]{24,}|[A-Za-z0-9+/_\-]{22,}={1,2})',
  );
  static final RegExp _hexPattern = RegExp(r'[0-9a-fA-F]{32,}');
  static final RegExp _sensitiveNamePattern = RegExp(
    'secret|password|token|key',
    caseSensitive: false,
  );
  static final RegExp _controlPattern = RegExp(r'[\x00-\x1F\x7F]');
  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _keyNoisePattern = RegExp(r'[\s=]');

  /// Emits an informational record.
  void info(String event, [Map<String, Object?> fields = const {}]) {
    _write(event, fields);
  }

  /// Emits a warning record.
  void warn(String event, [Map<String, Object?> fields = const {}]) {
    _write(event, fields);
  }

  /// Emits an error record.
  ///
  /// Only the exception runtime type and, when available, its stable
  /// application code are recorded. The error message is never rendered.
  /// A stack trace is reduced to `stack=present`.
  void error(
    String event, {
    Object? error,
    StackTrace? stack,
    Map<String, Object?> fields = const {},
  }) {
    if (!enabled) {
      return;
    }
    final merged = <String, Object?>{...fields};
    final trusted = <String>{};
    if (error != null) {
      merged['error'] = error.runtimeType.toString();
      trusted.add('error');
      final failure = error;
      if (failure is AppException) {
        merged['code'] = failure.code;
        trusted.add('code');
      }
    }
    if (stack != null && stack != StackTrace.empty) {
      merged['stack'] = 'present';
      trusted.add('stack');
    }
    _write(event, merged, trustedFields: trusted);
  }

  void _write(
    String event,
    Map<String, Object?> fields, {
    Set<String> trustedFields = const <String>{},
  }) {
    if (!enabled) {
      return;
    }
    final buffer = StringBuffer(_renderEvent(event));
    fields.forEach((String name, Object? value) {
      final safeName = name.replaceAll(_keyNoisePattern, '_');
      buffer
        ..write(' ')
        ..write(safeName)
        ..write('=')
        ..write(
          _renderValue(
            value,
            sensitiveName: _isSensitiveName(name),
            trusted: trustedFields.contains(name),
          ),
        );
    });
    _sink.write(buffer.toString());
  }

  bool _isSensitiveName(String name) => _sensitiveNamePattern.hasMatch(name);

  String _renderEvent(String event) {
    final redacted = _redactString(event);
    if (redacted == _redacted) {
      return _redacted;
    }
    final singleLine = redacted.replaceAll(_controlPattern, ' ');
    return singleLine.replaceAll(_whitespacePattern, '_');
  }

  String _renderValue(
    Object? value, {
    required bool sensitiveName,
    bool trusted = false,
  }) {
    if (sensitiveName) {
      return _redacted;
    }
    if (value == null) {
      return 'null';
    }
    if (value is num || value is bool) {
      return value.toString();
    }
    if (value is! String) {
      return _nonScalar;
    }
    if (trusted) {
      return _truncate(value.replaceAll(_controlPattern, ' '));
    }
    final redacted = _redactString(value);
    if (redacted == _redacted) {
      return _redacted;
    }
    final singleLine = redacted.replaceAll(_controlPattern, ' ');
    return _truncate(singleLine);
  }

  String _redactString(String value) {
    if (_otpauthPattern.hasMatch(value) ||
        _base32Pattern.hasMatch(value) ||
        _base64Pattern.hasMatch(value) ||
        _hexPattern.hasMatch(value)) {
      return _redacted;
    }
    return value;
  }

  String _truncate(String value) {
    if (maxFieldLength <= 0) {
      return '';
    }
    if (value.length <= maxFieldLength) {
      return value;
    }
    return value.substring(0, maxFieldLength);
  }
}
