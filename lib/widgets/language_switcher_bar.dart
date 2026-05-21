import 'package:flutter/material.dart';
import 'package:evaluation_app_flutter/l10n/app_localizations.dart';

import '../providers/locale_notifier.dart';

/// Compact FR / EN switcher with flags (runtime locale change).
class LanguageSwitcherBar extends StatelessWidget {
  const LanguageSwitcherBar({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final notifier = LocaleScope.of(context);
    final code = notifier.value.languageCode;

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 8,
      children: [
        FilterChip(
          label: Text('🇫🇷 ${l10n.languageFrench}'),
          selected: code == 'fr',
          showCheckmark: false,
          onSelected: (_) =>
              notifier.setLocale(const Locale('fr')),
        ),
        FilterChip(
          label: Text('🇬🇧 ${l10n.languageEnglish}'),
          selected: code == 'en',
          showCheckmark: false,
          onSelected: (_) =>
              notifier.setLocale(const Locale('en')),
        ),
      ],
    );
  }
}
