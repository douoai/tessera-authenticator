import 'package:tessera_authenticator/domain/entities/account_summary.dart';

import '../security/account_payload_codec.dart';

/// Builds a secret-free summary from decrypted payload fields.
AccountSummary buildAccountSummary({
  required String id,
  required AccountPayload payload,
  required int sortIndex,
  required DateTime createdAt,
  required DateTime updatedAt,
}) {
  return AccountSummary(
    id: id,
    issuer: payload.issuer,
    accountName: payload.accountName,
    config: payload.config,
    sortIndex: sortIndex,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
