import 'dart:typed_data';

import 'package:tessera_authenticator/core/crypto/base32.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/entities/pending_account.dart';
import 'package:tessera_authenticator/domain/repositories/account_repository.dart';
import 'package:tessera_authenticator/domain/value_objects/otpauth_uri.dart';

/// Turns user input or a scanned URI into a secret-free pending account while
/// keeping the secret inside the data layer.
final class PrepareAccountUseCase {
  PrepareAccountUseCase({required AccountRepository accounts})
    : _accounts = accounts;

  static const int maxLabelCharacters = 256;

  final AccountRepository _accounts;

  Future<PendingAccount> fromUri(String raw) async {
    final details = OtpAuthUri.parse(raw);
    var transferred = false;
    try {
      final draftId = await _accounts.putSecretDraft(details.secret);
      transferred = true;
      return PendingAccount(
        draftId: draftId,
        issuer: details.issuer,
        accountName: details.accountName,
        config: details.config,
        source: AccountSource.scan,
        labelIssuer: details.labelIssuer,
      );
    } finally {
      if (!transferred) {
        details.dispose();
      }
    }
  }

  Future<PendingAccount> fromManual({
    required String issuer,
    required String accountName,
    required String secret,
    required OtpConfig config,
  }) async {
    if (!config.isValid) {
      throw const InvalidAccountDataException('invalid_config');
    }
    final normalizedIssuer = _validateLabel(issuer);
    final normalizedAccount = _validateLabel(accountName);
    if (normalizedIssuer.isEmpty && normalizedAccount.isEmpty) {
      throw const InvalidAccountDataException('invalid_label');
    }

    final trimmedSecret = secret.trim();
    if (trimmedSecret.isEmpty) {
      throw const InvalidOtpAuthUriException(OtpAuthError.missingSecret);
    }
    final Uint8List decoded;
    try {
      decoded = Base32.decode(trimmedSecret);
    } on FormatException {
      throw const InvalidOtpAuthUriException(OtpAuthError.invalidSecret);
    }
    if (decoded.isEmpty) {
      decoded.fillRange(0, decoded.length, 0);
      throw const InvalidOtpAuthUriException(OtpAuthError.invalidSecret);
    }

    final secretBytes = SecretBytes(decoded);
    decoded.fillRange(0, decoded.length, 0);
    var transferred = false;
    try {
      final draftId = await _accounts.putSecretDraft(secretBytes);
      transferred = true;
      return PendingAccount(
        draftId: draftId,
        issuer: normalizedIssuer,
        accountName: normalizedAccount,
        config: config,
        source: AccountSource.manual,
      );
    } finally {
      if (!transferred) {
        secretBytes.zeroize();
      }
    }
  }

  String _validateLabel(String value) {
    final trimmed = value.trim();
    if (trimmed.length > maxLabelCharacters) {
      throw const InvalidAccountDataException('label_too_long');
    }
    for (var index = 0; index < trimmed.length; index++) {
      final codeUnit = trimmed.codeUnitAt(index);
      if (codeUnit < 0x20 || codeUnit == 0x7F) {
        throw const InvalidAccountDataException('invalid_label');
      }
    }
    return trimmed;
  }
}
