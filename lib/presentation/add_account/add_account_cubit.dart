import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error/app_exception.dart';
import '../../domain/entities/otp_config.dart';
import '../../domain/entities/pending_account.dart';
import '../../domain/repositories/account_repository.dart';
import '../../domain/usecases/prepare_account_use_case.dart';

/// Secret-free state of the add-account flow.
///
/// Only an opaque [PendingAccount] handle is retained. The setup key itself is
/// owned by the data layer's draft store and never appears here.
final class AddAccountState extends Equatable {
  const AddAccountState({
    this.pending,
    this.busy = false,
    this.errorCode,
    this.saved = false,
  });

  final PendingAccount? pending;
  final bool busy;

  /// Stable, non-sensitive error identifier. Never the raw secret or URI.
  final String? errorCode;

  /// True once the draft was persisted as an account and must not be
  /// discarded.
  final bool saved;

  bool get hasPending => pending != null;

  AddAccountState copyWith({
    PendingAccount? pending,
    bool clearPending = false,
    bool? busy,
    String? errorCode,
    bool clearError = false,
    bool? saved,
  }) {
    return AddAccountState(
      pending: clearPending ? null : (pending ?? this.pending),
      busy: busy ?? this.busy,
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      saved: saved ?? this.saved,
    );
  }

  @override
  List<Object?> get props => <Object?>[pending, busy, errorCode, saved];
}

/// Coordinates the secret-free parts of adding an account: preparing a draft,
/// replacing its metadata, and discarding it exactly once when abandoned.
///
/// The caller keeps the secret transiently (manual text field) and passes it
/// directly to [prepareManual]; it is never stored in state.
final class AddAccountCubit extends Cubit<AddAccountState> {
  AddAccountCubit({
    required PrepareAccountUseCase prepareAccount,
    required AccountRepository accounts,
  }) : _prepareAccount = prepareAccount,
       _accounts = accounts,
       super(const AddAccountState());

  final PrepareAccountUseCase _prepareAccount;
  final AccountRepository _accounts;

  /// Prepares a manual draft.
  ///
  /// Returns the caught error (secret-free) for localized presentation, or
  /// `null` on success. A previous pending draft is discarded first so a
  /// single flow never leaks drafts.
  Future<Object?> prepareManual({
    required String issuer,
    required String accountName,
    required String secret,
    required OtpConfig config,
  }) async {
    if (state.busy) {
      return null;
    }
    await _releasePreviousPending();
    emit(const AddAccountState(busy: true));
    try {
      final pending = await _prepareAccount.fromManual(
        issuer: issuer,
        accountName: accountName,
        secret: secret,
        config: config,
      );
      emit(AddAccountState(pending: pending));
      return null;
    } on AppException catch (error) {
      _emitFailure(error.code);
      return error;
    } catch (error) {
      _emitFailure('unknown');
      return error;
    }
  }

  /// Prepares a draft from a scanned `otpauth://` URI.
  ///
  /// Never attaches the raw URI or the secret to state or errors.
  Future<Object?> prepareFromUri(String raw) async {
    if (state.busy) {
      return null;
    }
    await _releasePreviousPending();
    emit(const AddAccountState(busy: true));
    try {
      final pending = await _prepareAccount.fromUri(raw);
      emit(AddAccountState(pending: pending));
      return null;
    } on AppException catch (error) {
      _emitFailure(error.code);
      return error;
    } catch (error) {
      _emitFailure('unknown');
      return error;
    }
  }

  /// Takes ownership of an already prepared draft.
  void adopt(PendingAccount pending) {
    emit(AddAccountState(pending: pending));
  }

  /// Replaces the secret-free metadata while keeping the same draft handle.
  void replacePending(PendingAccount pending) {
    final current = state.pending;
    if (current == null || current.draftId != pending.draftId) {
      return;
    }
    emit(state.copyWith(pending: pending));
  }

  /// Marks the draft as consumed by a successful save.
  ///
  /// Clears the handle so a later [discard] cannot touch a saved secret.
  void markSaved() {
    emit(const AddAccountState(saved: true));
  }

  /// Discards the pending draft, if any. Safe to call more than once.
  Future<void> discard() async {
    final pending = state.pending;
    if (pending == null) {
      return;
    }
    emit(const AddAccountState());
    await _accounts.discardSecretDraft(pending.draftId);
  }

  /// Discards any pending draft, then closes the cubit.
  Future<void> disposeFlow() async {
    if (isClosed) {
      return;
    }
    await discard();
    if (!isClosed) {
      await close();
    }
  }

  Future<void> _releasePreviousPending() async {
    if (state.pending != null) {
      await discard();
    }
  }

  void _emitFailure(String code) {
    if (isClosed) {
      return;
    }
    emit(AddAccountState(errorCode: code));
  }
}
