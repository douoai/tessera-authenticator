import 'package:flutter/material.dart';
import 'package:tessera_authenticator/app.dart';
import 'package:tessera_authenticator/app_dependencies.dart';
import 'package:tessera_authenticator/bootstrap.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/presentation/lock/auth_error_text.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/app_logo.dart';
import 'package:tessera_authenticator/presentation/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TesseraBootstrapApp());
}

/// Resolves the dependency graph before showing the app.
///
/// A failure here (for example, the database cannot be opened) is shown as a
/// retryable screen instead of a blank window.
class TesseraBootstrapApp extends StatefulWidget {
  const TesseraBootstrapApp({super.key});

  @override
  State<TesseraBootstrapApp> createState() => _TesseraBootstrapAppState();
}

class _TesseraBootstrapAppState extends State<TesseraBootstrapApp> {
  late Future<AppDependencies> _dependencies;

  @override
  void initState() {
    super.initState();
    _dependencies = bootstrapDependencies();
  }

  void _retry() {
    setState(() {
      _dependencies = bootstrapDependencies();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppDependencies>(
      future: _dependencies,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return TesseraApp(dependencies: snapshot.data!);
        }
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          home: snapshot.hasError
              ? _BootstrapFailure(error: snapshot.error, onRetry: _retry)
              : const SplashScreen(),
        );
      },
    );
  }
}

class _BootstrapFailure extends StatelessWidget {
  const _BootstrapFailure({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final detail = switch (error) {
      final AppException failure => failure.code,
      final Object failure => failure.runtimeType.toString(),
      _ => 'unknown',
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Center(child: AppLogo(size: 72)),
                  const SizedBox(height: 24),
                  Text(
                    'Tessera could not start',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '启动失败 · $detail',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry / 重试'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
