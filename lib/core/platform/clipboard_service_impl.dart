import 'dart:async';

import 'package:flutter/services.dart';

import 'clipboard_service.dart';

/// [ClipboardService] that removes copied OTP codes after a delay.
///
/// Clearing is best effort: the clipboard is only overwritten when it still
/// holds the exact value this service copied, so a later copy made by the user
/// or another app is never destroyed. Values are never logged.
final class ClipboardServiceImpl implements ClipboardService {
  ClipboardServiceImpl({this.defaultClearAfter = const Duration(seconds: 30)});

  /// Delay used when [copySensitive] is not given an explicit duration.
  ///
  /// `null` disables automatic clearing.
  final Duration? defaultClearAfter;

  Timer? _clearTimer;

  @override
  Future<void> copySensitive(
    String value, {
    Duration? autoClearAfter,
    bool autoClear = true,
  }) async {
    _clearTimer?.cancel();
    _clearTimer = null;

    await Clipboard.setData(ClipboardData(text: value));

    if (!autoClear) {
      return;
    }
    final Duration? effective = autoClearAfter ?? defaultClearAfter;
    if (effective == null) {
      return;
    }
    if (effective <= Duration.zero) {
      // Zero (or negative) means "clear as soon as the copy is visible".
      await _clearIfUnchanged(value);
      return;
    }
    _clearTimer = Timer(effective, () {
      unawaited(_clearIfUnchanged(value));
    });
  }

  /// Cancels a pending clear. Safe to call more than once.
  void dispose() {
    _clearTimer?.cancel();
    _clearTimer = null;
  }

  Future<void> _clearIfUnchanged(String value) async {
    try {
      final ClipboardData? current = await Clipboard.getData(
        Clipboard.kTextPlain,
      );
      if (current?.text != value) {
        return;
      }
      await Clipboard.setData(const ClipboardData(text: ''));
    } on PlatformException {
      // Reading or writing the clipboard failed; leave it untouched.
      return;
    } on MissingPluginException {
      // No clipboard implementation on this platform.
      return;
    }
  }
}
