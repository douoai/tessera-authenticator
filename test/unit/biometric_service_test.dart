import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/core/platform/biometric_service.dart';
import 'package:tessera_authenticator/core/platform/biometric_service_impl.dart';

/// Deterministic stand-in for the plugin.
///
/// The `authMessages` parameter is widened to `Object?` so this fake does not
/// need to import `local_auth_platform_interface`, which is only a transitive
/// dependency.
final class _FakeLocalAuth extends LocalAuthentication {
  _FakeLocalAuth({
    this.deviceSupported = true,
    this.canCheck = true,
    this.available = const <BiometricType>[],
    this.authenticateResult = true,
    this.availabilityError,
  });

  bool deviceSupported;
  bool canCheck;
  List<BiometricType> available;

  /// `true`/`false` result or a throwable error.
  Object? authenticateResult;

  /// Thrown by every availability query when set.
  Object? availabilityError;

  int authenticateCalls = 0;
  String? lastReason;
  bool? lastBiometricOnly;
  bool? lastSensitiveTransaction;
  bool? lastPersistAcrossBackgrounding;

  @override
  Future<bool> isDeviceSupported() async {
    _throwAvailabilityError();
    return deviceSupported;
  }

  @override
  Future<bool> get canCheckBiometrics async {
    _throwAvailabilityError();
    return canCheck;
  }

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async {
    _throwAvailabilityError();
    return available;
  }

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<Object?> authMessages = const <Object?>[],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async {
    authenticateCalls += 1;
    lastReason = localizedReason;
    lastBiometricOnly = biometricOnly;
    lastSensitiveTransaction = sensitiveTransaction;
    lastPersistAcrossBackgrounding = persistAcrossBackgrounding;
    final Object? result = authenticateResult;
    if (result is bool) {
      return result;
    }
    if (result != null) {
      throw result;
    }
    return false;
  }

  void _throwAvailabilityError() {
    final Object? error = availabilityError;
    if (error != null) {
      throw error;
    }
  }
}

Future<BiometricError?> _authenticateError(
  LocalAuthBiometricService service,
) async {
  try {
    await service.authenticate(reason: 'Unlock Tessera', biometricOnly: true);
  } on BiometricException catch (error) {
    return error.reason;
  }
  return null;
}

