import 'dart:ui' show FlutterView;

import 'package:flutter/widgets.dart';

/// Correct the offset in the same layout pass as each shrinking IME frame.
/// Unlike streaming follow, a reader even slightly above the end stays put.
class ChatKeyboardPhysics extends ScrollPhysics {
  const ChatKeyboardPhysics(this.view, {super.parent});

  final FlutterView view;

  @override
  ChatKeyboardPhysics applyTo(ScrollPhysics? ancestor) =>
      ChatKeyboardPhysics(view, parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    if (!isScrolling &&
        view.viewInsets.bottom > 0 &&
        newPosition.viewportDimension < oldPosition.viewportDimension &&
        !oldPosition.outOfRange &&
        oldPosition.extentAfter <= 0.5) {
      return newPosition.maxScrollExtent;
    }
    return super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
  }
}
