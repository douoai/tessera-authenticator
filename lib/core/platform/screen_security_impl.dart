import 'package:flutter/services.dart';

import 'screen_security.dart';

/// Applies Android `FLAG_SECURE` through the host activity's method channel.
///
/// The native side is best effort: when the channel is missing (tests, desktop)
/// or rejects the call, the failure is swallowed and [appliedValue] becomes
/// `null` instead of surfacing an exception to the UI.
final class MethodChannelScreenSecurity implements ScreenSecurity {
  MethodChannelScreenSecurity() : _channel = const MethodChannel(channelName);

  /// Channel served by `MainActivity` for screen-protection requests.
  static const String channelName = 'com.tessera.authenticator/security';

  static const String _setSecureMethod = 'setSecure';

  final MethodChannel _channel;

  bool? _appliedValue;

  @override
  bool? get appliedValue => _appliedValue;

  @override
  Future<void> setSecure(bool enabled) async {
    try {
      await _channel.invokeMethod<void>(_setSecureMethod, <String, Object?>{
        'enabled': enabled,
      });
      _appliedValue = enabled;
    } on PlatformException {
      _appliedValue = null;
    } on MissingPluginException {
      _appliedValue = null;
    }
  }
}
