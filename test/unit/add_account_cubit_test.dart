import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/crypto/base32.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/services/totp_engine.dart';
import 'package:tessera_authenticator/presentation/add_account/add_account_cubit.dart';

import '../helpers/test_harness.dart';

void main() {
  late TestHarness harness;
  late AddAccountCubit cubit;

  // The harness exposes the raw secret bytes as ASCII; manual entry expects
  // the Base32 text that decodes to those bytes.
  final String manualSecret = Base32.encode(
    utf8.encode(TestHarness.defaultSecretAscii),
  );

  setUp(() async {
    harness = await TestHarness.create();
    cubit = AddAccountCubit(
      prepareAccount: harness.dependencies.prepareAccount,
      accounts: harness.dependencies.accounts,
    );
  });

  tearDown(() async {
    await cubit.disposeFlow();
    harness.drafts.clear();
    await harness.dispose();
  });

  test('prepareManual stores only a draft handle in state', () async {
    final error = await cubit.prepareManual(
      issuer: 'Acme',
      accountName: 'alice@example.com',
      secret: manualSecret,
      config: const OtpConfig(),
    );

    expect(error, isNull);
    final pending = cubit.state.pending;
    expect(pending, isNotNull);
    expect(pending!.issuer, 'Acme');
    expect(pending.accountName, 'alice@example.com');
    expect(pending.draftId, isNotEmpty);
    expect(cubit.state.errorCode, isNull);
    expect(harness.drafts.length, 1);

    final code = await harness.dependencies.previewDraftCode(
      draftId: pending.draftId,
      config: pending.config,
      sample: harness.timeSource.current,
    );
    final secret = SecretBytes(utf8.encode(TestHarness.defaultSecretAscii));
    final expected = const TotpEngine().generateCode(
      secret: secret,
      config: pending.config,
      utcTime: TestHarness.fixedNow,
    );
    secret.zeroize();
    expect(code, expected);

    await cubit.discard();
    expect(cubit.state.pending, isNull);
    expect(harness.drafts.length, 0);
  });

  test('invalid Base32 reports a stable code without a draft', () async {
    final error = await cubit.prepareManual(
      issuer: 'Acme',
      accountName: 'alice@example.com',
      secret: 'not base32!',
      config: const OtpConfig(),
    );

    expect(error, isA<InvalidOtpAuthUriException>());
    expect(cubit.state.errorCode, 'invalid_otpauth_uri');
    expect(cubit.state.pending, isNull);
    expect(harness.drafts.length, 0);
  });

  test('empty labels are rejected before storing a draft', () async {
    final error = await cubit.prepareManual(
      issuer: '   ',
      accountName: '',
      secret: manualSecret,
      config: const OtpConfig(),
    );

    expect(error, isA<InvalidAccountDataException>());
    expect(cubit.state.errorCode, 'invalid_label');
    expect(cubit.state.pending, isNull);
    expect(harness.drafts.length, 0);
  });

  test('prepareFromUri adopts a scanned draft', () async {
    final base32 = Base32.encode(utf8.encode(TestHarness.defaultSecretAscii));
    final raw =
        'otpauth://totp/Acme:alice%40example.com'
        '?secret=$base32&issuer=Acme&algorithm=SHA1&digits=6&period=30';

    final error = await cubit.prepareFromUri(raw);

    expect(error, isNull);
    final pending = cubit.state.pending;
    expect(pending, isNotNull);
    expect(pending!.issuer, 'Acme');
    expect(pending.accountName, 'alice@example.com');
    expect(pending.config.digits, 6);
    expect(pending.config.period, 30);
    expect(harness.drafts.length, 1);
  });

  test('markSaved prevents the draft from being discarded', () async {
    await cubit.prepareManual(
      issuer: 'Acme',
      accountName: 'alice@example.com',
      secret: manualSecret,
      config: const OtpConfig(),
    );
    expect(harness.drafts.length, 1);

    cubit.markSaved();
    expect(cubit.state.pending, isNull);
    expect(cubit.state.saved, isTrue);

    await cubit.discard();
    expect(cubit.state.saved, isTrue);
    expect(harness.drafts.length, 1);
  });
}
