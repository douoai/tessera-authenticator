import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app_dependencies.dart';
import '../../core/error/app_exception.dart';
import '../../core/time/time_sample.dart';
import '../../domain/entities/otp_config.dart';
import '../../domain/entities/pending_account.dart';
import '../../domain/usecases/prepare_account_use_case.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_scope.dart';
import '../home/accounts_cubit.dart';
import '../shared/error_text.dart';
import '../shared/otp_config_format.dart';
import '../shared/widgets/countdown_ring.dart';
import '../shared/widgets/otp_code_text.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'add_account_cubit.dart';
import 'widgets/otp_config_editor.dart';

/// Review screen: shows a live code, allows metadata edits, and saves.
///
/// The screen reacts to the single shared [TimeSource.ticks] stream; it never
/// creates a timer of its own. The secret stays in the data layer, so every
/// value held here is safe to display and rebuild.
class AccountPreviewScreen extends StatefulWidget {
  const AccountPreviewScreen({required this.pending, super.key});

  final PendingAccount pending;

  @override
  State<AccountPreviewScreen> createState() => _AccountPreviewScreenState();
}

class _AccountPreviewScreenState extends State<AccountPreviewScreen> {
  late final TextEditingController _issuerController;
  late final TextEditingController _accountController;
  final GlobalKey<OtpConfigEditorState> _configKey =
      GlobalKey<OtpConfigEditorState>();

  AddAccountCubit? _cubit;
  AppDependencies? _deps;
  StreamSubscription<TimeSample>? _tickSubscription;
  late OtpConfig _config;
  late TimeSample _sample;

  String? _code;
  bool _codeUnavailable = false;
  String? _codeErrorText;
  int _codeGeneration = 0;

  bool _editing = false;
  bool _saving = false;
  bool _duplicate = false;
  bool _allowPop = false;
  String? _saveError;
  String? _labelError;

  @override
  void initState() {
    super.initState();
    _config = widget.pending.config;
    _issuerController = TextEditingController(text: widget.pending.issuer);
    _accountController = TextEditingController(
      text: widget.pending.accountName,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_deps != null) {
      return;
    }
    final deps = AppScope.of(context).dependencies;
    _deps = deps;
    _cubit = context.read<AddAccountCubit>();
    if (!_cubit!.state.hasPending) {
      _cubit!.adopt(widget.pending);
    }
    _sample = deps.timeSource.current;
    _tickSubscription = deps.timeSource.ticks.listen(_onTick);
    unawaited(_refreshCode());
  }

  @override
  void dispose() {
    unawaited(_tickSubscription?.cancel() ?? Future<void>.value());
    _issuerController.dispose();
    _accountController.dispose();
    final cubit = _cubit;
    if (cubit != null) {
      // Safety net for routes removed programmatically. A saved draft has
      // already been cleared, so this cannot discard a persisted secret.
      unawaited(cubit.discard());
    }
    super.dispose();
  }

  void _onTick(TimeSample sample) {
    if (!mounted) {
      return;
    }
    setState(() => _sample = sample);
    unawaited(_refreshCode());
  }