void main() {
  group('availability', () {
    test(
      'maps every biometric family and keeps device credentials usable',
      () async {
        final _FakeLocalAuth localAuth = _FakeLocalAuth(
          available: const <BiometricType>[
            BiometricType.strong,
            BiometricType.weak,
            BiometricType.fingerprint,
            BiometricType.face,
            BiometricType.iris,
            BiometricType.strong,
          ],
        );
        final LocalAuthBiometricService service = LocalAuthBiometricService(
          localAuth: localAuth,
        );

        final BiometricAvailability availability = await service.availability();

        expect(availability.deviceSupported, isTrue);
        expect(availability.canUseDeviceCredential, isTrue);
        expect(availability.hasBiometrics, isTrue);
        expect(availability.canAuthenticate, isTrue);
        expect(availability.biometrics, <BiometricKind>[
          BiometricKind.strong,
          BiometricKind.weak,
          BiometricKind.fingerprint,
          BiometricKind.face,
          BiometricKind.iris,
        ]);
        expect(localAuth.authenticateCalls, 0);
      },
    );

    test(
      'reports only device credentials when no biometrics are enrolled',
      () async {
        final _FakeLocalAuth localAuth = _FakeLocalAuth(
          canCheck: false,
          available: const <BiometricType>[],
        );
        final LocalAuthBiometricService service = LocalAuthBiometricService(
          localAuth: localAuth,
        );

        final BiometricAvailability availability = await service.availability();

        expect(availability.deviceSupported, isTrue);
        expect(availability.canUseDeviceCredential, isTrue);
        expect(availability.hasBiometrics, isFalse);
        expect(availability.canAuthenticate, isTrue);
        expect(availability.biometrics, isEmpty);
      },
    );

    test('reports unavailable when the device is not supported', () async {
      final _FakeLocalAuth localAuth = _FakeLocalAuth(deviceSupported: false);
      final LocalAuthBiometricService service = LocalAuthBiometricService(
        localAuth: localAuth,
      );

      final BiometricAvailability availability = await service.availability();

      expect(availability, const BiometricAvailability.unavailable());
      expect(availability.deviceSupported, isFalse);
      expect(availability.canUseDeviceCredential, isFalse);
      expect(availability.canAuthenticate, isFalse);
    });

    test('degrades to unavailable on a PlatformException', () async {
      final _FakeLocalAuth localAuth = _FakeLocalAuth(
        availabilityError: PlatformException(code: 'NotAvailable'),
      );
      final LocalAuthBiometricService service = LocalAuthBiometricService(
        localAuth: localAuth,
      );

      final BiometricAvailability availability = await service.availability();

      expect(availability.deviceSupported, isFalse);
      expect(availability.biometrics, isEmpty);
      expect(availability.canUseDeviceCredential, isFalse);
    });

    test('degrades to unavailable on a LocalAuthException', () async {
      final _FakeLocalAuth localAuth = _FakeLocalAuth(
        availabilityError: const LocalAuthException(
          code: LocalAuthExceptionCode.noBiometricHardware,
        ),
      );
      final LocalAuthBiometricService service = LocalAuthBiometricService(
        localAuth: localAuth,
      );

      final BiometricAvailability availability = await service.availability();

      expect(availability.deviceSupported, isFalse);
      expect(availability.canAuthenticate, isFalse);
    });

    test('degrades to unavailable on an unexpected error', () async {
      final _FakeLocalAuth localAuth = _FakeLocalAuth(
        availabilityError: StateError('broken channel'),
      );
      final LocalAuthBiometricService service = LocalAuthBiometricService(
        localAuth: localAuth,
      );

      final BiometricAvailability availability = await service.availability();

      expect(availability, const BiometricAvailability.unavailable());
    });
  });

  group('authenticate', () {
    test(
      'passes the reason, biometricOnly, and hardening flags through',
      () async {
        final _FakeLocalAuth localAuth = _FakeLocalAuth(
          authenticateResult: true,
        );
        final LocalAuthBiometricService service = LocalAuthBiometricService(
          localAuth: localAuth,
        );

        await service.authenticate(
          reason: 'Unlock Tessera',
          biometricOnly: true,
        );

        expect(localAuth.authenticateCalls, 1);
        expect(localAuth.lastReason, 'Unlock Tessera');
        expect(localAuth.lastBiometricOnly, isTrue);
        expect(localAuth.lastSensitiveTransaction, isTrue);
        expect(localAuth.lastPersistAcrossBackgrounding, isTrue);
      },
    );

    test('forwards biometricOnly false so credentials are allowed', () async {
      final _FakeLocalAuth localAuth = _FakeLocalAuth(authenticateResult: true);
      final LocalAuthBiometricService service = LocalAuthBiometricService(
        localAuth: localAuth,
      );

      await service.authenticate(
        reason: 'Unlock Tessera',
        biometricOnly: false,
      );

      expect(localAuth.lastBiometricOnly, isFalse);
    });

    test('treats a false result as cancellation', () async {
      final _FakeLocalAuth localAuth = _FakeLocalAuth(
        authenticateResult: false,
      );
      final LocalAuthBiometricService service = LocalAuthBiometricService(
        localAuth: localAuth,
      );

      expect(await _authenticateError(service), BiometricError.cancelled);
      expect(localAuth.authenticateCalls, 1);
    });

    test('maps userCancelled to cancelled', () async {
      final _FakeLocalAuth localAuth = _FakeLocalAuth(
        authenticateResult: const LocalAuthException(
          code: LocalAuthExceptionCode.userCanceled,
        ),
      );
      final LocalAuthBiometricService service = LocalAuthBiometricService(
        localAuth: localAuth,
      );

      expect(await _authenticateError(service), BiometricError.cancelled);
    });

    test('maps systemCancelled and requested fallback to cancelled', () async {
      const List<LocalAuthExceptionCode> codes = <LocalAuthExceptionCode>[
        LocalAuthExceptionCode.systemCanceled,
        LocalAuthExceptionCode.userRequestedFallback,
      ];
      for (final LocalAuthExceptionCode code in codes) {
        final LocalAuthBiometricService service = LocalAuthBiometricService(
          localAuth: _FakeLocalAuth(
            authenticateResult: LocalAuthException(code: code),
          ),
        );

        expect(await _authenticateError(service), BiometricError.cancelled);
      }
    });

    test('maps a temporary lockout to lockedOut', () async {
      final LocalAuthBiometricService service = LocalAuthBiometricService(
        localAuth: _FakeLocalAuth(
          authenticateResult: const LocalAuthException(
            code: LocalAuthExceptionCode.temporaryLockout,
          ),
        ),
      );

      expect(await _authenticateError(service), BiometricError.lockedOut);
    });

    test('maps a biometric lockout to permanentlyLockedOut', () async {
      final LocalAuthBiometricService service = LocalAuthBiometricService(
        localAuth: _FakeLocalAuth(
          authenticateResult: const LocalAuthException(
            code: LocalAuthExceptionCode.biometricLockout,
          ),
        ),
      );

      expect(
        await _authenticateError(service),
        BiometricError.permanentlyLockedOut,
      );
    });

    test('maps missing enrollment and credentials to notEnrolled', () async {
      const List<LocalAuthExceptionCode> codes = <LocalAuthExceptionCode>[
        LocalAuthExceptionCode.noBiometricsEnrolled,
        LocalAuthExceptionCode.noCredentialsSet,
      ];
      for (final LocalAuthExceptionCode code in codes) {
        final LocalAuthBiometricService service = LocalAuthBiometricService(
          localAuth: _FakeLocalAuth(
            authenticateResult: LocalAuthException(code: code),
          ),
        );

        expect(await _authenticateError(service), BiometricError.notEnrolled);
      }
    });

    test('maps unusable hardware to unsupported or unavailable', () async {
      const Map<LocalAuthExceptionCode, BiometricError> cases =
          <LocalAuthExceptionCode, BiometricError>{
            LocalAuthExceptionCode.noBiometricHardware:
                BiometricError.unsupported,
            LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable:
                BiometricError.unavailable,
          };
      for (final MapEntry<LocalAuthExceptionCode, BiometricError> entry
          in cases.entries) {
        final LocalAuthBiometricService service = LocalAuthBiometricService(
          localAuth: _FakeLocalAuth(
            authenticateResult: LocalAuthException(code: entry.key),
          ),
        );

        expect(await _authenticateError(service), entry.value);
      }
    });

    test('maps a non-FragmentActivity host to failed', () async {
      final LocalAuthBiometricService service = LocalAuthBiometricService(
        localAuth: _FakeLocalAuth(
          authenticateResult: const LocalAuthException(
            code: LocalAuthExceptionCode.uiUnavailable,
            description: 'The current Activity must be a FragmentActivity.',
          ),
        ),
      );

      expect(await _authenticateError(service), BiometricError.failed);
    });

    test('maps unrecoverable plugin failures to failed', () async {
      const List<LocalAuthExceptionCode> codes = <LocalAuthExceptionCode>[
        LocalAuthExceptionCode.timeout,
        LocalAuthExceptionCode.authInProgress,
        LocalAuthExceptionCode.uiUnavailable,
        LocalAuthExceptionCode.deviceError,
        LocalAuthExceptionCode.unknownError,
      ];
      for (final LocalAuthExceptionCode code in codes) {
        final LocalAuthBiometricService service = LocalAuthBiometricService(
          localAuth: _FakeLocalAuth(
            authenticateResult: LocalAuthException(code: code),
          ),
        );

        expect(await _authenticateError(service), BiometricError.failed);
      }
    });

    test('maps legacy platform error codes', () async {
      const Map<String, BiometricError> cases = <String, BiometricError>{
        'NotAvailable': BiometricError.unsupported,
        'NotEnrolled': BiometricError.notEnrolled,
        'PasscodeNotSet': BiometricError.notEnrolled,
        'LockedOut': BiometricError.lockedOut,
        'PermanentlyLockedOut': BiometricError.permanentlyLockedOut,
        'biometricNotAvailable': BiometricError.unavailable,
        'no_biometrics_available': BiometricError.unavailable,
        'canceled': BiometricError.cancelled,
        'user_canceled': BiometricError.cancelled,
        'no_fragment_activity': BiometricError.failed,
      };
      for (final MapEntry<String, BiometricError> entry in cases.entries) {
        final LocalAuthBiometricService service = LocalAuthBiometricService(
          localAuth: _FakeLocalAuth(
            authenticateResult: PlatformException(code: entry.key),
          ),
        );

        expect(await _authenticateError(service), entry.value);
      }
    });

    test(
      'maps unknown platform codes to failed without leaking details',
      () async {
        final LocalAuthBiometricService service = LocalAuthBiometricService(
          localAuth: _FakeLocalAuth(
            authenticateResult: PlatformException(
              code: 'conversion_failed_token',
              message: 'secret host detail',
            ),
          ),
        );

        BiometricException? caught;
        try {
          await service.authenticate(
            reason: 'Unlock Tessera',
            biometricOnly: true,
          );
        } on BiometricException catch (error) {
          caught = error;
        }

        expect(caught, isNotNull);
        expect(caught?.reason, BiometricError.failed);
        expect(caught.toString(), isNot(contains('conversion_failed_token')));
        expect(caught.toString(), isNot(contains('secret host detail')));
      },
    );

    test('maps unexpected errors to failed', () async {
      final LocalAuthBiometricService service = LocalAuthBiometricService(
        localAuth: _FakeLocalAuth(
          authenticateResult: StateError('plugin crashed'),
        ),
      );

      expect(await _authenticateError(service), BiometricError.failed);
    });
  });
}
