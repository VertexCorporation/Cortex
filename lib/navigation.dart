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
  final bool isRtl = Directionality.of(context) == TextDirection.rtl;
  final Offset effectiveDirection = isRtl
      ? Offset(-direction.dx, direction.dy)
      : direction;
  final slideTween = Tween<Offset>(
    begin: effectiveDirection,
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic));
  final scaleTween = Tween<double>(
    begin: 0.95,
    end: 1.0,
  ).chain(CurveTween(curve: Curves.easeOutCubic));
  final fadeTween = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).chain(CurveTween(curve: const Interval(0.0, 0.6, curve: Curves.easeIn)));
  return PageRouteBuilder<T>(
    pageBuilder: (_, _, _) => screen,
    settings: settings,
    transitionDuration: const Duration(milliseconds: 250),
    reverseTransitionDuration: const Duration(milliseconds: 250),
    transitionsBuilder: (_, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: animation.drive(fadeTween),
        child: ScaleTransition(
          scale: animation.drive(scaleTween),
          child: SlideTransition(
            position: animation.drive(slideTween),
            child: child,
          ),
        ),
      );
    },
  );
}
