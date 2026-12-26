import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../sheet.dart';
import '../../theme.dart';
import '../widgets/panel.dart';
import '../../language.dart';
import '../../library/providers/catalog.dart';

class AppLanguageSection extends StatelessWidget {
  const AppLanguageSection({super.key});

  /// Returns the localized language name corresponding to the given language code.
  String _getLocalizedLanguageName(
    AppLocalizations localizations,
    String code,
  ) {
    switch (code) {
      case 'en':
        return localizations.english;
      case 'tr':
        return localizations.turkish;
      case 'zh':
        return localizations.chinese;
      case 'fr':
        return localizations.french;
      case 'hi':
        return localizations.hindi;
      case 'pt':
        return localizations.portuguese;
      case 'id':
        return localizations.indonesian;
      case 'az':
        return localizations.azerbaijani;
      case 'de':
        return localizations.german;
      case 'es':
        return localizations.spanish;
      case 'it':
        return localizations.italian;
      case 'ja':
        return localizations.japanese;
      case 'nl':
        return localizations.dutch;
      case 'ru':
        return localizations.russian;
      case 'ko':
        return localizations.korean;
      case 'ar':
        return localizations.arabic;
      default:
        return code; // Fallback for unknown codes
    }
  }

  /// Displays the language selection dialog, featuring a custom design with icons
  /// and ripple effects for an enhanced user experience.
  Future<void> _showLanguageSelectionDialog(BuildContext context) async {
    final localeProvider = context.read<LocaleProvider>();
    final appLocalizations = AppLocalizations.of(context)!;
    final modelCatalogProvider = context.read<ModelCatalogProvider>();

    // Define base languages with native names for sorting
    final allLanguages = [
      {'code': 'en', 'name': appLocalizations.english, 'native': 'English'},
      {'code': 'tr', 'name': appLocalizations.turkish, 'native': 'Türkçe'},
      {'code': 'zh', 'name': appLocalizations.chinese, 'native': '中文'},
      {'code': 'fr', 'name': appLocalizations.french, 'native': 'Français'},
      {'code': 'hi', 'name': appLocalizations.hindi, 'native': 'हिन्दी'},
      {
        'code': 'pt',
        'name': appLocalizations.portuguese,
        'native': 'Português',
      },
      {
        'code': 'id',
        'name': appLocalizations.indonesian,
        'native': 'Bahasa Indonesia',
      },
      {
        'code': 'az',
        'name': appLocalizations.azerbaijani,
        'native': 'Azərbaycan',
      },
      {'code': 'de', 'name': appLocalizations.german, 'native': 'Deutsch'},
      {'code': 'es', 'name': appLocalizations.spanish, 'native': 'Español'},
      {'code': 'it', 'name': appLocalizations.italian, 'native': 'Italiano'},
      {'code': 'ja', 'name': appLocalizations.japanese, 'native': '日本語'},
      {'code': 'nl', 'name': appLocalizations.dutch, 'native': 'Nederlands'},
      {'code': 'ru', 'name': appLocalizations.russian, 'native': 'Русский'},
      {'code': 'ko', 'name': appLocalizations.korean, 'native': '한국어'},
      {'code': 'ar', 'name': appLocalizations.arabic, 'native': 'العربية'},
    ];

    // Sort: TR first, EN second, rest alphabetically by native name
    final languages = [
      allLanguages.firstWhere((l) => l['code'] == 'tr'),
      allLanguages.firstWhere((l) => l['code'] == 'en'),
      ...allLanguages
          .where((l) => l['code'] != 'tr' && l['code'] != 'en')
          .toList()
        ..sort((a, b) {
          String getKey(String text) {
            return text
                .toLowerCase()
                .replaceAll('ç', 'c~')
                .replaceAll('ğ', 'g~')
                .replaceAll('ı', 'h~')
                .replaceAll('i', 'i')
                .replaceAll('ö', 'o~')
                .replaceAll('ş', 's~')
                .replaceAll('ü', 'u~');
          }

          return getKey(a['name']!).compareTo(getKey(b['name']!));
        }),
    ];

    final selectedLangCode = await showPreferencePanel<String>(
      context,
      appLocalizations.language,
      (_) => ChoiceRows(
        initial: localeProvider.locale.languageCode,
        builder: (selected, select) => SettingGroup([
          for (final entry in languages)
            SettingRow(
              entry['native']!,
              () => select(entry['code']!),
              trailing: entry['code'] == selected
                  ? const SelectionTick()
                  : const SizedBox.shrink(),
            ),
        ]),
      ),
    );
    if (!context.mounted) return;
    if (selectedLangCode == null ||
        selectedLangCode == localeProvider.locale.languageCode) {
      return;
    }

    // 1. Set the new locale. This will cause UI widgets that watch LocaleProvider to rebuild.
    await localeProvider.setLocale(Locale(selectedLangCode));

    // 2. Manually trigger a full refresh on the ModelCatalogProvider.
    modelCatalogProvider.refreshCatalog();

    debugPrint(
      "[AppLanguageSection] Language changed to '$selectedLangCode'. All caches cleared, models are refreshing.",
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    context.watch<ThemeProvider>();
    // Watch the LocaleProvider to rebuild this section when the language changes.
    final localeProvider = context.watch<LocaleProvider>();
    final appLocalizations = AppLocalizations.of(context)!;

    final currentLanguageCode = localeProvider.locale.languageCode;
    final currentLanguageName = _getLocalizedLanguageName(
      appLocalizations,
      currentLanguageCode,
    );

    return SettingRow(
      appLocalizations.language,
      () => _showLanguageSelectionDialog(context),
      icon: Icons.translate_rounded,
      value: currentLanguageName,
    );
  }
}
