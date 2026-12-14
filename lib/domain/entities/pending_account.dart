import 'package:equatable/equatable.dart';

import 'otp_config.dart';

/// Where a pending account came from.
enum AccountSource { scan, manual }

/// Validated account metadata plus a one-shot handle to its secret draft.
///
/// The secret itself lives in the data layer and is never part of this object,
/// so it is safe to store a [PendingAccount] in BLoC state.
final class PendingAccount extends Equatable {
  const PendingAccount({
    required this.draftId,
    required this.issuer,
    required this.accountName,
    required this.config,
    required this.source,
    this.labelIssuer,
  });

  final String draftId;
  final String issuer;
  final String accountName;
  final OtpConfig config;
  final AccountSource source;
  final String? labelIssuer;

  bool get hasIssuerConflict =>
      labelIssuer != null && labelIssuer!.isNotEmpty && labelIssuer != issuer;

  @override
  List<Object?> get props => <Object?>[
    draftId,
    issuer,
    accountName,
    config,
    source,
    labelIssuer,
  ];
}

/// Editable, secret-free fields for an existing account.
final class AccountEdit extends Equatable {
  const AccountEdit({
    required this.issuer,
    required this.accountName,
    required this.config,
    this.replacementDraftId,
  });

  final String issuer;
  final String accountName;
  final OtpConfig config;

  /// When set, the repository replaces the stored secret with this draft.
  final String? replacementDraftId;

  @override
  List<Object?> get props => <Object?>[
    issuer,
    accountName,
    config,
    replacementDraftId,
  ];
}
