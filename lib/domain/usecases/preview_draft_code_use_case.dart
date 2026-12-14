import 'package:tessera_authenticator/core/time/time_sample.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/repositories/account_repository.dart';

/// Produces a live code for a pending draft without exposing its secret.
final class PreviewDraftCodeUseCase {
  PreviewDraftCodeUseCase({required AccountRepository accounts})
    : _accounts = accounts;

  final AccountRepository _accounts;

  Future<String> call({
    required String draftId,
    required OtpConfig config,
    required TimeSample sample,
  }) {
    return _accounts.previewDraftCode(
      draftId: draftId,
      config: config,
      sample: sample,
    );
  }
}
