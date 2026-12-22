import 'package:cortex/design.dart';
// lib/navigation.dart

import 'package:flutter/material.dart';

import 'main.dart';
import 'routes.dart';
import 'sheet_motion.dart';
import 'login/welcome_account.dart';
import 'login/upgrade.dart';

Future<void> openLoginSheet(BuildContext context, {String? email}) =>
    Navigator.of(context)
        .push(WelcomeRoute((_) => WelcomeAccount(email: email), compact: true));

/// Horizontal pages slide and fade. Vertical pages keep their scale effect.
///
/// [screen]: The widget for the screen to navigate to.
/// [direction]: The starting offset for the slide animation.
///              For example, Offset(1.0, 0.0) slides in from the right in LTR.
///              In RTL mode, this automatically flips to slide in from the left.
Future<T?> navigateToScreen<T extends Object?>(
  Widget screen, {
  required Offset direction,
  bool isReplace = false,
}) {
  final context = navigatorKey.currentContext;
  if (context == null) {
    debugPrint("Navigation failed: Navigator context is not available.");
    return Future.value(null); // This is a safe fallback
  }

  if (screen is UpgradeAccountScreen && screen.showLoginFirst && !isReplace) {
    return openLoginSheet(context).then<T?>((_) => null);
  }
  if (direction.dx != 0 && direction.dy == 0) {
    final route = SlideRightRoute<T>(page: screen, fromStart: direction.dx < 0);
    return isReplace
        ? Navigator.pushReplacement<T, Object?>(context, route)
        : Navigator.push<T>(context, route);
  }

  final isRtl = Directionality.of(context) == TextDirection.rtl;
  final effectiveDirection = isRtl
      ? Offset(-direction.dx, direction.dy)
      : direction;

  final slideTween = Tween<Offset>(
    begin: effectiveDirection,
    end: Offset.zero,
  ).chain(CurveTween(curve: CortexMotion.travel));
  final scaleTween = Tween<double>(
    begin: 0.95,
    end: 1.0,
  ).chain(CurveTween(curve: CortexMotion.travel));
  final fadeTween = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).chain(CurveTween(curve: const Interval(0.0, 0.6, curve: Curves.easeIn)));

  final route = PageRouteBuilder<T>(
    // The new screen widget itself.
    pageBuilder: (_, _, _) => screen,

    // Use the runtime type of the screen widget as the route name for Analytics
    settings: RouteSettings(name: screen.runtimeType.toString()),

    // Snappy duration for smooth feel.
    transitionDuration: CortexMotion.of(context, CortexMotion.slide),
    reverseTransitionDuration: CortexMotion.of(context, CortexMotion.slide),

    // The core of the custom animation.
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

  if (isReplace) {
    return Navigator.pushReplacement(context, route);
  } else {
    return Navigator.push<T>(context, route);
  }
}

