import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/repositories/backup_service.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';

import '../app_scope.dart';
import '../home/accounts_cubit.dart';
import '../shared/error_text.dart';
import 'widgets/backup_layout.dart';

/// Largest accepted backup file (16 MiB).
const int maxBackupFileBytes = 16 * 1024 * 1024;

/// A picked backup file; bytes are read separately through dart:io.
final class BackupFileChoice {
  const BackupFileChoice({required this.name, required this.path, this.size});

  final String name;
  final String path;

  /// Size reported by the picker, when known. Used to reject an oversized file
  /// before its bytes are read into memory.
  final int? size;
}

/// Opens the platform file picker; `null` means the user cancelled.
typedef BackupFilePickCallback = Future<BackupFileChoice?> Function();

/// Reads the selected file from disk.
typedef BackupFileReadCallback = Future<List<int>> Function(String path);

/// Validates and decrypts a backup without importing it.
typedef InspectBackupCallback = Future<RestorePreview> Function({
  required List<int> bytes,
  required String password,
});

/// Imports a previously inspected backup.
typedef ApplyRestoreCallback = Future<RestoreResult> Function({
  required String token,
  required DuplicateStrategy strategy,
});

/// Drops an inspected-but-not-imported backup.
typedef DiscardRestoreCallback = void Function(String token);

Future<BackupFileChoice?> _pickBackupWithFilePicker() async {
  final List<PlatformFile> files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const <String>['tessera'],
  );
  if (files.isEmpty) {
    return null;
  }
  final PlatformFile file = files.first;
  final String? path = file.path;
  if (path == null) {
    return null;
  }
  // Metadata only; a picker that cannot report it falls back to the on-disk
  // length check in the reader.
  int? size;
  try {
    size = file.lengthSync();
  } on Exception {
    size = null;
  }
  return BackupFileChoice(name: file.name, path: path, size: size);
}

Future<List<int>> _readBackupWithDartIo(String path) async {
  final File file = File(path);
  // Check the on-disk length before allocating room for the whole file.
  if (await file.length() > maxBackupFileBytes) {
    throw const BackupException(BackupError.tooLarge);
  }
  return file.readAsBytes();
}

/// Restore flow: pick, verify, preview, then import transactionally.
///
/// Decrypted material stays inside the backup service. This screen only ever
/// sees secret-free [RestoreAccountPreview] values and an opaque token.
class RestoreScreen extends StatefulWidget {
  const RestoreScreen({
    super.key,
    this.pickFile,
    this.readFile,
    this.inspectBackup,
    this.applyRestore,
    this.discardRestore,
  });

  /// Overrides the platform file picker (used by widget tests).
  final BackupFilePickCallback? pickFile;

  /// Overrides the dart:io read (used by widget tests).
  final BackupFileReadCallback? readFile;

  /// Overrides the decrypt/preview boundary (used by widget tests).
  final InspectBackupCallback? inspectBackup;

  /// Overrides the import boundary (used by widget tests).
  final ApplyRestoreCallback? applyRestore;

  /// Overrides token cleanup (used by widget tests).
  final DiscardRestoreCallback? discardRestore;

  @override
  State<RestoreScreen> createState() => _RestoreScreenState();
}

class _RestoreScreenState extends State<RestoreScreen> {
  final TextEditingController _passwordController = TextEditingController();

  BackupFileChoice? _file;
  List<int>? _fileBytes;
  RestorePreview? _preview;
  String? _token;
  String? _error;
  DuplicateStrategy _strategy = DuplicateStrategy.skip;
  bool _picking = false;
  bool _verifying = false;
  bool _applying = false;

