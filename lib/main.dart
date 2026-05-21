import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:evaluation_app_flutter/l10n/app_localizations.dart';

import 'agent/global_agent.dart';
import 'providers/locale_notifier.dart';
import 'providers/theme_notifier.dart';
import 'repositories/action_plan_local_repository.dart';
import 'repositories/audit_local_repository.dart';
import 'screens/login_screen.dart';
import 'screens/admin_login_screen.dart';
import 'widgets/global_agent_overlay.dart';

// ─── Palette ──────────────────────────────────────────────────────────────────
const _primaryBlue     = Color(0xFF2D7DD2); // soft medium blue
const _secondaryOrange = Color(0xFFF0A500); // soft warm amber

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await ActionPlanLocalRepository.instance.load(prefs);
  await AuditLocalRepository.instance.load(prefs);
  final initialLocale = await _readSavedLocale();
  runApp(EvaluationApp(initialLocale: initialLocale));
}

Future<Locale> _readSavedLocale() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString('app_locale_code');
    if (code != null && (code == 'fr' || code == 'en')) {
      debugPrint('[I18N] startup locale from prefs: $code');
      return Locale(code);
    }
  } catch (e) {
    debugPrint('[I18N] read saved locale failed: $e');
  }
  return const Locale('fr');
}

class EvaluationApp extends StatefulWidget {
  final Locale initialLocale;

  const EvaluationApp({
    super.key,
    this.initialLocale = const Locale('fr'),
  });

  @override
  State<EvaluationApp> createState() => _EvaluationAppState();
}

class _EvaluationAppState extends State<EvaluationApp> {
  late final LocaleNotifier _localeNotifier;
  final _themeNotifier = ThemeNotifier();

  @override
  void initState() {
    super.initState();
    _localeNotifier = LocaleNotifier(widget.initialLocale);
  }

  @override
  void dispose() {
    _themeNotifier.dispose();
    _localeNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LocaleScope(
      notifier: _localeNotifier,
      child: ThemeScope(
        notifier: _themeNotifier,
        child: ValueListenableBuilder<Locale>(
          valueListenable: _localeNotifier,
          builder: (_, locale, __) {
            debugPrint(
              '[I18N] MaterialApp rebuilt with locale=${locale.languageCode}',
            );
            return ValueListenableBuilder<ThemeMode>(
              valueListenable: _themeNotifier,
              builder: (_, mode, __) => MaterialApp(
                onGenerateTitle: (ctx) =>
                    AppLocalizations.of(ctx)?.appTitle ?? 'Evaluation',
                debugShowCheckedModeBanner: false,
                locale: locale,
                localizationsDelegates:
                    AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                localeResolutionCallback:
                    (deviceLocale, supportedLocales) {
                  for (final l in supportedLocales) {
                    if (l.languageCode == locale.languageCode) return l;
                  }
                  if (deviceLocale != null) {
                    for (final l in supportedLocales) {
                      if (l.languageCode == deviceLocale.languageCode) {
                        return l;
                      }
                    }
                  }
                  return supportedLocales.first;
                },
                theme: _buildTheme(Brightness.light),
                darkTheme: _buildTheme(Brightness.dark),
                themeMode: mode,
                navigatorKey: kNavigatorKey,
                navigatorObservers: [kRouteObserver],
                initialRoute: '/',
                routes: {
                  '/': (_) => const LoginScreen(),
                  '/admin': (_) => const AdminLoginScreen(),
                },
                builder: (ctx, child) => GlobalAgentOverlay(
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

ThemeData _buildTheme(Brightness brightness) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: _primaryBlue,
    secondary: _secondaryOrange,
    brightness: brightness,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    brightness: brightness,

    // ── Typographie ──────────────────────────────────────────────
    textTheme: const TextTheme(
      headlineLarge: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineMedium: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.3),
      titleLarge: TextStyle(fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontWeight: FontWeight.w600),
      titleSmall: TextStyle(fontWeight: FontWeight.w600),
      bodyLarge: TextStyle(fontSize: 16, height: 1.5),
      bodyMedium: TextStyle(fontSize: 14, height: 1.5),
      bodySmall: TextStyle(fontSize: 12, height: 1.4),
      labelLarge: TextStyle(fontWeight: FontWeight.w600, letterSpacing: 0.3),
    ),

    // ── AppBar ────────────────────────────────────────────────────
    appBarTheme: AppBarTheme(
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 1,
      backgroundColor: colorScheme.surfaceContainerHighest,
      titleTextStyle: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      iconTheme: IconThemeData(color: colorScheme.onSurface),
    ),

    // ── Card ──────────────────────────────────────────────────────
    cardTheme: CardThemeData(
      elevation: 2,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
    ),

    // ── FilledButton ──────────────────────────────────────────────
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(double.infinity, 50),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
    ),

    // ── OutlinedButton ────────────────────────────────────────────
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),

    // ── TextButton ────────────────────────────────────────────────
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),

    // ── FloatingActionButton ──────────────────────────────────────
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      backgroundColor: colorScheme.primary,
      foregroundColor: colorScheme.onPrimary,
      elevation: 3,
    ),

    // ── InputDecoration (TextField / Dropdown) ────────────────────
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colorScheme.surfaceContainerHighest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.outline.withAlpha(80)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.error),
      ),
      floatingLabelStyle: TextStyle(
        color: colorScheme.primary,
        fontWeight: FontWeight.w600,
      ),
    ),

    // ── SnackBar ──────────────────────────────────────────────────
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      contentTextStyle: const TextStyle(fontSize: 14),
    ),

    // ── Dialog ────────────────────────────────────────────────────
    dialogTheme: DialogThemeData(
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    ),

    // ── Chip ──────────────────────────────────────────────────────
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    ),

    // ── Divider ───────────────────────────────────────────────────
    dividerTheme: DividerThemeData(
      space: 1,
      thickness: 1,
      color: colorScheme.outlineVariant,
    ),
  );
}
