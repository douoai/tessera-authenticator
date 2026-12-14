import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../error/app_exception.dart';
import 'biometric_service.dart';

/// [BiometricService] backed by the `local_auth` plugin.
///
/// `local_auth` 3.x reports failures as [LocalAuthException] values; legacy
/// [PlatformException] codes are still mapped defensively because platform
/// implementations and host configuration errors can surface either way.
final class LocalAuthBiometricService implements BiometricService {
  LocalAuthBiometricService({LocalAuthentication? localAuth})
    : _localAuth = localAuth ?? LocalAuthentication();

  final LocalAuthentication _localAuth;

  /// Describes what the device can currently authenticate.
  ///
  /// Never throws: every plugin failure degrades to
  /// [BiometricAvailability.unavailable].
  @override
  Future<BiometricAvailability> availability() async {
    try {
      final bool deviceSupported = await _localAuth.isDeviceSupported();
      if (!deviceSupported) {
        return const BiometricAvailability.unavailable();
      }
      final bool canCheckBiometrics = await _localAuth.canCheckBiometrics;
      final List<BiometricType> enrolled = await _localAuth
          .getAvailableBiometrics();
      final Set<BiometricKind> kinds = <BiometricKind>{};
      if (canCheckBiometrics) {
        for (final BiometricType type in enrolled) {
          kinds.add(_mapBiometricType(type));
        }
      }
      return BiometricAvailability(
        deviceSupported: true,
        biometrics: List<BiometricKind>.unmodifiable(kinds),
        canUseDeviceCredential: true,
      );
    } on PlatformException {
      return const BiometricAvailability.unavailable();
    } on LocalAuthException {
      return const BiometricAvailability.unavailable();
    } catch (_) {
      return const BiometricAvailability.unavailable();
    }
  }

  /// Prompts for biometric (or device-credential) authentication.
  ///
  /// Throws [BiometricException] with a precise reason on any failure. The
  /// prompt is marked as a sensitive transaction and survives backgrounding so
  /// a brief app switch does not abort it.
  @override
  Future<void> authenticate({
    required String reason,
    required bool biometricOnly,
  }) async {
    final bool authenticated;
    try {
      authenticated = await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: biometricOnly,
        persistAcrossBackgrounding: true,
        sensitiveTransaction: true,
      );
    } on LocalAuthException catch (error) {
      throw BiometricException(_mapLocalAuthException(error));
    } on PlatformException catch (error) {
      throw BiometricException(_mapPlatformException(error));
    } catch (_) {
      throw const BiometricException(BiometricError.failed);
    }
    if (!authenticated) {
      throw const BiometricException(BiometricError.cancelled);
    }
  }
}

/// Maps every biometric family reported by `local_auth` to our domain enum.
BiometricKind _mapBiometricType(BiometricType type) {
  switch (type) {
    case BiometricType.strong:
      return BiometricKind.strong;
    case BiometricType.weak:
      return BiometricKind.weak;
    case BiometricType.fingerprint:
      return BiometricKind.fingerprint;
    case BiometricType.face:
      return BiometricKind.face;
    case BiometricType.iris:
      return BiometricKind.iris;
  }
}

/// Maps a `local_auth` 3.x exception to a user-relevant failure reason.
///
/// The description is intentionally not preserved: it may contain host detail
/// and is not needed by callers.
BiometricError _mapLocalAuthException(LocalAuthException error) {
  switch (error.code) {
    case LocalAuthExceptionCode.userCanceled:
    case LocalAuthExceptionCode.systemCanceled:
    case LocalAuthExceptionCode.userRequestedFallback:
      return BiometricError.cancelled;
    case LocalAuthExceptionCode.temporaryLockout:
      return BiometricError.lockedOut;
    case LocalAuthExceptionCode.biometricLockout:
      return BiometricError.permanentlyLockedOut;
    case LocalAuthExceptionCode.noCredentialsSet:
    case LocalAuthExceptionCode.noBiometricsEnrolled:
      return BiometricError.notEnrolled;
    case LocalAuthExceptionCode.noBiometricHardware:
      return BiometricError.unsupported;
    case LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable:
      return BiometricError.unavailable;
    case LocalAuthExceptionCode.uiUnavailable:
      // local_auth 3.x reports a non-FragmentActivity host here (formerly the
      // `no_fragment_activity` platform code), so treat it as a hard failure
      // rather than an unsupported device.
      return BiometricError.failed;
    case LocalAuthExceptionCode.authInProgress:
    case LocalAuthExceptionCode.timeout:
    case LocalAuthExceptionCode.deviceError:
    case LocalAuthExceptionCode.unknownError:
      return BiometricError.failed;
  }
}

/// Maps legacy platform-channel error codes to our domain reasons.
///
/// Unknown codes become [BiometricError.failed]; the raw code is never exposed.
BiometricError _mapPlatformException(PlatformException error) {
  switch (error.code) {
    case 'NotAvailable':
      return BiometricError.unsupported;
    case 'NotEnrolled':
    case 'PasscodeNotSet':
      return BiometricError.notEnrolled;
    case 'LockedOut':
      return BiometricError.lockedOut;
    case 'PermanentlyLockedOut':
      return BiometricError.permanentlyLockedOut;
    case 'biometricNotAvailable':
    case 'no_biometrics_available':
      return BiometricError.unavailable;
    case 'canceled':
    case 'user_canceled':
      return BiometricError.cancelled;
    case 'no_fragment_activity':
      return BiometricError.failed;
    default:
      return BiometricError.failed;
  }
}
