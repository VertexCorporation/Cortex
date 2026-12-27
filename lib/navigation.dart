import 'sheet.dart';
// lib/navigation.dart

import 'package:flutter/material.dart';

import 'main.dart';
import 'sheet_motion.dart';
import 'login/welcome_account.dart';
import 'login/upgrade.dart';

Future<void> openLoginSheet(BuildContext context, {String? email}) =>
    Navigator.of(context)
        .push(WelcomeRoute((_) => WelcomeAccount(email: email), compact: true));

/// Secondary actions use a sheet unless the caller requests a full page.
Future<T?> navigateToScreen<T extends Object?>(
  Widget screen, {
  required Offset direction,
  bool isReplace = false,
  bool fullScreen = false,
}) {
  final context = navigatorKey.currentContext;
  if (context == null) {
    debugPrint("Navigation failed: Navigator context is not available.");
    return Future.value(null); // This is a safe fallback
  }

  if (screen is UpgradeAccountScreen && screen.showLoginFirst && !isReplace) {
    return openLoginSheet(context).then<T?>((_) => null);
  }
  final settings = RouteSettings(name: screen.runtimeType.toString());
  final Route<T> route = fullScreen
      ? _pageRoute<T>(context, screen, direction, settings)
      : cortexPanelRoute<T>(builder: (_) => screen, settings: settings);
  return isReplace
      ? Navigator.pushReplacement<T, Object?>(context, route)
      : Navigator.push<T>(context, route);
}

PageRoute<T> _pageRoute<T>(
  BuildContext context,
  Widget screen,
  Offset direction,
  RouteSettings settings,
) {
  return MaterialPageRoute<T>(builder: (_) => screen, settings: settings);
}
