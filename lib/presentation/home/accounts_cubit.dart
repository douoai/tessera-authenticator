import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error/app_exception.dart';
import '../../core/time/time_sample.dart';
import '../../core/time/time_source.dart';
import '../../domain/entities/account_summary.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/pending_account.dart';
import '../../domain/repositories/account_repository.dart';

/// Secret-free home state: summaries, generated codes, and the shared time
/// sample used by both the codes and the countdown rings.
final class AccountsState extends Equatable {
  const AccountsState({
    this.accounts = const <AccountSummary>[],
    this.codes = const <String, String>{},
    this.sample,
    this.query = '',
    this.sortMode = AccountSortOrder.custom,
    this.loading = true,
    this.errorCode,
  });

  final List<AccountSummary> accounts;
  final Map<String, String> codes;
  final TimeSample? sample;
  final String query;
  final AccountSortOrder sortMode;
  final bool loading;
  final String? errorCode;

  List<AccountSummary> get visibleAccounts {
    final normalizedQuery = query.trim().toLowerCase();
    final filtered = normalizedQuery.isEmpty
        ? List<AccountSummary>.of(accounts)
        : accounts
              .where(
                (account) =>
                    account.issuer.toLowerCase().contains(normalizedQuery) ||
                    account.accountName.toLowerCase().contains(normalizedQuery),
              )
              .toList();
    if (sortMode == AccountSortOrder.alphabetical) {
      filtered.sort((first, second) {
        final byTitle = first.title.toLowerCase().compareTo(
          second.title.toLowerCase(),
        );
        if (byTitle != 0) {
          return byTitle;
        }
        return first.subtitle.toLowerCase().compareTo(
          second.subtitle.toLowerCase(),
        );
      });
    } else {
      filtered.sort(
        (first, second) => first.sortIndex.compareTo(second.sortIndex),
      );
    }
    return List<AccountSummary>.unmodifiable(filtered);
  }

  bool get hasAccounts => accounts.isNotEmpty;
  bool get isSearching => query.trim().isNotEmpty;

  String? codeFor(AccountSummary account) => codes[account.id];

  int secondsRemaining(AccountSummary account) {
    final current = sample;
    if (current == null) {
      return account.config.period;
    }
    return current.secondsRemainingFor(
      period: account.config.period,
      t0Seconds: account.config.t0Seconds,
    );
  }

  double remainingFraction(AccountSummary account) {
    final current = sample;
    if (current == null) {
      return 1;
    }
    return current.remainingFractionFor(
      period: account.config.period,
      t0Seconds: account.config.t0Seconds,
    );
  }

  AccountsState copyWith({
    List<AccountSummary>? accounts,
    Map<String, String>? codes,
    TimeSample? sample,
    String? query,
    AccountSortOrder? sortMode,
    bool? loading,
    String? errorCode,
    bool clearSample = false,
    bool clearError = false,
  }) {
    return AccountsState(
      accounts: accounts ?? this.accounts,
      codes: codes ?? this.codes,
      sample: clearSample ? null : (sample ?? this.sample),
      query: query ?? this.query,
      sortMode: sortMode ?? this.sortMode,
      loading: loading ?? this.loading,
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
    );
  }

  @override
  List<Object?> get props => <Object?>[
    accounts,
    codes,
    sample,
    query,
    sortMode,
    loading,
    errorCode,
  ];
}

/// Loads accounts and keeps codes/countdowns in sync with the single time ticker.
final class AccountsCubit extends Cubit<AccountsState> {
  AccountsCubit({
    required AccountRepository repository,
    required TimeSource timeSource,
    AccountSortOrder initialSortOrder = AccountSortOrder.custom,
  }) : _repository = repository,
       _timeSource = timeSource,
       super(AccountsState(sortMode: initialSortOrder));

  final AccountRepository _repository;
  final TimeSource _timeSource;

  // The subscription is created in start() and cancelled in stop()/close();
  // the lint only inspects the creating function.
  // ignore: cancel_subscriptions
  StreamSubscription<TimeSample>? _subscription;
  final Map<String, int> _steps = <String, int>{};
  int _generation = 0;
  bool _started = false;
  bool _refreshingCodes = false;

  Future<void> start() async {
    if (_started) {
      await reload();
      return;
    }
    _started = true;
    _subscription = _timeSource.ticks.listen(_onTick);
    _timeSource.startTicking();
    await reload();
  }