  DiscardRestoreCallback? _discardRestore;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _discardRestore =
        widget.discardRestore ??
        AppScope.of(context).dependencies.backup.discardRestore;
  }

  @override
  void dispose() {
    _discardToken();
    _passwordController.clear();
    _passwordController.dispose();
    super.dispose();
  }

  void _discardToken() {
    final String? token = _token;
    if (token == null) {
      return;
    }
    _token = null;
    _discardRestore?.call(token);
  }

  bool get _busy => _picking || _verifying || _applying;

  Future<void> _pick() async {
    if (_busy) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final BackupFilePickCallback pick =
        widget.pickFile ?? _pickBackupWithFilePicker;
    final BackupFileReadCallback read =
        widget.readFile ?? _readBackupWithDartIo;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final BackupFileChoice? choice = await pick();
      if (!mounted) {
        return;
      }
      if (choice == null) {
        setState(() => _picking = false);
        return;
      }
      final int? reportedSize = choice.size;
      if (reportedSize != null && reportedSize > maxBackupFileBytes) {
        // Reject from picker metadata without reading the file at all.
        _discardToken();
        _passwordController.clear();
        setState(() {
          _picking = false;
          _file = choice;
          _fileBytes = null;
          _preview = null;
          _error = l10n.restoreFileTooLarge;
        });
        return;
      }
      final List<int> bytes = await read(choice.path);
      if (!mounted) {
        return;
      }
      _discardToken();
      _passwordController.clear();
      if (bytes.length > maxBackupFileBytes) {
        setState(() {
          _picking = false;
          _file = choice;
          _fileBytes = null;
          _preview = null;
          _error = l10n.restoreFileTooLarge;
        });
        return;
      }
      setState(() {
        _picking = false;
        _file = choice;
        _fileBytes = bytes;
        _preview = null;
        _error = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _picking = false;
        _fileBytes = null;
        _preview = null;
        _error = error is BackupException
            ? _backupErrorText(l10n, error)
            : l10n.restoreCorrupted;
      });
    }
  }

  Future<RestorePreview> _inspect({
    required List<int> bytes,
    required String password,
  }) {
    final InspectBackupCallback? override = widget.inspectBackup;
    if (override != null) {
      return override(bytes: bytes, password: password);
    }
    return AppScope.of(context).dependencies.inspectBackup
        .call(bytes: bytes, password: password);
  }

  Future<RestoreResult> _applyBytes({
    required String token,
    required DuplicateStrategy strategy,
  }) {
    final ApplyRestoreCallback? override = widget.applyRestore;
    if (override != null) {
      return override(token: token, strategy: strategy);
    }
    return AppScope.of(context).dependencies.restoreBackup
        .call(token: token, strategy: strategy);
  }

  Future<void> _verify() async {
    final List<int>? bytes = _fileBytes;
    if (bytes == null || _busy) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _error = l10n.requiredField);
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      final RestorePreview preview = await _inspect(
        bytes: bytes,
        password: password,
      );
      if (!mounted) {
        return;
      }
      _passwordController.clear();
      setState(() {
        _verifying = false;
        _preview = preview;
        _token = preview.token;
        _error = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      _passwordController.clear();
      setState(() {
        _verifying = false;
        _preview = null;
        _error = _inspectErrorText(l10n, error);
      });
    }
  }

  Future<void> _apply() async {
    final String? token = _token;
    if (token == null || _busy) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final RestorePreview? preview = _preview;
    if (_strategy == DuplicateStrategy.overwrite &&
        (preview?.duplicateCount ?? 0) > 0) {
      final bool confirmed = await _confirmOverwrite(l10n, preview!);
      if (!confirmed || !mounted) {
        return;
      }
    }
    setState(() {
      _applying = true;
      _error = null;
    });
    try {
      final RestoreResult result = await _applyBytes(
        token: token,
        strategy: _strategy,
      );
      if (!mounted) {
        return;
      }
      // The service consumes the token on success; never discard it again.
      _token = null;
      // Keep the screen locked while the result is presented; _showSuccess
      // releases it before leaving so the final pop is not blocked.
      await _showSuccess(result, l10n);
    } catch (error) {
      if (!mounted) {
        return;
      }
      final BackupError? reason = error is BackupException
          ? error.reason
          : null;
      setState(() {
        _applying = false;
        _error = '${l10n.restoreFailed}\n${errorText(l10n, error)}';
        if (reason == BackupError.invalidContent) {
          // The pending token is gone; ask for the password again.
          _token = null;
          _preview = null;
        }
      });
    }
  }

  /// Confirms the destructive overwrite strategy with real counts.
  Future<bool> _confirmOverwrite(
    AppLocalizations l10n,
    RestorePreview preview,
  ) async {
    final int added = preview.totalCount - preview.duplicateCount;
    final int overwritten = preview.duplicateCount;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        final ColorScheme scheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          key: const ValueKey<String>('restoreOverwriteDialog'),
          title: Text(l10n.restoreOverwriteConfirmTitle),
          content: Text(l10n.restoreOverwriteConfirmBody(added, overwritten)),
          actions: <Widget>[
            TextButton(
              key: const ValueKey<String>('restoreOverwriteCancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              key: const ValueKey<String>('restoreOverwriteConfirm'),
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.restoreOverwriteConfirmAction),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

  Future<void> _showSuccess(RestoreResult result, AppLocalizations l10n) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.restoreDone),
          content: Text(
            l10n.restoreSuccess(result.added, result.updated, result.skipped),
          ),
          actions: <Widget>[
            TextButton(
              key: const ValueKey<String>('restoreDoneButton'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.actionDone),
            ),
          ],
        );
      },
    );
    if (!mounted) {
      return;
    }
    // The result has been shown; allow the final pop to proceed.
    setState(() => _applying = false);
    Object? reloadError;
    try {
      await context.read<AccountsCubit>().reload();
    } catch (error) {
      reloadError = error;
    }
    if (!mounted) {
      return;
    }
    if (reloadError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorText(l10n, reloadError))));
    }
    await Navigator.of(context).maybePop();
  }

  Future<void> _close() async {
    _discardToken();
    if (!mounted) {
      return;
    }
    setState(() {
      _preview = null;
      _error = null;
    });
    await Navigator.of(context).maybePop();
  }

  String _backupErrorText(AppLocalizations l10n, BackupException error) {
    return switch (error.reason) {
      BackupError.tooLarge => l10n.restoreFileTooLarge,
      BackupError.corrupted => l10n.restoreCorrupted,
      BackupError.unsupportedVersion => l10n.restoreUnsupported,
      BackupError.wrongPassword => l10n.restoreWrongPassword,
      BackupError.invalidContent => l10n.restoreInvalid,
      BackupError.cancelled ||
      BackupError.writeFailed => errorText(l10n, error),
    };
  }

  String _inspectErrorText(AppLocalizations l10n, Object error) {
    if (error is BackupException) {
      return _backupErrorText(l10n, error);
    }
    if (error is ArgumentError) {
      // The password falls outside the backup password policy.
      return l10n.restoreWrongPassword;
    }
    return errorText(l10n, error);
  }

  String _accountTitle(RestoreAccountPreview account) {
    final String issuer = account.issuer.trim();
    final String name = account.accountName.trim();
    if (issuer.isEmpty) {
      return name;
    }
    if (name.isEmpty) {
      return issuer;
    }
    return '$issuer — $name';
  }

  String _configSummary(AppLocalizations l10n, OtpConfig config) {
    final String digitsLabel = l10n.labelDigits.toLowerCase();
    return '${config.algorithm.otpauthName} · '
        '${config.digits} $digitsLabel · '
        '${l10n.labelSeconds(config.period)}';
  }

  String _createdAtText(AppLocalizations l10n, DateTime createdAt) {
    final DateFormat format = DateFormat.yMMMd(l10n.localeName).add_jm();
    return l10n.restoreCreatedAt(format.format(createdAt.toLocal()));
  }

  Widget _padded(Widget child) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        backupPagePadding,
        12,
        backupPagePadding,
        0,
      ),
      child: backupPageWidth(child),
    );
  }

  Widget _accountTile(RestoreAccountPreview account) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: backupPagePadding,
        vertical: 4,
      ),
      child: backupPageWidth(
        Card(
          child: ListTile(
            leading: Icon(
              account.duplicate
                  ? Icons.content_copy_outlined
                  : Icons.person_outline,
              color: account.duplicate
                  ? scheme.secondary
                  : scheme.onSurfaceVariant,
            ),
            title: Text(
              _accountTitle(account),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              _configSummary(l10n, account.config),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: account.duplicate
                ? Tooltip(
                    message: l10n.restoreDuplicates(1),
                    child: Icon(
                      Icons.info_outline,
                      size: 18,
                      color: scheme.secondary,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Widget _fileSection(AppLocalizations l10n) {
    final BackupFileChoice? file = _file;
    final int? size = file?.size;
    return BackupSection(
      title: l10n.restorePick,
      icon: Icons.folder_open_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            file?.name ?? l10n.restoreNoFile,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontWeight: file == null ? FontWeight.w400 : FontWeight.w600,
            ),
          ),
          if (size != null && file != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              '${(size / 1024).toStringAsFixed(1)} KB',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const ValueKey<String>('restoreChooseFileButton'),
            onPressed: _busy ? null : _pick,
            icon: _picking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.file_open_outlined, size: 20),
            label: Text(
              file == null ? l10n.actionChooseFile : l10n.actionChangeFile,
            ),
          ),
        ],
      ),
    );
  }

  Widget _passwordSection(AppLocalizations l10n) {
    return BackupSection(
      title: l10n.restorePasswordTitle,
      icon: Icons.key_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextField(
            key: const ValueKey<String>('restorePasswordField'),
            controller: _passwordController,
            enabled: !_busy,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[],
            decoration: InputDecoration(labelText: l10n.labelPassword),
            onSubmitted: (_) {
              if (!_busy) {
                _verify();
              }
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey<String>('restoreVerifyButton'),
            onPressed: _busy ? null : _verify,
            child: _verifying
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Flexible(child: Text(l10n.restoreVerify)),
                    ],
                  )
                : Text(l10n.restoreVerify),
          ),
        ],
      ),
    );
  }

  Widget _previewSection(AppLocalizations l10n, RestorePreview preview) {
    final DateTime? createdAt = preview.createdAt;
    return BackupSection(
      title: l10n.restorePreviewTitle,
      icon: Icons.fact_check_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (createdAt != null) ...<Widget>[
            Text(
              _createdAtText(l10n, createdAt),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              Chip(
                avatar: const Icon(Icons.person_outline, size: 16),
                label: Text(l10n.restoreAccountCount(preview.totalCount)),
              ),
              if (preview.duplicateCount > 0)
                Chip(
                  avatar: Icon(
                    Icons.content_copy_outlined,
                    size: 16,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                  label: Text(l10n.restoreDuplicates(preview.duplicateCount)),
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .secondaryContainer,
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _selectStrategy(DuplicateStrategy value) {
    if (value != _strategy) {
      setState(() => _strategy = value);
    }
  }

  Widget _strategySection(AppLocalizations l10n, RestorePreview preview) {
    return BackupSection(
      title: l10n.restoreStrategy,
      icon: Icons.merge_type_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (preview.duplicateCount > 0)
            RadioGroup<DuplicateStrategy>(
              groupValue: _strategy,
              onChanged: (DuplicateStrategy? value) {
                if (value != null && value != _strategy) {
                  setState(() => _strategy = value);
                }
              },
              child: Column(
                children: <Widget>[
                  _StrategyTile(
                    key: const ValueKey<String>('restoreStrategySkip'),
                    value: DuplicateStrategy.skip,
                    title: l10n.labelSkip,
                    subtitle: l10n.restoreSkipSubtitle,
                    onSelected: _selectStrategy,
                  ),
                  _StrategyTile(
                    key: const ValueKey<String>('restoreStrategyOverwrite'),
                    value: DuplicateStrategy.overwrite,
                    title: l10n.labelOverwrite,
                    subtitle: l10n.restoreOverwriteSubtitle,
                    onSelected: _selectStrategy,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          if (_applying) ...<Widget>[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(
              l10n.restoreProgress,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
          ],
          FilledButton(
            key: const ValueKey<String>('restoreStartButton'),
            onPressed: _applying ? null : _apply,
            child: Text(l10n.restoreStart),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final RestorePreview? preview = _preview;
    final String? error = _error;
    final bool hasFile = _fileBytes != null;
    return PopScope<Object?>(
      canPop: !_applying,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          _discardToken();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            key: const ValueKey<String>('restoreBackButton'),
            icon: const BackButtonIcon(),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: _applying ? null : _close,
          ),
          title: Text(l10n.restoreTitle, overflow: TextOverflow.ellipsis),
        ),
        body: SafeArea(
          child: CustomScrollView(
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: _padded(
                  BackupStepper(
                    labels: <String>[
                      l10n.restoreStepFile,
                      l10n.restoreStepPassword,
                      l10n.restoreStepImport,
                    ],
                    currentStep: preview != null ? 2 : (hasFile ? 1 : 0),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _padded(BackupNotice(message: l10n.restoreIntro)),
              ),
              SliverToBoxAdapter(child: _padded(_fileSection(l10n))),
              if (hasFile && preview == null)
                SliverToBoxAdapter(child: _padded(_passwordSection(l10n))),
              if (error != null)
                SliverToBoxAdapter(
                  child: _padded(BackupErrorText(message: error)),
                ),
              if (preview != null) ...<Widget>[
                SliverToBoxAdapter(
                  child: _padded(_previewSection(l10n, preview)),
                ),
                SliverList.builder(
                  itemCount: preview.accounts.length,
                  itemBuilder: (BuildContext context, int index) {
                    return _accountTile(preview.accounts[index]);
                  },
                ),
                SliverToBoxAdapter(
                  child: _padded(_strategySection(l10n, preview)),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        ),
      ),
    );
  }
}

class _StrategyTile extends StatelessWidget {
  const _StrategyTile({
    required this.value,
    required this.title,
    required this.subtitle,
    required this.onSelected,
    super.key,
  });

  final DuplicateStrategy value;
  final String title;
  final String subtitle;
  final ValueChanged<DuplicateStrategy> onSelected;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => onSelected(value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Radio<DuplicateStrategy>(value: value),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
