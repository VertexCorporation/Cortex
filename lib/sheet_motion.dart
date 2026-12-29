import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Full-screen sheet with independent foreground and backdrop transitions.
class WelcomeRoute extends PopupRoute<void> {
  WelcomeRoute(this.builder, {this.compact = false})
    : super(settings: const RouteSettings(name: '/welcome'));
  final WidgetBuilder builder;
  final bool compact;
  final noticeAnchor = GlobalKey(debugLabel: 'welcome sheet');
  bool locked = false;
  bool arriving = true;
  @override
  TickerFuture didPush() {
    final result = super.didPush();
    result.whenCompleteOrCancel(() {
      arriving = false;
    });
    return result;
  }

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: compact ? 180 : 390);
  @override
  Color? get barrierColor => compact ? Colors.black38 : null;
  @override
  bool get barrierDismissible => compact;
  @override
  String? get barrierLabel => compact ? MaterialLocalizations.of(navigator!.context).modalBarrierDismissLabel : null;
  @override
  Duration get transitionDuration =>
      Duration(milliseconds: compact ? 200 : 320);
  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(context);

  void drag(double dy, double height) {
    if (height <= 0 ||
        locked ||
        !isCurrent ||
        popGestureInProgress ||
        controller!.isAnimating) {
      return;
    }
    controller!.value = (controller!.value - dy / height).clamp(.001, 1.0);
  }

  void settle([double velocity = 0]) {
    if (!isCurrent || popGestureInProgress || controller!.isAnimating) return;
    if (!locked &&
        (velocity > 700 || (velocity > -500 && controller!.value < .70))) {
      navigator!.pop();
    } else {
      controller!.animateTo(1, curve: Curves.easeOutCubic);
    }
  }
}

/// Drive only the top route. The first page belongs to the main shell.
/// Native Flutter bottom sheets still own their vertical drag physics on both OSes.
class SheetBackObserver extends NavigatorObserver with WidgetsBindingObserver {
  ModalRoute<dynamic>? _top;
  ModalRoute<dynamic>? _active;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    _top = topRoute is ModalRoute ? topRoute : null;
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    final route = _top;
    if (route == null ||
        !route.isCurrent ||
        backEvent.isButtonEvent ||
        !route.popGestureEnabled ||
        route.popGestureInProgress) {
      return false;
    }
    if (route is PageRoute) {
      if (route.isFirst || route.popDisposition != RoutePopDisposition.pop) {
        return false;
      }
    } else if (route is ModalBottomSheetRoute) {
      if (!route.isDismissible || !route.enableDrag) return false;
    } else if (route is RawDialogRoute) {
      if (!route.barrierDismissible) return false;
    } else if (route is! WelcomeRoute || route.locked) {
      return false;
    }
    _active = route;
    route.handleStartBackGesture(progress: 1);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    final route = _active;
    if (route == null || !route.isCurrent) return;
    // Standard sheets apply an extra ease-out curve to their route value.
    final p = backEvent.progress.clamp(0.0, 1.0);
    if (route is PageRoute) {
      // Keep the route alive even at the end of a reversible swipe.
      route.handleUpdateBackGestureProgress(progress: (1 - p).clamp(.001, 1.0));
      return;
    }
    route.handleUpdateBackGestureProgress(
      progress: route is WelcomeRoute || route is RawDialogRoute
          ? 1 - .92 * p
          : 1 - Curves.easeOut.transform(p) * .9,
    );
  }

  @override
  void handleCancelBackGesture() {
    final route = _active;
    _active = null;
    if (route == null) return;
    if (route.navigator != null) {
      route.handleCancelBackGesture();
    } else if (navigator?.userGestureInProgress == true) {
      navigator!.didStopUserGesture();
    }
  }

  @override
  void handleCommitBackGesture() {
    final route = _active;
    if (route == null) return;
    if (!route.isCurrent || route.popDisposition != RoutePopDisposition.pop) {
      handleCancelBackGesture();
      return;
    }
    _active = null;
    // Reverse from the last preview frame, without restarting at full height.
    final nav = route.navigator!;
    nav.pop();
    if (route is PageRoute && !route.animation!.isDismissed) {
      // Keep both pages on the interactive transition until the slide ends.
      // Stopping the gesture at release would switch to the button fade.
      route.completed.then((_) {
        if (nav.mounted) nav.didStopUserGesture();
      });
    } else {
      nav.didStopUserGesture();
    }
  }
}

/// iOS popup routes have no Cupertino page edge recognizer. Keep vertical
/// sheet drags intact and only start at the leading screen edge.
class EdgeBack extends StatefulWidget {
  const EdgeBack({super.key, required this.child});
  final Widget child;
  @override
  State<EdgeBack> createState() => _EdgeBackState();
}

class _EdgeBackState extends State<EdgeBack> {
  ModalRoute<dynamic>? _route;
  double _distance = 0;
  double _sign = 1;
  void _finish([double? speed]) {
    final route = _route;
    _route = null;
    if (route == null || route.navigator == null) return;
    if (speed != null && route.isCurrent && route.popDisposition == RoutePopDisposition.pop &&
        (speed > 700 || (speed > -500 && _distance > .35))) {
      route.handleCommitBackGesture();
    } else {
      route.handleCancelBackGesture();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform != TargetPlatform.iOS) return widget.child;
    final width = MediaQuery.sizeOf(context).width;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onHorizontalDragStart: (details) {
        final x = details.globalPosition.dx;
        if ((rtl ? width - x : x) > 44) return;
        final route = ModalRoute.of(context);
        if (route == null || !route.isCurrent || !route.barrierDismissible ||
            !route.popGestureEnabled || route.popGestureInProgress ||
            (route is ModalBottomSheetRoute && !route.enableDrag)) return;
        _sign = rtl ? -1 : 1;
        _route = route;
        _distance = 0;
        route.handleStartBackGesture(progress: 1);
      },
      onHorizontalDragUpdate: (details) {
        if (_route == null) return;
        _distance = (_distance + _sign * details.delta.dx / width).clamp(0.0, 1.0);
        _route!.handleUpdateBackGestureProgress(progress: 1 - .97 * _distance);
      },
      onHorizontalDragEnd: (details) => _finish(_sign * details.velocity.pixelsPerSecond.dx),
      onHorizontalDragCancel: () => _finish(),
      child: widget.child,
    );
  }
}
