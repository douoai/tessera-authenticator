import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/core/platform/biometric_service.dart';
import 'package:tessera_authenticator/domain/entities/app_settings.dart';
import 'package:tessera_authenticator/presentation/lock/auth_cubit.dart';

import '../helpers/test_harness.dart';

const BiometricAvailability _pinOnly = BiometricAvailability(
  deviceSupported: true,
  biometrics: <BiometricKind>[],
  canUseDeviceCredential: true,
);

void main() {
  test(
    'removing biometrics auto-disables biometric-only and persists it',
    () async {
      final harness = await TestHarness.create(
        settings: const AppSettings(lockEnabled: true, biometricOnly: true),
      );
      addTearDown(harness.dispose);
      harness.biometrics.availabilityResult = _pinOnly;

      await harness.authCubit.initialize();

      expect(harness.authCubit.state.status, AuthStatus.locked);
      expect(harness.authCubit.state.biometricOnlyAutoDisabled, isTrue);
      expect(harness.authCubit.state.availability.hasBiometrics, isFalse);
      expect(
        harness.authCubit.state.availability.canUseDeviceCredential,
        isTrue,
      );

      final AppSettings saved = await harness.settingsRepository.load();
      expect(saved.biometricOnly, isFalse);
      expect(saved.lockEnabled, isTrue);
    },
  );

  test(
    'biometrics disappearing in the background disables the strict mode',
    () async {
      final harness = await TestHarness.create(
        settings: const AppSettings(lockEnabled: true, biometricOnly: true),
      );
      addTearDown(harness.dispose);

      await harness.authCubit.initialize();
      expect(harness.authCubit.state.status, AuthStatus.locked);
      expect(harness.authCubit.state.biometricOnlyAutoDisabled, isFalse);

      // The user removes every enrolled fingerprint while the app is hidden.
      harness.biometrics.availabilityResult = _pinOnly;
      await harness.authCubit.refreshAvailability();

      expect(harness.authCubit.state.status, AuthStatus.locked);
      expect(harness.authCubit.state.biometricOnlyAutoDisabled, isTrue);
      expect((await harness.settingsRepository.load()).biometricOnly, isFalse);
    },
  );

  test('the notice can be dismissed without changing any setting', () async {
    final harness = await TestHarness.create(
      settings: const AppSettings(lockEnabled: true, biometricOnly: true),
    );
    addTearDown(harness.dispose);
    harness.biometrics.availabilityResult = _pinOnly;

    await harness.authCubit.initialize();
    expect(harness.authCubit.state.biometricOnlyAutoDisabled, isTrue);

    harness.authCubit.dismissBiometricOnlyNotice();

    expect(harness.authCubit.state.biometricOnlyAutoDisabled, isFalse);
    expect((await harness.settingsRepository.load()).lockEnabled, isTrue);
  });

  test('a failed unlock stays locked and never exposes a code', () async {
    final harness = await TestHarness.create(
      settings: const AppSettings(lockEnabled: true),
    );
    addTearDown(harness.dispose);

    await harness.authCubit.initialize();
    expect(harness.authCubit.state.status, AuthStatus.locked);

    harness.biometrics.failWith = BiometricError.cancelled;
    await harness.authCubit.unlock(reason: 'Unlock Tessera');

    expect(harness.authCubit.state.status, AuthStatus.locked);
    expect(harness.authCubit.state.error, AuthErrorKind.cancelled);
    expect(harness.authCubit.state.authenticating, isFalse);
    expect(harness.authCubit.state.isUnlocked, isFalse);
  });
}
