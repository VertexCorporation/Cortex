import 'package:cortex/brand/icon.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../sheet.dart';
import '../../theme.dart';
import '../../app.dart' show InvertedColor;
import '../widgets/panel.dart';
import '../../notifications/introvert.dart';
import '../providers/general.dart';

class AppThemeSection extends StatelessWidget {
  const AppThemeSection({super.key});

  /// Returns the localized name for a given theme code.
  String _getLocalizedThemeName(
    AppLocalizations localizations,
    String themeCode,
  ) {
    final Map<String, String> mapping = {
      'system': localizations.prefAuto,
      'light': localizations.light,
      'dark': localizations.dark,
      'love': localizations.love,
      'nature': localizations.nature,
      'behindTheSlaughter': localizations.behindTheSlaughter,
      'grayscale': localizations.grayscale,
      'ocean': localizations.ocean,
      'scarletSnow': localizations.scarletSnow,
      'cyberpunk': localizations.cyberpunk,
      'sunset': localizations.sunset,
      'coffee': localizations.coffee,
      'deepSpace': localizations.deepSpace,
    };
    return mapping[themeCode] ?? themeCode;
  }

  /// Determines the minimum subscription level required to unlock a theme.
  int _getRequiredSubscriptionLevelForTheme(String themeCode) {
    switch (themeCode) {
      case 'system':
      case 'light':
      case 'dark':
      case 'grayscale':
        return 0; // Free
      case 'nature':
      case 'ocean':
      case 'behindTheSlaughter':
      case 'scarletSnow':
      case 'love':
      case 'cyberpunk':
      case 'sunset':
      case 'coffee':
      case 'deepSpace':
        return 1; // Requires at least Plus
      default:
        return 99; // Unknown themes are locked by default
    }
  }

  /// Checks if a specific theme is enabled based on the user's active tier.
  bool _isThemeEnabled(SettingsGeneralProvider provider, String themeCode) {
    final int activeTierIndex = provider.subscription.effectiveTier.planIndex;
    final int requiredLevel = _getRequiredSubscriptionLevelForTheme(themeCode);

    return activeTierIndex >= requiredLevel;
  }

  /// Sorts themes: Base > Enabled Alphabetical > Locked.
  List<Map<String, dynamic>> _sortThemes(List<Map<String, dynamic>> themes) {
    themes.sort((a, b) {
      final bool aEnabled = a['enabled'] as bool;
      final bool bEnabled = b['enabled'] as bool;
      final String aCode = a['code'] as String;
      final String bCode = b['code'] as String;
      final String aName = a['name'] as String;
      final String bName = b['name'] as String;

      const List<String> baseThemeOrder = [
        'system',
        'light',
        'dark',
        'grayscale',
      ];
      final int aBaseIndex = baseThemeOrder.indexOf(aCode);
      final int bBaseIndex = baseThemeOrder.indexOf(bCode);

      if (aBaseIndex != -1 && bBaseIndex != -1) {
        return aBaseIndex.compareTo(bBaseIndex);
      }
      if (aBaseIndex != -1) return -1;
      if (bBaseIndex != -1) return 1;

      if (aEnabled && !bEnabled) return -1;
      if (!aEnabled && bEnabled) return 1;

      if (aEnabled && bEnabled) {
        return aName.toLowerCase().compareTo(bName.toLowerCase());
      }

      if (!aEnabled && !bEnabled) {
        final int aRequiredLevel = _getRequiredSubscriptionLevelForTheme(aCode);
        final int bRequiredLevel = _getRequiredSubscriptionLevelForTheme(bCode);
        if (aRequiredLevel != bRequiredLevel) {
          return aRequiredLevel.compareTo(bRequiredLevel);
        }
        return aName.toLowerCase().compareTo(bName.toLowerCase());
      }
      return 0;
    });
    return themes;
  }

  /// Displays the theme selection dialog with responsive scaling.
  Future<void> _showThemeSelectionDialog(BuildContext context) async {
    final generalProvider = context.read<SettingsGeneralProvider>();
    final themeProvider = context.read<ThemeProvider>();
    final notificationService = context.read<IntrovertNotificationService>();
    final appLocalizations = AppLocalizations.of(context)!;

    List<Map<String, dynamic>> themesList =
        ['system', ...AppColors.overlayStyles.keys].map((code) {
          return {
            'code': code,
            'name': _getLocalizedThemeName(appLocalizations, code),
            'enabled': _isThemeEnabled(generalProvider, code),
          };
        }).toList();
    themesList = _sortThemes(themesList);

    final code = await showPreferencePanel<String>(
      context,
      appLocalizations.theme,
      (_) => ChoiceRows(
        initial: themeProvider.selection,
        builder: (selected, select) => SettingGroup([
          for (final item in themesList)
            SettingRow(
              item['name'] as String,
              leading: Builder(
                builder: (context) {
                  final code = item['code'] as String;
                  final resolved = ThemeProvider.resolve(code);
                  final colors = AppColors.getThemeColors(resolved);
                  return Container(
                    width: 36,
                    height: 36,
                    padding: const EdgeInsets.all(1.5),
                    decoration: BoxDecoration(
                      color: colors.primaryColor.inverted,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.background,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Center(
                        child: Container(
                          height: 9, width: 20,
                          decoration: BoxDecoration(
                            color: colors.primaryColor,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              () {
                if (item['enabled'] != true) {
                  notificationService.showNotification(
                    message: appLocalizations.themeLocked,
                    type: NotificationType.error,
                  );
                  return;
                }
                select(item['code'] as String);
              },
              trailing: item['enabled'] != true
                  ? const VertexIcon(Icons.lock_outline_rounded, size: 18)
                  : item['code'] == selected
                  ? const SelectionTick()
                  : const SizedBox.shrink(),
            ),
        ]),
      ),
    );
    if (context.mounted && code != null) await themeProvider.changeTheme(code);
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final appLocalizations = AppLocalizations.of(context)!;
    final themeProvider = context.watch<ThemeProvider>();
    final currentThemeName = _getLocalizedThemeName(
      appLocalizations,
      themeProvider.selection,
    );

    return SettingRow(
      appLocalizations.prefAppearance,
      () => openPreferences(
        context,
        PreferencePage.appearance,
        appLocalizations.prefAppearance,
        first: Builder(
          builder: (ctx) {
            final active = ctx.watch<ThemeProvider>().selection;
            return SettingRow(
              appLocalizations.theme,
              () => _showThemeSelectionDialog(context),
              value: _getLocalizedThemeName(appLocalizations, active),
            );
          },
        ),
      ),
      icon: Icons.dark_mode_outlined,
      value: currentThemeName,
    );
  }
}
