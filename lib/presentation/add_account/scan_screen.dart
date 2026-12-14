import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_scope.dart';
import '../shared/error_text.dart';
import 'account_preview_screen.dart';
import 'add_account_cubit.dart';
import 'widgets/scan_problem_panel.dart';

/// Camera QR scanner for the add-account flow.
///
/// Detection is guarded so a single frame is processed once; the camera is
/// paused while the draft is prepared, and resumed when the user comes back
/// without saving.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  late final MobileScannerController _controller;

  AddAccountCubit? _cubit;
  bool _processing = false;
  bool _navigating = false;
  bool _pickingImage = false;
  String? _scanError;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
    );
    WidgetsBinding.instance.addObserver(this);
  }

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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      return;
    }
    // Returning from system settings (or the gallery) re-tries the camera.
    unawaited(_retryCamera());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller.dispose());
    final cubit = _cubit;
    if (cubit != null) {
      unawaited(cubit.disposeFlow());
    }
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openSettings() async {
    final l10n = AppLocalizations.of(context);
    try {
      await openAppSettings();
    } catch (_) {
      _showMessage(l10n.errCameraUnavailable);
    }
  }

  Future<void> _retryCamera() async {
    if (!mounted || _navigating) {
      return;
    }
    final MobileScannerState state = _controller.value;
    if (state.isRunning || state.isStarting) {
      return;
    }
    try {
      await _controller.start();
    } catch (_) {
      // The controller publishes the error to its value, which drives the
      // dedicated problem panel through MobileScanner's errorBuilder.
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller.toggleTorch();
    } catch (_) {
      // A device without a torch simply ignores the request.
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_processing || _navigating) {
      return;
    }
    for (final Barcode barcode in capture.barcodes) {
      final String? raw = barcode.rawValue;
      if (raw != null && raw.isNotEmpty) {
        unawaited(_processRaw(raw));
        return;
      }
    }
  }

  Future<void> _scanAgain() async {
    if (!mounted) {
      return;
    }
    setState(() => _scanError = null);
    await _retryCamera();
  }

  Future<void> _pickFromGallery() async {
    if (_processing || _navigating || _pickingImage) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _pickingImage = true);
    try {
      final List<PlatformFile> files = await FilePicker.pickFiles(
        type: FileType.image,
      );
      if (files.isEmpty) {
        return;
      }
      final String? path = files.first.path;
      if (path == null) {
        _showMessage(l10n.addScanFromGalleryFailed);
        return;
      }
      final BarcodeCapture? capture = await _controller.analyzeImage(
        path,
        formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
      );
      String? raw;
      if (capture != null) {
        for (final Barcode barcode in capture.barcodes) {
          final String? value = barcode.rawValue;
          if (value != null && value.isNotEmpty) {
            raw = value;
            break;
          }
        }
      }
      if (raw == null) {
        _showMessage(l10n.addScanFromGalleryFailed);
        return;
      }
      await _processRaw(raw);
    } catch (_) {
      _showMessage(l10n.addScanFromGalleryFailed);
    } finally {
      if (mounted) {
        setState(() => _pickingImage = false);
      }
    }
  }

  Future<void> _processRaw(String raw) async {
    if (_processing || _navigating || !mounted) {
      return;
    }
    final cubit = _cubit;
    if (cubit == null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      _processing = true;
      _scanError = null;
    });
    try {
      await _controller.pause();
    } catch (_) {
      // The camera may already be stopped; preparation can still proceed.
    }

    final Object? error = await cubit.prepareFromUri(raw);
    if (!mounted) {
      return;
    }
    if (error != null) {
      // Keep the failure visible until the user explicitly retries, so a
      // rejected code cannot flash by unseen.
      setState(() {
        _processing = false;
        _scanError = errorText(l10n, error);
      });
      return;
    }

    final pending = cubit.state.pending;
    if (pending == null) {
      setState(() => _processing = false);
      await _retryCamera();
      return;
    }

    setState(() => _processing = false);
    _navigating = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider<AddAccountCubit>.value(
          value: cubit,
          child: AccountPreviewScreen(pending: pending),
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    _navigating = false;
    if (!cubit.state.saved) {
      await _retryCamera();
    }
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
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(l10n.addScanTitle),
        ),
        body: SafeArea(
          child: ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, state, _) {
              final bool hasError = state.error != null;
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  MobileScanner(
                    controller: _controller,
                    fit: BoxFit.cover,
                    onDetect: _onDetect,
                    placeholderBuilder: (_) =>
                        const ColoredBox(color: Colors.black),
                    errorBuilder: (_, error) => ScanProblemPanel(
                      permissionDenied:
                          error.errorCode ==
                          MobileScannerErrorCode.permissionDenied,
                      onOpenSettings: _openSettings,
                      onRetry: _retryCamera,
                    ),
                  ),
                  if (!hasError) ...<Widget>[
                    if (_scanError == null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Center(
                            child: FractionallySizedBox(
                              widthFactor: 0.72,
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: Container(
                                  key: const Key('add-scan-viewfinder'),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(28),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.9,
                                      ),
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 12,
                      right: 16,
                      child: IconButton.filledTonal(
                        key: const Key('add-torch-button'),
                        tooltip: state.torchState == TorchState.on
                            ? l10n.addTorchOff
                            : l10n.addTorchOn,
                        onPressed:
                            state.isRunning &&
                                state.torchState != TorchState.unavailable
                            ? _toggleTorch
                            : null,
                        icon: Icon(
                          state.torchState == TorchState.on
                              ? Icons.flashlight_off_rounded
                              : Icons.flashlight_on_rounded,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 24,
                      right: 24,
                      bottom: 96,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            l10n.addScanHint,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (_scanError != null && !hasError)
                    Positioned(
                      top: 16,
                      left: 16,
                      right: 16,
                      child: Material(
                        color: Theme.of(context).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                _scanError!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onErrorContainer,
                                ),
                              ),
                              const SizedBox(height: 4),
                              TextButton(
                                key: const Key('add-scan-again'),
                                onPressed: _processing ? null : _scanAgain,
                                child: Text(l10n.addScanAgain),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_processing)
                    const Positioned.fill(
                      child: IgnorePointer(
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: 24,
                    child: FilledButton.tonalIcon(
                      key: const Key('add-gallery-button'),
                      onPressed: _pickingImage || _processing
                          ? null
                          : _pickFromGallery,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(l10n.addGallery),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
