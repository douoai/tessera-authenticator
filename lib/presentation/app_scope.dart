import 'package:flutter/material.dart';
import 'package:tessera_authenticator/app_dependencies.dart';

/// Provides the immutable dependency graph to the widget tree.
final class AppScope extends InheritedWidget {
  const AppScope({
    required this.dependencies,
    required this.navigatorKey,
    required super.child,
    super.key,
  });

  final AppDependencies dependencies;
  final GlobalKey<NavigatorState> navigatorKey;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing from the widget tree');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) {
    return oldWidget.dependencies != dependencies ||
        oldWidget.navigatorKey != navigatorKey;
  }
}
