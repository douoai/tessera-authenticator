import 'package:equatable/equatable.dart';

/// Biometric sensor families exposed by the platform.
enum BiometricKind { fingerprint, face, iris, strong, weak }

/// What authentication the device can currently perform.
final class BiometricAvailability extends Equatable {
  const BiometricAvailability({
    required this.deviceSupported,
    required this.biometrics,
    required this.canUseDeviceCredential,
  });

  const BiometricAvailability.unavailable()
    : deviceSupported = false,
      biometrics = const <BiometricKind>[],
      canUseDeviceCredential = false;

  final bool deviceSupported;
  final List<BiometricKind> biometrics;

  /// Whether a device PIN/pattern/password fallback is usable.
  final bool canUseDeviceCredential;

  bool get hasBiometrics => biometrics.isNotEmpty;
  bool get canAuthenticate => hasBiometrics || canUseDeviceCredential;

  @override
  List<Object> get props => <Object>[
    deviceSupported,
    biometrics,
    canUseDeviceCredential,
  ];
}

/// Device-authentication boundary.
///
/// Implementations throw `BiometricException` with a precise reason and must
/// never return success after the user cancels or authentication fails.
abstract interface class BiometricService {
  Future<BiometricAvailability> availability();

  /// Prompts the user. Throws `BiometricException` on failure.
  ///
  /// When [biometricOnly] is true, no device-credential fallback is offered.
  Future<void> authenticate({
    required String reason,
    required bool biometricOnly,
  });
}
