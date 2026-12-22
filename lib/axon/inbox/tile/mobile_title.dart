import 'package:cortex/overflow.dart';
import 'package:cortex/brand/icon.dart';
import 'package:flutter/material.dart';

class AxonMobileTitle extends StatelessWidget {
  const AxonMobileTitle({
    super.key,
    required this.title,
    required this.starred,
    required this.active,
    required this.color,
  });

  final String title;
  final bool starred;
  final bool active;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (starred) ...[
          VertexIcon(
            Icons.push_pin,
            size: 18,
            color: color.withValues(alpha: 0.8),
          ),
          const SizedBox(width: 7),
        ],
        Expanded(
          child: AnimatedChatTitle(
            title: title,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class AnimatedChatTitle extends StatelessWidget {
  const AnimatedChatTitle({
    super.key,
    required this.title,
    required this.style,
  });
  final String title;
  final TextStyle style;
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250),
    layoutBuilder: (current, old) => Stack(
      alignment: AlignmentDirectional.centerStart,
      children: [...old, ?current],
    ),
    transitionBuilder: (child, a) => AnimatedBuilder(
      animation: a,
      child: child,
      builder: (_, c) => FractionalTranslation(
        translation: Offset(
          a.status == AnimationStatus.reverse ? -.22 * (1 - a.value) : 0,
          0,
        ),
        child: Opacity(opacity: a.value, child: c),
      ),
    ),
    child: OverflowText(key: ValueKey(title), text: title, style: style),
  );
}
