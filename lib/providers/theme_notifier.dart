import 'package:flutter/material.dart';

/// Holds the current [ThemeMode] and exposes a [toggle] method.
class ThemeNotifier extends ValueNotifier<ThemeMode> {
  ThemeNotifier() : super(ThemeMode.light);

  void toggle() {
    value = isDark ? ThemeMode.light : ThemeMode.dark;
  }

  bool get isDark => value == ThemeMode.dark;
}

/// Provides [ThemeNotifier] to the entire widget tree.
class ThemeScope extends InheritedWidget {
  final ThemeNotifier notifier;

  const ThemeScope({
    super.key,
    required this.notifier,
    required super.child,
  });

  /// Retrieve the [ThemeNotifier] from the nearest [ThemeScope] ancestor.
  static ThemeNotifier of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<ThemeScope>();
    assert(scope != null, 'No ThemeScope found in widget tree.');
    return scope!.notifier;
  }

  @override
  bool updateShouldNotify(ThemeScope old) => old.notifier != notifier;
}
