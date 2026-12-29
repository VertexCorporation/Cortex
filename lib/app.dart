import 'package:cortex/notifications/introvert.dart' show NoticeRoutes;
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'routes.dart' show CortexAndroidPageTransitionsBuilder;
import 'security/devices.dart';
import 'security/lock.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/settings/preferences.dart';
// app.dart
//
// Root application widget and shared app-level utilities.
//
// - Cortex: wraps [MaterialApp] with theming, localization, and navigator key.
// - InvertedColor: small color utility variant used across the app.

import 'dart:async';

import 'package:cortex/analytics/service.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/language.dart';
import 'package:cortex/src/home_widget/cortex_chat.home_widget.dart'
    if (dart.library.html) 'package:cortex/platform/home_widget_stub.dart';
import 'package:cortex/tasks/service.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

/// Root application widget. Wraps [MaterialApp] with localization, theming,
/// and the global [navigatorKey].
class Cortex extends StatelessWidget {
  const Cortex({
    super.key,
    required this.navigatorKey,
    this.startupScreen,
    this.sheetObserver,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget? startupScreen;
  final NavigatorObserver? sheetObserver;

  static ThemeData? _cachedThemeData;
  static String? _cachedThemeName;
  static String? _lastWidgetLocaleCode;

  static ThemeData themeFor(String currentTheme) {
    if (_cachedThemeName == currentTheme && _cachedThemeData != null) {
      return _cachedThemeData!;
    }

    final colors = AppColors.getThemeColors(currentTheme);
    final bool isDark =
        ThemeData.estimateBrightnessForColor(colors.background) ==
        Brightness.dark;
    final foreground = isDark
        ? const Color(0xFFF9F9F9)
        : const Color(0xFF0A0A0A);
    final scheme = ColorScheme.fromSeed(
      seedColor: colors.senaryColor,
      brightness: isDark ? Brightness.dark : Brightness.light,
    ).copyWith(surface: colors.background, onSurface: foreground);
    final ThemeData baseTheme = ThemeData(
      brightness: isDark ? Brightness.dark : Brightness.light,
      fontFamily: 'Inter',
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: CortexDesign.typography,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CortexAndroidPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );

    _cachedThemeName = currentTheme;
    _cachedThemeData = baseTheme.copyWith(
      textTheme: baseTheme.textTheme.apply(
        fontFamily: 'Inter',
        bodyColor: foreground,
        displayColor: foreground,
        fontFamilyFallback: const [
          'Roboto',
          'Segoe UI',
          'San Francisco',
          'PingFang SC',
          'Heiti SC',
          'Noto Sans CJK SC',
          'Noto Sans CJK TC',
          'Noto Sans CJK JP',
          'Noto Sans CJK KR',
          'Arial',
          'Noto Sans',
          'sans-serif',
        ],
      ),
      primaryColor: colors.background,
      scaffoldBackgroundColor: colors.background,
      colorScheme: scheme,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (!states.contains(WidgetState.selected)) return null;
          final thumb = isDark ? Colors.white : Colors.black;
          return states.contains(WidgetState.disabled)
              ? thumb.withValues(alpha: .48)
              : thumb;
        }),
        trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (!states.contains(WidgetState.selected)) return null;
          return foreground.withValues(
            alpha: states.contains(WidgetState.disabled) ? .14 : .34,
          );
        }),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 24,
      ),
      cardTheme: CardThemeData(
        color: colors.background,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CortexDesign.cardRadius),
          side: BorderSide(color: colors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.background,
          foregroundColor: foreground,
          disabledBackgroundColor: colors.background,
          side: BorderSide(color: colors.border),
          minimumSize: const Size(48, CortexDesign.control),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CortexDesign.radius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: colors.background,
          foregroundColor: foreground,
          side: BorderSide(color: colors.border),
          minimumSize: const Size(48, CortexDesign.control),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CortexDesign.radius),
          ),
        ),
      ),
      iconTheme: IconThemeData(size: CortexDesign.icon, color: foreground),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          iconSize: CortexDesign.icon,
          foregroundColor: foreground,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.background,
          foregroundColor: foreground,
          disabledBackgroundColor: colors.background,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          side: BorderSide(color: colors.border),
          minimumSize: const Size(48, CortexDesign.control),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CortexDesign.radius),
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        constraints: const BoxConstraints(maxWidth: CortexDesign.sheetWidth),
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        constraints: const BoxConstraints(
          minWidth: 280,
          maxWidth: CortexDesign.dialogWidth,
        ),
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: foreground,
        selectionColor: colors.senaryColor.withValues(alpha: 0.3),
        selectionHandleColor: foreground,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Color.alphaBlend(
          foreground.withValues(alpha: .065),
          colors.background,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: foreground.withValues(alpha: .12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: foreground, width: 1),
        ),
        focusColor: colors.senaryColor,
        hintStyle: TextStyle(color: foreground.withValues(alpha: .65)),
        labelStyle: TextStyle(color: foreground.withValues(alpha: .65)),
      ),
    );

    return _cachedThemeData!;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<ThemeProvider, LocaleProvider>(
      builder: (context, themeProvider, localeProvider, _) {
        final locale = localeProvider.locale;
        if (_lastWidgetLocaleCode != locale.languageCode) {
          _lastWidgetLocaleCode = locale.languageCode;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            unawaited(() async {
              try {
                await CortexQuickChatSchemaHomeWidget.saveData(
                  messageHint: lookupAppLocalizations(locale).messageHint,
                );
                await CortexQuickChatSchemaHomeWidget.updateWidget();
                await TaskService().load();
              } catch (_) {
                // A home-screen widget is an optional presentation surface.
              }
            }());
          });
        }
        return MaterialApp(
          scrollBehavior: const CortexScrollBehavior(),
          navigatorKey: navigatorKey,
          navigatorObservers: <NavigatorObserver>[
            AnalyticsService().observer,
            ?sheetObserver,
            NoticeRoutes.instance,
          ],
          themeAnimationDuration: Duration.zero,
          theme: themeFor(themeProvider.currentTheme),
          builder: (BuildContext context, Widget? child) {
            try {
              themeProvider.updateSystemUIOverlayStyle();
            } catch (_) {}
            return ListenableBuilder(
              listenable: Preferences.instance,
              child: child,
              builder: (context, content) {
                final media = MediaQuery.of(context);
                final contrast = media.highContrast || Pref.contrast.enabled;
                final ink = AppColors.primaryColor.inverted;
                final accent = Preferences.accent(
                  ink,
                  Pref.accent.value,
                  AppColors.background.computeLuminance() < .45,
                );
                final base = Theme.of(context);
                return PreferenceScope(
                  notifier: Preferences.instance,
                  child: MediaQuery(
                    data: media.copyWith(
                      highContrast: contrast,
                      disableAnimations:
                          media.disableAnimations || Pref.motion.enabled,
                    ),
                    child: Theme(
                      data: base.copyWith(
                        colorScheme: base.colorScheme.copyWith(primary: accent),
                        switchTheme: base.switchTheme.copyWith(
                          trackColor: WidgetStateProperty.resolveWith((states) =>
                            states.contains(WidgetState.selected) &&
                            !states.contains(WidgetState.disabled)
                              ? accent.withValues(alpha: .68)
                              : base.switchTheme.trackColor?.resolve(states)),
                        ),
                        dividerColor: AppColors.border,
                        textSelectionTheme: TextSelectionThemeData(
                          cursorColor: accent,
                          selectionHandleColor: accent,
                          selectionColor: accent.withValues(alpha: .28),
                        ),
                      ),
                      child: SessionMonitor(child: SecurityGate(child: content!)),
                    ),
                  ),
                );
              },
            );
          },
          locale: localeProvider.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: startupScreen,
        );
      },
    );
  }
}

/// Soft luminance-based color inversion.
/// Light colors return a warm dark; dark colors return a warm light.
/// This avoids harsh arithmetic inversion and keeps the monochrome harmony.
extension InvertedColor on Color {
  Color get inverted {
    final l = computeLuminance();
    if (l > 0.5) {
      return const Color(0xFF0A0A0A);
    } else {
      return const Color(0xFFF9F9F9);
    }
  }
}