  Future<void> _refreshCode() async {
    final deps = _deps;
    if (deps == null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final generation = ++_codeGeneration;
    final config = _config;
    final sample = _sample;
    try {
      final code = await deps.previewDraftCode(
        draftId: widget.pending.draftId,
        config: config,
        sample: sample,
      );
      if (!mounted || generation != _codeGeneration) {
        return;
      }
      setState(() {
        _code = code;
        _codeUnavailable = false;
        _codeErrorText = null;
      });
    } on OtpUnavailableException {
      if (!mounted || generation != _codeGeneration) {
        return;
      }
      setState(() {
        _code = null;
        _codeUnavailable = true;
        _codeErrorText = null;
      });
    } on AppException catch (error) {
      if (!mounted || generation != _codeGeneration) {
        return;
      }
      setState(() {
        _code = null;
        _codeUnavailable = false;
        _codeErrorText = errorText(l10n, error);
      });
    } catch (_) {
      if (!mounted || generation != _codeGeneration) {
        return;
      }
      setState(() {
        _code = null;
        _codeUnavailable = false;
        _codeErrorText = l10n.unknownError;
      });
    }
  }

  void _handleConfigChanged(OtpConfig config) {
    if (!mounted) {
      return;
    }
    setState(() => _config = config);
    unawaited(_refreshCode());
  }

  String? _validateLabel(String value, AppLocalizations l10n) {
    final trimmed = value.trim();
    if (trimmed.length > PrepareAccountUseCase.maxLabelCharacters) {
      return l10n.errLabelTooLong;
    }
    for (var index = 0; index < trimmed.length; index++) {
      final int codeUnit = trimmed.codeUnitAt(index);
      if (codeUnit < 0x20 || codeUnit == 0x7F) {
        return l10n.errInvalidLabel;
      }
    }
    return null;
  }

  String? _validateLabels(AppLocalizations l10n) {
    final issuer = _issuerController.text.trim();
    final accountName = _accountController.text.trim();
    if (issuer.isEmpty && accountName.isEmpty) {
      return l10n.errInvalidLabel;
    }
    return _validateLabel(issuer, l10n) ?? _validateLabel(accountName, l10n);
  }

  void _toggleEditing() {
    if (_editing) {
      final state = _configKey.currentState;
      if (state != null && !state.isValid) {
        return;
      }
    }
    setState(() {
      _editing = !_editing;
      _duplicate = false;
      _saveError = null;
      _labelError = null;
    });
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final cubit = _cubit;
    final deps = _deps;
    if (cubit == null || deps == null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final accountsCubit = context.read<AccountsCubit>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final configState = _configKey.currentState;
    if (configState != null && !configState.isValid) {
      setState(() => _editing = true);
      return;
    }
    final config = configState?.config ?? _config;
    final String? labelError = _validateLabels(l10n);
    if (labelError != null) {
      setState(() {
        _labelError = labelError;
        _editing = true;
      });
      return;
    }

    final issuer = _issuerController.text.trim();
    final accountName = _accountController.text.trim();
    final edited = PendingAccount(
      draftId: widget.pending.draftId,
      issuer: issuer,
      accountName: accountName,
      config: config,
      source: widget.pending.source,
      labelIssuer: widget.pending.labelIssuer,
    );

    setState(() {
      _saving = true;
      _duplicate = false;
      _saveError = null;
      _labelError = null;
    });
    try {
      await deps.accounts.assertNotDuplicate(
        draftId: edited.draftId,
        issuer: edited.issuer,
        accountName: edited.accountName,
      );
      await accountsCubit.addAccount(edited);
      if (!mounted) {
        return;
      }
      cubit.markSaved();
      messenger.showSnackBar(SnackBar(content: Text(l10n.accountAdded)));
      _allowPop = true;
      navigator.popUntil((route) => route.isFirst);
    } on DuplicateAccountException {
      if (!mounted) {
        return;
      }
      setState(() => _duplicate = true);
    } on AppException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _saveError = errorText(l10n, error));
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _saveError = l10n.unknownError);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  /// True when the editing form differs from the draft prepared so far.
  bool get _hasUnsavedChanges {
    if (!_editing) {
      return false;
    }
    final String issuer = _issuerController.text.trim();
    final String accountName = _accountController.text.trim();
    final OtpConfig config = _configKey.currentState?.config ?? _config;
    return issuer != widget.pending.issuer.trim() ||
        accountName != widget.pending.accountName.trim() ||
        config != widget.pending.config;
  }

  Future<void> _cancel() async {
    if (_saving) {
      return;
    }
    if (_hasUnsavedChanges) {
      final AppLocalizations l10n = AppLocalizations.of(context);
      final bool? discard = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            title: Text(l10n.addPreviewDiscardTitle),
            content: Text(l10n.addPreviewDiscardBody),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.actionKeepEditing),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.actionDiscard),
              ),
            ],
          );
        },
      );
      if (discard != true || !mounted) {
        return;
      }
    }
    final navigator = Navigator.of(context);
    await _cubit?.discard();
    if (!mounted) {
      return;
    }
    _allowPop = true;
    navigator.pop();
  }

  int get _secondsRemaining => _sample.secondsRemainingFor(
    period: _config.period,
    t0Seconds: _config.t0Seconds,
  );

  double get _remainingFraction => _sample.remainingFractionFor(
    period: _config.period,
    t0Seconds: _config.t0Seconds,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = AppColors.of(context);

    return PopScope<void>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        unawaited(_cancel());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.addPreviewTitle),
          leading: IconButton(
            key: const Key('add-preview-cancel'),
            tooltip: l10n.actionClose,
            onPressed: _saving ? null : () => unawaited(_cancel()),
            icon: const Icon(Icons.close_rounded),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: <Widget>[
              _IdentityCard(
                issuer: _editing
                    ? _issuerController.text
                    : widget.pending.issuer,
                accountName: _editing
                    ? _accountController.text
                    : widget.pending.accountName,
                config: _config,
              ),
              const SizedBox(height: 16),
              _LiveCodeCard(
                code: _code,
                unavailable: _codeUnavailable,
                errorText: _codeErrorText,
                secondsRemaining: _secondsRemaining,
                remainingFraction: _remainingFraction,
                ringColor: _secondsRemaining <= 5
                    ? colors.warning
                    : colors.ringProgress,
                trackColor: colors.ringTrack,
              ),
              if (_editing) ...<Widget>[
                const SizedBox(height: 16),
                Text(
                  l10n.addPreviewEdit,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('add-preview-issuer-field'),
                  controller: _issuerController,
                  enabled: !_saving,
                  onChanged: (_) => setState(() {}),
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: l10n.labelIssuer,
                    hintText: l10n.addIssuerHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('add-preview-account-field'),
                  controller: _accountController,
                  enabled: !_saving,
                  onChanged: (_) => setState(() {}),
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: l10n.labelAccountName,
                    hintText: l10n.addAccountHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                OtpConfigEditor(
                  key: _configKey,
                  initial: _config,
                  enabled: !_saving,
                  onChanged: _handleConfigChanged,
                ),
              ],
              if (_labelError != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _labelError!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              if (_duplicate) ...<Widget>[
                const SizedBox(height: 12),
                _ProblemCard(
                  title: l10n.addDuplicateTitle,
                  body: l10n.addDuplicateBody,
                ),
              ],
              if (_saveError != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _saveError!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                OutlinedButton.icon(
                  key: const Key('add-preview-edit-button'),
                  onPressed: _saving ? null : _toggleEditing,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: Icon(
                    _editing ? Icons.check_rounded : Icons.edit_outlined,
                  ),
                  label: Text(
                    _editing ? l10n.addPreviewDoneEditing : l10n.addPreviewEdit,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  key: const Key('add-save-button'),
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: _saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.addSaveAccount),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    required this.issuer,
    required this.accountName,
    required this.config,
  });

  final String issuer;
  final String accountName;
  final OtpConfig config;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final bool hasIssuer = issuer.trim().isNotEmpty;
    final String title = hasIssuer ? issuer : accountName;
    final String? subtitle = hasIssuer ? accountName : null;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (subtitle != null && subtitle.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (config.algorithm != OtpAlgorithm.sha1)
                  _ConfigPill(text: config.algorithm.otpauthName),
                if (config.digits != OtpConfig.defaultDigits)
                  _ConfigPill(text: '${l10n.labelDigits}: ${config.digits}'),
                if (config.period != OtpConfig.defaultPeriod)
                  _ConfigPill(text: '${l10n.labelPeriod}: ${config.period}s'),
                if (config.t0Seconds != OtpConfig.defaultT0Seconds)
                  _ConfigPill(
                    text:
                        '${l10n.labelT0}: '
                        '${formatT0(config.t0Seconds, l10n.localeName)}',
                  ),
                if (config.algorithm == OtpAlgorithm.sha1 &&
                    config.digits == OtpConfig.defaultDigits &&
                    config.period == OtpConfig.defaultPeriod &&
                    config.t0Seconds == OtpConfig.defaultT0Seconds)
                  _ConfigPill(text: l10n.addPreviewDefaultConfig),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfigPill extends StatelessWidget {
  const _ConfigPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: theme.textTheme.labelMedium),
    );
  }
}

class _LiveCodeCard extends StatelessWidget {
  const _LiveCodeCard({
    required this.code,
    required this.unavailable,
    required this.errorText,
    required this.secondsRemaining,
    required this.remainingFraction,
    required this.ringColor,
    required this.trackColor,
  });

  final String? code;
  final bool unavailable;
  final String? errorText;
  final int secondsRemaining;
  final double remainingFraction;
  final Color ringColor;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final String? message =
        errorText ?? (unavailable ? l10n.addPreviewUnavailable : null);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: <Widget>[
            Text(
              l10n.addPreviewCode,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            if (code != null) ...<Widget>[
              OtpCodeText(
                code: code!,
                textAlign: TextAlign.center,
                style: AppTheme.codeStyle(context)
                    .copyWith(fontSize: 30, letterSpacing: 3),
              ),
              const SizedBox(height: 16),
              CountdownRing(
                fraction: remainingFraction,
                seconds: secondsRemaining,
                color: ringColor,
                trackColor: trackColor,
                semanticsLabel: l10n.labelSeconds(secondsRemaining),
              ),
            ] else if (message != null)
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProblemCard extends StatelessWidget {
  const _ProblemCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              body,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
