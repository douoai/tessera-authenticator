import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tessera_authenticator/app_dependencies.dart';
import 'package:tessera_authenticator/domain/entities/account_summary.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/entities/pending_account.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/app_scope.dart';
import 'package:tessera_authenticator/presentation/home/accounts_cubit.dart';
import 'package:tessera_authenticator/presentation/shared/error_text.dart';
import 'package:tessera_authenticator/presentation/shared/otp_code_format.dart';
import 'package:tessera_authenticator/presentation/theme/app_colors.dart';

/// Edits an account's secret-free metadata and, optionally, replaces its
/// secret.
///
/// The typed secret only ever lives in the text controller and in one local
/// variable while it is handed to the data layer; it is cleared as soon as the
/// replacement draft exists and is never written to BLoC state.
class EditAccountScreen extends StatefulWidget {
  /// Creates the edit screen for [accountId].
  const EditAccountScreen({required this.accountId, super.key});

  /// Id of the account being edited.
  final String accountId;

  @override
  State<EditAccountScreen> createState() => _EditAccountScreenState();
}

class _EditAccountScreenState extends State<EditAccountScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _issuerController = TextEditingController();
  final TextEditingController _accountNameController = TextEditingController();
  final TextEditingController _periodController = TextEditingController();
  final TextEditingController _t0Controller = TextEditingController();
  final TextEditingController _secretController = TextEditingController();

  OtpAlgorithm _algorithm = OtpAlgorithm.sha1;
  int _digits = OtpConfig.defaultDigits;
  bool _obscureSecret = true;
  bool _showReplaceWarning = false;
  bool _saving = false;
  bool _initialized = false;
  bool _missingHandled = false;
  AccountSummary? _account;

  @override
  void initState() {
    super.initState();
    final AccountSummary? account = _findAccount(
      context.read<AccountsCubit>().state.accounts,
      widget.accountId,
    );
    if (account != null) {
      _populate(account);
    }
  }

  @override
  void dispose() {
    _issuerController.dispose();
    _accountNameController.dispose();
    _periodController.dispose();
    _t0Controller.dispose();
    _secretController.clear();
    _secretController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AccountsState state = context.watch<AccountsCubit>().state;
    final AccountSummary? account = _findAccount(
      state.accounts,
      widget.accountId,
    );

    if (account == null) {
      if (state.loading) {
        return Scaffold(
          appBar: AppBar(title: Text(l10n.editTitle)),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      _scheduleMissing(l10n);
      return Scaffold(
        appBar: AppBar(title: Text(l10n.editTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.errAccountMissing,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ),
      );
    }

    if (!_initialized) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        setState(() {
          _populate(account);
        });
      });
      return Scaffold(
        appBar: AppBar(title: Text(l10n.editTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppColors colors = AppColors.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.editTitle),
        actions: <Widget>[
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(l10n.actionSave),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: <Widget>[
              TextFormField(
                key: const Key('edit-issuer'),
                controller: _issuerController,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: l10n.labelIssuer,
                  hintText: l10n.addIssuerHint,
                  errorMaxLines: 3,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('edit-account-name'),
                controller: _accountNameController,
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: l10n.labelAccountName,
                  hintText: l10n.addAccountHint,
                  errorMaxLines: 3,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<OtpAlgorithm>(
                key: const Key('edit-algorithm'),
                initialValue: _algorithm,
                decoration: InputDecoration(
                  labelText: l10n.labelAlgorithm,
                  errorMaxLines: 3,
                ),
                items: <DropdownMenuItem<OtpAlgorithm>>[
                  for (final OtpAlgorithm algorithm in OtpAlgorithm.values)
                    DropdownMenuItem<OtpAlgorithm>(
                      value: algorithm,
                      child: Text(algorithm.otpauthName),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (OtpAlgorithm? value) {
                        if (value != null) {
                          setState(() {
                            _algorithm = value;
                          });
                        }
                      },
              ),
              const SizedBox(height: 18),
              Text(
                l10n.labelDigits,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                key: const Key('edit-digits'),
                segments: const <ButtonSegment<int>>[
                  ButtonSegment<int>(value: 6, label: Text('6')),
                  ButtonSegment<int>(value: 7, label: Text('7')),
                  ButtonSegment<int>(value: 8, label: Text('8')),
                ],
                selected: <int>{_digits},
                showSelectedIcon: false,
                onSelectionChanged: _saving
                    ? null
                    : (Set<int> selection) {
                        setState(() {
                          _digits = selection.first;
                        });
                      },
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('edit-period'),
                controller: _periodController,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: InputDecoration(
                  labelText: l10n.labelPeriod,
                  errorMaxLines: 3,
                ),
                validator: (String? value) {
                  final int? period = int.tryParse((value ?? '').trim());
                  if (period == null ||
                      period < OtpConfig.minPeriod ||
                      period > OtpConfig.maxPeriod) {
                    return l10n.errInvalidPeriod;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('edit-t0'),
                controller: _t0Controller,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: InputDecoration(
                  labelText: l10n.labelT0,
                  helperText: l10n.addT0Helper,
                  helperMaxLines: 2,
                  errorMaxLines: 3,
                ),
                validator: (String? value) {
                  final int? t0 = int.tryParse((value ?? '').trim());
                  if (t0 == null || t0 < 0 || t0 > OtpConfig.maxT0Seconds) {
                    return l10n.errInvalidT0;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('edit-secret'),
                controller: _secretController,
                obscureText: _obscureSecret,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                textInputAction: TextInputAction.done,
                onChanged: (String value) {
                  final bool showWarning = value.trim().isNotEmpty;
                  if (showWarning != _showReplaceWarning) {
                    setState(() {
                      _showReplaceWarning = showWarning;
                    });
                  }
                },
                decoration: InputDecoration(
                  labelText: l10n.editSecretOptional,
                  hintText: l10n.addSecretHint,
                  helperText: l10n.editSecretHelper,
                  helperMaxLines: 3,
                  errorMaxLines: 3,
                  suffixIcon: IconButton(
                    tooltip: _obscureSecret
                        ? l10n.editShowSecret
                        : l10n.editHideSecret,
                    onPressed: () {
                      setState(() {
                        _obscureSecret = !_obscureSecret;
                      });
                    },
                    icon: Icon(
                      _obscureSecret
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              if (_showReplaceWarning) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.warning.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.warning_amber_rounded,
                        color: colors.warning,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.editReplaceWarning,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static AccountSummary? _findAccount(
    List<AccountSummary> accounts,
    String id,
  ) {
    for (final AccountSummary account in accounts) {
      if (account.id == id) {
        return account;
      }
    }
    return null;
  }

  void _populate(AccountSummary account) {
    _account = account;
    _issuerController.text = account.issuer;
    _accountNameController.text = account.accountName;
    _periodController.text = '${account.config.period}';
    _t0Controller.text = '${account.config.t0Seconds}';
    _algorithm = account.config.algorithm;
    _digits = account.config.digits;
    _initialized = true;
  }

  /// Leaves the screen once with an error when the account disappeared.
  void _scheduleMissing(AppLocalizations l10n) {
    if (_missingHandled) {
      return;
    }
    _missingHandled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.errAccountMissing)));
      Navigator.of(context).maybePop();
    });
  }

  /// Validates the form and persists the edit.
  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }
    final AccountSummary? account = _account;
    if (account == null) {
      return;
    }
    final int? period = int.tryParse(_periodController.text.trim());
    if (period == null) {
      _showError(l10n.errInvalidPeriod);
      return;
    }
    final int? t0Seconds = int.tryParse(_t0Controller.text.trim());
    if (t0Seconds == null) {
      _showError(l10n.errInvalidT0);
      return;
    }

    final String issuer = _issuerController.text.trim();
    final String accountName = _accountNameController.text.trim();
    final OtpConfig config = OtpConfig(
      algorithm: _algorithm,
      digits: _digits,
      period: period,
      t0Seconds: t0Seconds,
    );
    final AppDependencies deps = AppScope.of(context).dependencies;
    final AccountsCubit cubit = context.read<AccountsCubit>();
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final NavigatorState navigator = Navigator.of(context);
    setState(() {
      _saving = true;
    });

    String? replacementDraftId;
    var secret = _secretController.text.trim();
    try {
      if (secret.isNotEmpty) {
        final PendingAccount pending = await deps.prepareAccount.fromManual(
          issuer: issuer,
          accountName: accountName,
          secret: secret,
          config: config,
        );
        replacementDraftId = pending.draftId;
        secret = '';
        // Prove the new key works before anything is replaced: the user sees
        // the code it produces and must confirm by name.
        final String previewCode = await deps.previewDraftCode(
          draftId: pending.draftId,
          config: config,
          sample: deps.timeSource.current,
        );
        if (!mounted) {
          await _discardDraft(deps, pending.draftId);
          return;
        }
        final bool replace = await _confirmReplacement(
          l10n: l10n,
          accountLabel: _displayLabel(issuer, accountName),
          previewCode: previewCode,
        );
        if (!replace) {
          // Cancelled: drop the draft, keep the typed key for editing, and
          // leave the account's current secret completely untouched.
          await _discardDraft(deps, pending.draftId);
          replacementDraftId = null;
          if (mounted) {
            setState(() {
              _saving = false;
            });
          }
          return;
        }
        if (!mounted) {
          await _discardDraft(deps, pending.draftId);
          return;
        }
        _secretController.clear();
        _showReplaceWarning = false;
      }
      secret = '';
      if (!mounted) {
        final String? orphan = replacementDraftId;
        if (orphan != null) {
          await _discardDraft(deps, orphan);
        }
        return;
      }
      await cubit.updateAccount(
        id: account.id,
        edit: AccountEdit(
          issuer: issuer,
          accountName: accountName,
          config: config,
          replacementDraftId: replacementDraftId,
        ),
      );
      if (!mounted) {
        return;
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.accountUpdated)));
      await navigator.maybePop();
    } catch (error) {
      final String? failedDraftId = replacementDraftId;
      if (failedDraftId != null) {
        await _discardDraft(deps, failedDraftId);
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
      });
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
    } finally {
      secret = '';
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Joins the editable issuer and account name for a human-readable prompt.
  String _displayLabel(String issuer, String accountName) {
    if (issuer.isEmpty) {
      return accountName;
    }
    if (accountName.isEmpty) {
      return issuer;
    }
    return '$issuer · $accountName';
  }

  /// Shows the code the replacement key produces and asks for confirmation.
  ///
  /// Returns `true` only for the explicit destructive action; dismissing the
  /// dialog is a cancellation and leaves the stored secret untouched.
  Future<bool> _confirmReplacement({
    required AppLocalizations l10n,
    required String accountLabel,
    required String previewCode,
  }) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        final ThemeData theme = Theme.of(dialogContext);
        final ColorScheme scheme = theme.colorScheme;
        return AlertDialog(
          key: const Key('edit-replace-dialog'),
          title: Text(l10n.editReplaceConfirmTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.editReplaceConfirmBody(accountLabel)),
              const SizedBox(height: 16),
              Text(
                l10n.editReplaceConfirmCodeLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              SelectableText(
                formatOtpCode(previewCode),
                key: const Key('edit-replace-preview-code'),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFamily: 'monospace',
                  letterSpacing: 2,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.editReplaceConfirmWarning,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('edit-replace-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              key: const Key('edit-replace-confirm'),
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.editReplaceConfirmAction),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

  /// Discards an unused replacement draft; drafts also expire on their own.
  Future<void> _discardDraft(AppDependencies deps, String draftId) async {
    try {
      await deps.accounts.discardSecretDraft(draftId);
    } on Exception {
      // Best effort: the draft store expires unused entries.
    }
  }
}
