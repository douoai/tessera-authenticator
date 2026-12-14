import 'package:get_it/get_it.dart';

import '../app_dependencies.dart';

/// Process-wide service locator.
///
/// The composition root (`bootstrapDependencies`) builds the immutable
/// [AppDependencies] graph once and registers it here. Widgets resolve their
/// collaborators through `AppScope`, while non-widget startup code and tests
/// can access the same instance through this locator.
final GetIt serviceLocator = GetIt.instance;

/// Registers [dependencies], replacing a previous graph during a retry.
void registerAppDependencies(AppDependencies dependencies) {
  if (serviceLocator.isRegistered<AppDependencies>()) {
    serviceLocator.unregister<AppDependencies>();
  }
  serviceLocator.registerSingleton<AppDependencies>(dependencies);
}

/// Resolves the registered dependency graph.
AppDependencies resolveAppDependencies() => serviceLocator<AppDependencies>();
