import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';

import '../app_scope.dart';
import '../home/accounts_cubit.dart';
import 'widgets/backup_layout.dart';

/// Creates the encrypted backup bytes for [password].
typedef CreateBackupCallback = Future<List<int>> Function({
  required String password,
});

/// Asks the platform to persist [bytes]; returns `false` when cancelled.
typedef SaveBackupCallback = Future<bool> Function({
  required String fileName,
  required List<int> bytes,
});

/// Hands [bytes] to the platform share sheet.
typedef ShareBackupCallback = Future<void> Function({
  required String fileName,
  required List<int> bytes,
});

const String _backupMimeType = 'application/octet-stream';

/// File name format: `tessera-backup-YYYYMMDD-HHmm.tessera`.
String backupFileNameFor(DateTime instant) {
  String two(int value) => value.toString().padLeft(2, '0');
  return 'tessera-backup-'
      '${instant.year.toString().padLeft(4, '0')}'
      '${two(instant.month)}${two(instant.day)}-'
      '${two(instant.hour)}${two(instant.minute)}.tessera';
}

Future<bool> _saveBackupWithFilePicker({
  required String fileName,
  required List<int> bytes,
}) async {
  final Uri? destination = await FilePicker.saveFile(
    fileName: fileName,
    bytes: Uint8List.fromList(bytes),
    mimeType: _backupMimeType,
  );
  return destination != null;
}

Future<void> _shareBackupWithPlatform({
  required String fileName,
  required List<int> bytes,
}) async {
  final Directory directory = await getTemporaryDirectory();
  final File file = File('${directory.path}/$fileName');
  try {
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path, mimeType: _backupMimeType)],
        fileNameOverrides: <String>[fileName],
        subject: fileName,
      ),
    );
  } finally {
    await _deleteQuietly(file);
  }
}

Future<void> _deleteQuietly(File file) async {
  try {
    await file.delete();
  } catch (_) {
    // Best effort: the cache directory may already have removed the file.
    return;
  }
}

/// Password-protected backup creation screen.
///
/// The password only ever lives in transient text controllers. The encrypted
/// bytes stay in memory until the user explicitly saves or shares them, and
/// the Argon2id/AES-GCM work is performed by the data layer in an isolate.
class BackupScreen extends StatefulWidget {
  const BackupScreen({
    super.key,
    this.createBackup,
    this.saveFile,
    this.shareFile,
    this.clock,
  });

  /// Overrides the real encryption boundary (used by widget tests).
  final CreateBackupCallback? createBackup;

  /// Overrides the platform save dialog (used by widget tests).
  final SaveBackupCallback? saveFile;

  /// Overrides the platform share sheet (used by widget tests).
  final ShareBackupCallback? shareFile;

  /// Supplies the export timestamp, which drives the suggested file name.
  final DateTime Function()? clock;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _creating = false;
  bool _busy = false;
  bool _saved = false;
  List<int>? _backupBytes;
  String? _fileName;
  DateTime? _createdAt;
  String? _error;

  @override
  void dispose() {
    _passwordController.clear();
    _confirmController.clear();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  DateTime _now() => (widget.clock ?? DateTime.now)();

  Future<List<int>> _createBytes(String password) {
    final CreateBackupCallback? override = widget.createBackup;
    if (override != null) {
      return override(password: password);
    }
    final dependencies = AppScope.of(context).dependencies;
    return dependencies.createBackup.call(
      password: password,
      appVersion: dependencies.appVersion,
    );
  }

  Future<void> _create() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (!context.read<AccountsCubit>().state.hasAccounts) {
      setState(() => _error = l10n.backupNoAccounts);
      return;
    }
    // Read the password only for the duration of this call; it is never placed
    // in Cubit state, logged, or copied to the clipboard.
    final String password = _passwordController.text;
    setState(() => _creating = true);
    try {
      final List<int> bytes = await _createBytes(password);
      if (!mounted) {
        return;
      }
      _passwordController.clear();
      _confirmController.clear();
      final DateTime createdAt = _now();
      setState(() {
        _creating = false;
        _backupBytes = bytes;
        _createdAt = createdAt;
        _fileName = backupFileNameFor(createdAt);
        _saved = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _creating = false;
        _error = l10n.backupFailed;
      });
    }
  }

