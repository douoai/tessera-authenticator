import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/crypto/base32.dart';
import '../../domain/entities/otp_config.dart';
import '../../domain/usecases/prepare_account_use_case.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_scope.dart';
import '../shared/error_text.dart';
import 'account_preview_screen.dart';
import 'add_account_cubit.dart';
import 'widgets/otp_config_editor.dart';

/// Manual setup-key entry for the add-account flow.
///
/// The setup key lives only in the secret text controller for the duration of
/// the form and is cleared immediately after the use case hands it to the data
/// layer. Nothing secret is ever stored in the cubit.
class ManualEntryScreen extends StatefulWidget {
  const ManualEntryScreen({super.key});

  @override
  State<ManualEntryScreen> createState() => _ManualEntryScreenState();
}

class _ManualEntryScreenState extends State<ManualEntryScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _issuerController = TextEditingController();
  final TextEditingController _accountController = TextEditingController();
  final TextEditingController _secretController = TextEditingController();
  final GlobalKey<OtpConfigEditorState> _configKey =
      GlobalKey<OtpConfigEditorState>();
  final ExpansibleController _advancedController = ExpansibleController();

  AddAccountCubit? _cubit;
  bool _secretVisible = false;
  bool _submitting = false;
  bool _advancedExpanded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cubit != null) {
      return;
    }
    final deps = AppScope.of(context).dependencies;
    _cubit = AddAccountCubit(
      prepareAccount: deps.prepareAccount,
      accounts: deps.accounts,
    );
  }

  @override
  void dispose() {
    _secretController.clear();
    _issuerController.dispose();
    _accountController.dispose();
    _secretController.dispose();
    final cubit = _cubit;
    if (cubit != null) {
      unawaited(cubit.disposeFlow());
    }
    super.dispose();
  }

  String? _labelError(String value, AppLocalizations l10n) {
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

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    FocusScope.of(context).unfocus();
    final l10n = AppLocalizations.of(context);
    final bool fieldsValid = _formKey.currentState?.validate() ?? false;
    final OtpConfigEditorState? configState = _configKey.currentState;
    final bool configValid = configState?.isValid ?? true;
    if (!fieldsValid || !configValid) {
      if (!configValid && !_advancedExpanded) {
        setState(() => _advancedExpanded = true);
        _advancedController.expand();
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.errInvalidPeriod)));
      }
      return;
    }

    final cubit = _cubit;
    if (cubit == null) {
      return;
    }
    final config = configState?.config ?? const OtpConfig();
    setState(() => _submitting = true);
    Object? error;
    try {
      error = await cubit.prepareManual(
        issuer: _issuerController.text,
        accountName: _accountController.text,
        secret: _secretController.text,
        config: config,
      );
    } catch (caught) {
      error = caught;
    }
    if (!mounted) {
      return;
    }
    setState(() => _submitting = false);
    if (error != null) {
      // Keep the typed key so a single typo can be corrected in place; the
      // secret is only cleared once the data layer owns a draft.
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      return;
    }
    final pending = cubit.state.pending;
    if (pending == null) {
      return;
    }
    // The secret now lives only in the draft store, not in this controller.
    _secretController.clear();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider<AddAccountCubit>.value(
          value: cubit,
          child: AccountPreviewScreen(pending: pending),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cubit = _cubit;
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    return BlocProvider<AddAccountCubit>.value(
      value: cubit,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.addManualTitle)),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              children: <Widget>[
                TextFormField(
                  key: const Key('add-issuer-field'),
                  controller: _issuerController,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: l10n.labelIssuer,
                    hintText: l10n.addIssuerHint,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final issuer = value ?? '';
                    if (issuer.trim().isEmpty &&
                        _accountController.text.trim().isEmpty) {
                      return l10n.requiredField;
                    }
                    return _labelError(issuer, l10n);
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('add-account-field'),
                  controller: _accountController,
                  textInputAction: TextInputAction.next,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: l10n.labelAccountName,
                    hintText: l10n.addAccountHint,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) => _labelError(value ?? '', l10n),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('add-secret-field'),
                  controller: _secretController,
                  obscureText: !_secretVisible,
                  autocorrect: false,
                  enableSuggestions: false,
                  smartDashesType: SmartDashesType.disabled,
                  smartQuotesType: SmartQuotesType.disabled,
                  autofillHints: const <String>[],
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: l10n.addSecretHint,
                    helperText: l10n.addSecretHelper,
                    helperMaxLines: 3,
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      key: const Key('add-secret-toggle'),
                      tooltip: _secretVisible
                          ? l10n.editHideSecret
                          : l10n.editShowSecret,
                      onPressed: () {
                        setState(() => _secretVisible = !_secretVisible);
                      },
                      icon: Icon(
                        _secretVisible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                  validator: (value) {
                    final String trimmed = (value ?? '').trim();
                    if (trimmed.isEmpty) {
                      return l10n.requiredField;
                    }
                    // Decode without keeping the result: this is a syntax check
                    // only, and the bytes are dropped immediately after.
                    try {
                      Base32.decode(trimmed);
                    } on FormatException {
                      return l10n.errInvalidSecret;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                ExpansionTile(
                  key: const Key('add-advanced-tile'),
                  controller: _advancedController,
                  maintainState: true,
                  leading: const Icon(Icons.tune_rounded),
                  title: Text(l10n.addAdvanced),
                  initiallyExpanded: _advancedExpanded,
                  onExpansionChanged: (expanded) {
                    setState(() => _advancedExpanded = expanded);
                  },
                  childrenPadding: const EdgeInsets.only(top: 8, bottom: 8),
                  children: <Widget>[
                    OtpConfigEditor(
                      key: _configKey,
                      initial: const OtpConfig(),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton(
                  key: const Key('add-continue-button'),
                  onPressed: _submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: _submitting
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.actionContinue),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
