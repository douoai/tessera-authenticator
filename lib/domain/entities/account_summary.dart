import 'package:equatable/equatable.dart';

import 'otp_config.dart';

/// Secret-free projection of an account, safe to hold in BLoC state and widgets.
///
/// The TOTP secret never appears in this class; codes are produced on demand by
/// the data layer.
final class AccountSummary extends Equatable {
  const AccountSummary({
    required this.id,
    required this.issuer,
    required this.accountName,
    required this.config,
    required this.sortIndex,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String issuer;
  final String accountName;
  final OtpConfig config;
  final int sortIndex;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get hasIssuer => issuer.trim().isNotEmpty;

  /// Primary line shown on a card.
  String get title => hasIssuer ? issuer : accountName;

  /// Secondary line shown on a card (empty when the issuer is absent).
  String get subtitle => hasIssuer ? accountName : '';

  AccountSummary copyWith({
    String? issuer,
    String? accountName,
    OtpConfig? config,
    int? sortIndex,
    DateTime? updatedAt,
  }) {
    return AccountSummary(
      id: id,
      issuer: issuer ?? this.issuer,
      accountName: accountName ?? this.accountName,
      config: config ?? this.config,
      sortIndex: sortIndex ?? this.sortIndex,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object> get props => <Object>[
    id,
    issuer,
    accountName,
    config,
    sortIndex,
    createdAt,
    updatedAt,
  ];
}
