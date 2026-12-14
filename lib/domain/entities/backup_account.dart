import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';

import 'otp_config.dart';

/// Secret-bearing account material used only inside the data layer for backup
/// export and restore import.
///
/// This type must never cross into presentation. Callers own the instance and
/// must call [dispose] (or transfer ownership explicitly) when finished.
final class BackupAccountSecret {
  BackupAccountSecret({
    required this.issuer,
    required this.accountName,
    required this.config,
    required this.secret,
    required this.sortIndex,
  });

  final String issuer;
  final String accountName;
  final OtpConfig config;
  final SecretBytes secret;
  final int sortIndex;

  void dispose() => secret.zeroize();

  @override
  String toString() => 'BackupAccountSecret(redacted)';
}
