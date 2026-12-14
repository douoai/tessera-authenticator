import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/core/time/time_sample.dart';
import 'package:tessera_authenticator/domain/entities/account_summary.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/entities/pending_account.dart';
import 'package:tessera_authenticator/domain/repositories/account_repository.dart';
import 'package:tessera_authenticator/presentation/home/accounts_cubit.dart';

import '../helpers/test_harness.dart';

final class _FlakyRepository implements AccountRepository {
  _FlakyRepository(this._inner);

  final AccountRepository _inner;
  bool failing = false;

  Future<T> _guard<T>(Future<T> Function() action) {
    if (failing) {
      throw const DatabaseException();
    }
    return action();
  }

  @override
  Future<List<AccountSummary>> getAll() => _guard(_inner.getAll);

  @override
  Future<AccountSummary?> findById(String id) =>
      _guard(() => _inner.findById(id));

  @override
  Future<int> count() => _inner.count();

  @override
  Future<AccountSummary> addFromDraft(PendingAccount pending) =>
      _inner.addFromDraft(pending);

  @override
  Future<AccountSummary> update({
    required String id,
    required AccountEdit edit,
  }) => _inner.update(id: id, edit: edit);

  @override
  Future<void> delete(String id) => _inner.delete(id);

  @override
  Future<void> reorder(List<String> orderedIds) => _inner.reorder(orderedIds);

  @override
  Future<void> assertNotDuplicate({
    required String draftId,
    required String issuer,
    required String accountName,
    String? excludeAccountId,
  }) => _inner.assertNotDuplicate(
    draftId: draftId,
    issuer: issuer,
    accountName: accountName,
    excludeAccountId: excludeAccountId,
  );

  @override
  Future<Map<String, String>> generateCodes({
    required List<AccountSummary> accounts,
    required TimeSample sample,
  }) => _guard(() => _inner.generateCodes(accounts: accounts, sample: sample));

  @override
  Future<String> previewDraftCode({
    required String draftId,
    required OtpConfig config,
    required TimeSample sample,
  }) =>
      _inner.previewDraftCode(draftId: draftId, config: config, sample: sample);

  @override
  Future<void> deleteAll() => _inner.deleteAll();

  @override
  Future<String> putSecretDraft(SecretBytes secret) =>
      _inner.putSecretDraft(secret);

  @override
  Future<void> discardSecretDraft(String draftId) =>
      _inner.discardSecretDraft(draftId);
}

void main() {
  test('a failed reload keeps the last account list on screen', () async {
    final TestHarness harness = await TestHarness.create();
    addTearDown(harness.dispose);
    final AccountSummary account = await harness.seedAccount();
    final _FlakyRepository repository = _FlakyRepository(harness.repository);
    final AccountsCubit cubit = AccountsCubit(
      repository: repository,
      timeSource: harness.timeSource,
    );
    addTearDown(cubit.close);

    await cubit.start();
    expect(cubit.state.accounts, hasLength(1));
    expect(cubit.state.codeFor(account), isNotNull);

    repository.failing = true;
    await cubit.reload();

    expect(cubit.state.loading, isFalse);
    expect(cubit.state.errorCode, 'database_failure');
    // The list and the codes must survive so the UI can show the banner over
    // the accounts instead of falling back to the empty state.
    expect(cubit.state.accounts, hasLength(1));
    expect(cubit.state.codeFor(account), isNotNull);

    await cubit.stop();
  });
}
