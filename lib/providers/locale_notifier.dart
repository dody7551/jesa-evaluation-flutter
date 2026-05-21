import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kPrefsLocaleCode = 'app_locale_code';

/// Holds the active [Locale] (fr | en) with persistence.
///
/// Initial locale should be read once in [main] (see [EvaluationApp]) to avoid
/// racing async [SharedPreferences] against user taps on the language switcher.
class LocaleNotifier extends ValueNotifier<Locale> {
  LocaleNotifier([super.value = const Locale('fr')]);

  Future<void> setLocale(Locale locale) async {
    final code = locale.languageCode;
    if (code != 'fr' && code != 'en') return;

    if (value == locale) {
      return;
    }

    debugPrint('[I18N] switching locale -> $code');
    value = locale;
    debugPrint('[I18N] locale changed -> $code');

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPrefsLocaleCode, code);
    } catch (e) {
      debugPrint('[I18N] persist locale failed: $e');
    }
  }
}

/// Provides [LocaleNotifier] above [MaterialApp].
class LocaleScope extends InheritedWidget {
  final LocaleNotifier notifier;

  const LocaleScope({
    super.key,
    required this.notifier,
    required super.child,
  });

  static LocaleNotifier of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LocaleScope>();
    assert(scope != null, 'No LocaleScope found in widget tree.');
    return scope!.notifier;
  }

  @override
  bool updateShouldNotify(LocaleScope oldWidget) =>
      oldWidget.notifier != notifier;
}