  Future<void> _save() async {
    final List<int>? bytes = _backupBytes;
    final String? fileName = _fileName;
    if (bytes == null || fileName == null || _busy) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final SaveBackupCallback save =
        widget.saveFile ?? _saveBackupWithFilePicker;
    setState(() => _busy = true);
    try {
      final bool saved = await save(fileName: fileName, bytes: bytes);
      if (!mounted) {
        return;
      }
      if (saved) {
        setState(() => _saved = true);
      }
      _showSnack(messenger, saved ? l10n.backupSaved : l10n.backupCancelled);
    } catch (_) {
      if (!mounted) {
        return;
      }
      _showSnack(messenger, l10n.backupFailed);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _share() async {
    final List<int>? bytes = _backupBytes;
    final String? fileName = _fileName;
    if (bytes == null || fileName == null || _busy) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final ShareBackupCallback share =
        widget.shareFile ?? _shareBackupWithPlatform;
    setState(() => _busy = true);
    try {
      await share(fileName: fileName, bytes: bytes);
    } catch (_) {
      if (mounted) {
        _showSnack(messenger, l10n.backupShareFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _changePassword() {
    setState(() {
      _backupBytes = null;
      _fileName = null;
      _createdAt = null;
      _saved = false;
      _error = null;
    });
  }

  void _showSnack(ScaffoldMessengerState messenger, String message) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String? _validatePassword(String? value) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String password = value ?? '';
    if (password.isEmpty) {
      return l10n.requiredField;
    }
    if (password.runes.length < 8) {
      return l10n.passwordMinLength;
    }
    return null;
  }

  String? _validateConfirmation(String? value) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if ((value ?? '') != _passwordController.text) {
      return l10n.passwordMismatch;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool ready = _backupBytes != null;
    final int step = ready ? (_saved ? 2 : 1) : 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.backupTitle, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(
        child: BackupPage(
          children: <Widget>[
            BackupStepper(
              labels: <String>[
                l10n.backupStepPassword,
                l10n.backupStepReady,
                l10n.backupStepSave,
              ],
              currentStep: step,
            ),
            BackupNotice(message: l10n.backupIntro),
            if (ready)
              _ReadyCard(
                fileName: _fileName,
                byteCount: _backupBytes!.length,
                createdAt: _createdAt,
                busy: _busy,
                onSave: _save,
                onShare: _share,
                onChangePassword: _busy ? null : _changePassword,
              )
            else
              _PasswordForm(
                formKey: _formKey,
                passwordController: _passwordController,
                confirmController: _confirmController,
                creating: _creating,
                validatePassword: _validatePassword,
                validateConfirmation: _validateConfirmation,
                onCreate: _create,
              ),
            if (_error != null) BackupErrorText(message: _error!),
            BackupNotice(
              message: l10n.backupSecurityNote,
              icon: Icons.lock_outline,
              emphasized: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _PasswordForm extends StatefulWidget {
  const _PasswordForm({
    required this.formKey,
    required this.passwordController,
    required this.confirmController,
    required this.creating,
    required this.validatePassword,
    required this.validateConfirmation,
    required this.onCreate,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController passwordController;
  final TextEditingController confirmController;
  final bool creating;
  final String? Function(String?) validatePassword;
  final String? Function(String?) validateConfirmation;
  final VoidCallback onCreate;

  @override
  State<_PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<_PasswordForm> {
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return BackupSection(
      title: l10n.backupTitle,
      icon: Icons.enhanced_encryption_outlined,
      child: Form(
        key: widget.formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextFormField(
              key: const ValueKey<String>('backupPasswordField'),
              controller: widget.passwordController,
              enabled: !widget.creating,
              obscureText: _obscurePassword,
              autocorrect: false,
              enableSuggestions: false,
              maxLength: 128,
              textInputAction: TextInputAction.next,
              autofillHints: const <String>[],
              decoration: InputDecoration(
                labelText: l10n.backupPassword,
                helperText: l10n.backupPasswordHelper,
                helperMaxLines: 3,
                suffixIcon: IconButton(
                  key: const ValueKey<String>('backup-password-visibility'),
                  tooltip: _obscurePassword
                      ? l10n.actionShowPassword
                      : l10n.actionHidePassword,
                  onPressed: widget.creating
                      ? null
                      : () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: widget.validatePassword,
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: widget.passwordController,
              builder: (BuildContext context, TextEditingValue value, _) {
                final int strength = _passwordStrength(value.text);
                if (strength == 0) {
                  return const SizedBox.shrink();
                }
                final (String label, Color color) = switch (strength) {
                  1 => (l10n.backupStrengthWeak, scheme.error),
                  2 => (l10n.backupStrengthGood, scheme.tertiary),
                  _ => (l10n.backupStrengthStrong, scheme.primary),
                };
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 2),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.shield_outlined, size: 16, color: color),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const ValueKey<String>('backupConfirmField'),
              controller: widget.confirmController,
              enabled: !widget.creating,
              obscureText: _obscureConfirmation,
              autocorrect: false,
              enableSuggestions: false,
              maxLength: 128,
              textInputAction: TextInputAction.done,
              autofillHints: const <String>[],
              decoration: InputDecoration(
                labelText: l10n.backupPasswordConfirm,
                suffixIcon: IconButton(
                  key: const ValueKey<String>('backup-confirm-visibility'),
                  tooltip: _obscureConfirmation
                      ? l10n.actionShowPassword
                      : l10n.actionHidePassword,
                  onPressed: widget.creating
                      ? null
                      : () {
                          setState(
                            () => _obscureConfirmation = !_obscureConfirmation,
                          );
                        },
                  icon: Icon(
                    _obscureConfirmation
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: widget.validateConfirmation,
              onFieldSubmitted: (_) => widget.onCreate(),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const ValueKey<String>('backupCreateButton'),
              onPressed: widget.creating ? null : widget.onCreate,
              child: widget.creating
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 12),
                        Flexible(child: Text(l10n.backupProgress)),
                      ],
                    )
                  : Text(l10n.backupCreate),
            ),
          ],
        ),
      ),
    );
  }
}

/// Scores a password for the strength hint only; it never gates creation.
int _passwordStrength(String password) {
  if (password.isEmpty) {
    return 0;
  }
  final bool longEnough = password.length >= 12;
  final bool mixed =
      RegExp('[a-zA-Z]').hasMatch(password) &&
      RegExp(r'[0-9]|[^a-zA-Z0-9]').hasMatch(password);
  if (longEnough && mixed) {
    return 3;
  }
  if (longEnough || (password.length >= 8 && mixed)) {
    return 2;
  }
  return 1;
}

class _ReadyCard extends StatelessWidget {
  const _ReadyCard({
    required this.fileName,
    required this.byteCount,
    required this.createdAt,
    required this.busy,
    required this.onSave,
    required this.onShare,
    required this.onChangePassword,
  });

  final String? fileName;
  final int byteCount;
  final DateTime? createdAt;
  final bool busy;
  final VoidCallback onSave;
  final VoidCallback onShare;
  final VoidCallback? onChangePassword;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String? fileName = this.fileName;
    final DateTime? createdAt = this.createdAt;
    final String details = <String>[
      '${(byteCount / 1024).toStringAsFixed(1)} KB',
      if (createdAt != null)
        DateFormat.yMMMd(l10n.localeName).add_Hm().format(createdAt.toLocal()),
    ].join(' · ');
    return BackupSection(
      icon: Icons.check_circle_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l10n.backupReady,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (fileName != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.description_outlined, color: scheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          fileName,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          details,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const ValueKey<String>('backupSaveButton'),
            onPressed: busy ? null : onSave,
            icon: const Icon(Icons.save_alt, size: 20),
            label: Text(l10n.backupSave),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey<String>('backupShareButton'),
            onPressed: busy ? null : onShare,
            icon: const Icon(Icons.share_outlined, size: 20),
            label: Text(l10n.actionShare),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const ValueKey<String>('backupChangePassword'),
              onPressed: onChangePassword,
              icon: const Icon(Icons.key_outlined, size: 18),
              label: Text(l10n.backupChangePassword),
            ),
          ),
        ],
      ),
    );
  }
}
