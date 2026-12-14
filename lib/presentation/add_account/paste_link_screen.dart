import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_scope.dart';
import '../shared/error_text.dart';
import 'account_preview_screen.dart';
import 'add_account_cubit.dart';

/// Imports an `otpauth://` link pasted by the user.
///
/// The link contains the secret, so it lives only in this controller and is
/// cleared as soon as the data layer owns a draft (or when the screen closes).
class PasteLinkScreen extends StatefulWidget {
  const PasteLinkScreen({super.key});

  @override
  State<PasteLinkScreen> createState() => _PasteLinkScreenState();
}

class _PasteLinkScreenState extends State<PasteLinkScreen> {
  final TextEditingController _linkController = TextEditingController();

  AddAccountCubit? _cubit;
  bool _submitting = false;
  String? _error;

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
    _linkController.clear();
    _linkController.dispose();
    final cubit = _cubit;
    if (cubit != null) {
      unawaited(cubit.disposeFlow());
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    FocusScope.of(context).unfocus();
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String raw = _linkController.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = l10n.addPasteLinkEmpty);
      return;
    }
    final cubit = _cubit;
    if (cubit == null) {
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final Object? error = await cubit.prepareFromUri(raw);
    if (!mounted) {
      return;
    }
    setState(() => _submitting = false);
    if (error != null) {
      // Keep the pasted link so a typo can be corrected without repasting.
      setState(() => _error = errorText(l10n, error));
      return;
    }
    final pending = cubit.state.pending;
    if (pending == null) {
      return;
    }
    // The draft store owns the secret now; the controller must not.
    _linkController.clear();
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
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String? error = _error;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.addPasteLinkTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          children: <Widget>[
            Text(
              l10n.addPasteLinkSubtitle,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('add-paste-link-field'),
              controller: _linkController,
              minLines: 2,
              maxLines: 4,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => unawaited(_submit()),
              decoration: InputDecoration(
                labelText: l10n.addPasteLinkHint,
                helperText: l10n.addPasteLinkHelper,
                helperMaxLines: 3,
                errorText: error,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('add-paste-link-continue'),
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
    );
  }
}
