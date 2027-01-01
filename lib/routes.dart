import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:cortex/design.dart';
// lib/routes.dart

import 'package:flutter/material.dart';

/// Use the same transition for gesture progress, cancellation and button pops.
class CortexAndroidPageTransitionsBuilder extends PageTransitionsBuilder {
  const CortexAndroidPageTransitionsBuilder();

  static const _ordinary = FadeForwardsPageTransitionsBuilder();

  @override
  Duration get transitionDuration => _ordinary.transitionDuration;

  @override
  Duration get reverseTransitionDuration => _ordinary.reverseTransitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    // Material's forward translation and fade, evaluated directly at route
    // progress. No direction switch at gesture start, commit or cancellation.
    final travel = CurveTween(curve: Curves.easeInOutCubicEmphasized);
    final fade = CurveTween(curve: const Interval(0, .75));
    return FadeTransition(
      opacity: animation.drive(fade),
      child: SlideTransition(
        textDirection: Directionality.of(context),
        position: animation.drive(Tween<Offset>(
          begin: const Offset(.25, 0), end: Offset.zero,
        ).chain(travel)),
        child: FadeTransition(
          opacity: ReverseAnimation(secondaryAnimation).drive(fade),
          child: SlideTransition(
            textDirection: Directionality.of(context),
            position: secondaryAnimation.drive(Tween<Offset>(
              begin: Offset.zero, end: const Offset(-.25, 0),
            ).chain(travel)),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A page route that transitions by fading the new page in.
class FadeRoute<T> extends PageRouteBuilder<T> {
  final Widget page;

  FadeRoute({required this.page})
    : super(
        pageBuilder: (context, animation, secondaryAnimation) => page,
        transitionDuration: CortexMotion.fade,
        reverseTransitionDuration: CortexMotion.fade,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          return FadeTransition(opacity: animation, child: child);
        },
      );
}

/// Horizontal pages travel one full width from the trailing edge.
/// Both effects use the same route clock so a pop retraces every frame.
class SlideRightRoute<T> extends PageRouteBuilder<T> {
  final Widget page;
  static const _duration = CortexMotion.slide;
  static final _slide = Tween<Offset>(
    begin: const Offset(1, 0),
    end: Offset.zero,
  ).chain(CurveTween(curve: CortexMotion.travel));
  static final _fade = CurveTween(curve: CortexMotion.dissolve);

  SlideRightRoute({required this.page, bool fromStart = false})
    : super(
        settings: RouteSettings(name: page.runtimeType.toString()),
        pageBuilder: (_, _, _) => page,
        transitionDuration: _duration,
        reverseTransitionDuration: _duration,
        transitionsBuilder: (context, animation, secondary, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          if (Theme.of(context).platform == TargetPlatform.iOS) {
            return const CupertinoPageTransitionsBuilder().buildTransitions<T>(
              ModalRoute.of(context)! as PageRoute<T>,
              context,
              animation,
              secondary,
              child,
            );
          }
          final direction = Directionality.of(context);
          return FadeTransition(
            opacity: animation.drive(_fade),
            child: SlideTransition(
              textDirection: fromStart
                  ? (direction == TextDirection.ltr
                        ? TextDirection.rtl
                        : TextDirection.ltr)
                  : direction,
              position: animation.drive(_slide),
              child: child,
            ),
          );
        },
      );
}
