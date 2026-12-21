// lib/routes.dart

import 'package:flutter/material.dart';

/// A page route that transitions by fading the new page in.
class FadeRoute<T> extends PageRouteBuilder<T> {
  final Widget page;

  FadeRoute({required this.page})
      : super(
          pageBuilder: (context, animation, secondaryAnimation) => page,
          transitionDuration: const Duration(milliseconds: 100),
          reverseTransitionDuration: const Duration(milliseconds: 100),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: animation,
              child: child,
            );
          },
        );
}

/// Horizontal pages travel one full width from the trailing edge.
/// Both effects use the same route clock so a pop retraces every frame.
class SlideRightRoute<T> extends PageRouteBuilder<T> {
  final Widget page;
  static const _duration = Duration(milliseconds: 250);
  static final _slide = Tween<Offset>(
    begin: const Offset(1, 0),
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic));
  static final _fade = CurveTween(curve: Curves.easeInOut);

  SlideRightRoute({required this.page, bool fromStart = false})
    : super(
        settings: RouteSettings(name: page.runtimeType.toString()),
        pageBuilder: (_, _, _) => page,
        transitionDuration: _duration,
        reverseTransitionDuration: _duration,
        transitionsBuilder: (context, animation, _, child) {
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