  Future<void> stop() async {
    _started = false;
    // Cancel the shared timer synchronously. Widget disposal runs synchronously
    // and test bindings assert that no timer outlives the tree; awaiting the
    // stream cancellation first would leave the periodic timer pending.
    _timeSource.stopTicking();
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) {
      await subscription.cancel();
    }
    _steps.clear();
    _generation++;
    if (!isClosed) {
      emit(const AccountsState(loading: false));
    }
  }

  Future<void> reload() async {
    final generation = ++_generation;
    if (!isClosed) {
      emit(state.copyWith(loading: true, clearError: true));
    }
    try {
      final accounts = await _repository.getAll();
      final sample = _timeSource.current;
      final codes = await _repository.generateCodes(
        accounts: accounts,
        sample: sample,
      );
      if (generation != _generation || isClosed) {
        return;
      }
      _recordSteps(accounts, sample);
      emit(
        AccountsState(
          accounts: accounts,
          codes: codes,
          sample: sample,
          query: state.query,
          sortMode: state.sortMode,
          loading: false,
        ),
      );
    } on VaultLockedException {
      if (generation == _generation && !isClosed) {
        emit(const AccountsState(loading: false));
      }
    } on AppException catch (error) {
      if (generation == _generation && !isClosed) {
        // Keep the last good list and codes on screen; the banner above the
        // list reports the failure and offers a retry.
        emit(state.copyWith(loading: false, errorCode: error.code));
      }
    } catch (_) {
      if (generation == _generation && !isClosed) {
        emit(state.copyWith(loading: false, errorCode: 'unknown'));
      }
    }
  }

  void setQuery(String value) {
    if (value == state.query) {
      return;
    }
    emit(state.copyWith(query: value));
  }

  void clearQuery() => setQuery('');

  void setSortMode(AccountSortOrder mode) {
    if (mode == state.sortMode) {
      return;
    }
    emit(state.copyWith(sortMode: mode));
  }

  Future<AccountSummary> addAccount(PendingAccount pending) async {
    final summary = await _repository.addFromDraft(pending);
    await reload();
    return summary;
  }

  Future<AccountSummary> updateAccount({
    required String id,
    required AccountEdit edit,
  }) async {
    final summary = await _repository.update(id: id, edit: edit);
    await reload();
    return summary;
  }

  Future<void> deleteAccount(String id) async {
    await _repository.delete(id);
    await reload();
  }

  Future<void> reorder(List<String> orderedIds) async {
    await _repository.reorder(orderedIds);
    await reload();
  }

  Future<void> deleteAllAccounts() async {
    await _repository.deleteAll();
    await reload();
  }

  void _onTick(TimeSample sample) {
    if (isClosed) {
      return;
    }
    final accounts = state.accounts;
    if (accounts.isEmpty) {
      emit(state.copyWith(sample: sample));
      return;
    }
    var stepChanged = false;
    for (final account in accounts) {
      final step = sample.counterFor(
        period: account.config.period,
        t0Seconds: account.config.t0Seconds,
      );
      if (_steps[account.id] != step) {
        stepChanged = true;
        break;
      }
    }
    if (!stepChanged) {
      emit(state.copyWith(sample: sample));
      return;
    }
    if (_refreshingCodes) {
      return;
    }
    unawaited(_refreshCodes(sample));
  }

  Future<void> _refreshCodes(TimeSample sample) async {
    _refreshingCodes = true;
    final generation = ++_generation;
    final accounts = state.accounts;
    try {
      final codes = await _repository.generateCodes(
        accounts: accounts,
        sample: sample,
      );
      if (generation != _generation || isClosed) {
        return;
      }
      _recordSteps(accounts, sample);
      emit(state.copyWith(codes: codes, sample: sample, clearError: true));
    } on VaultLockedException {
      if (generation == _generation && !isClosed) {
        emit(const AccountsState(loading: false));
      }
    } on AppException catch (error) {
      if (generation == _generation && !isClosed) {
        emit(state.copyWith(errorCode: error.code));
      }
    } catch (_) {
      if (generation == _generation && !isClosed) {
        emit(state.copyWith(errorCode: 'unknown'));
      }
    } finally {
      _refreshingCodes = false;
    }
  }

  void _recordSteps(List<AccountSummary> accounts, TimeSample sample) {
    _steps.clear();
    for (final account in accounts) {
      _steps[account.id] = sample.counterFor(
        period: account.config.period,
        t0Seconds: account.config.t0Seconds,
      );
    }
  }

  @override
  Future<void> close() async {
    _timeSource.stopTicking();
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) {
      await subscription.cancel();
    }
    return super.close();
  }
}
