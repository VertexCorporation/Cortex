import 'package:shimmer/shimmer.dart';
import 'package:cortex/overflow.dart';
import 'package:cortex/brand/icon.dart';
import 'package:flutter/material.dart';

class AxonMobileTitle extends StatelessWidget {
  const AxonMobileTitle({
    super.key,
    required this.title,
    this.generating = false,
    required this.starred,
    this.wasStarred,
    required this.active,
    required this.color,
  });

  final String title;
  final bool generating;
  final bool starred;
  final bool? wasStarred;
  final bool active;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(
            begin: (wasStarred ?? starred) ? 1.0 : 0.0,
            end: starred ? 1.0 : 0.0,
          ),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          curve: Curves.easeInOutCubic,
          builder: (_, t, child) => t == 0
              ? const SizedBox.shrink()
              : SizedBox(
                  width: 25 * t,
                  height: 18,
                  child: OverflowBox(
                    alignment: AlignmentDirectional.centerStart,
                    minWidth: 18,
                    maxWidth: 18,
                    child: Transform.translate(
                      offset: Offset(-8 * (1 - t), 0),
                      child: Opacity(opacity: t, child: child),
                    ),
                  ),
                ),
          child: VertexIcon(
            Icons.push_pin,
            size: 18,
            color: color.withValues(alpha: .8),
          ),
        ),
        Expanded(
          child: AnimatedChatTitle(
            title: title,
            generating: generating,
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
    this.generating = false,
    required this.style,
  });
  final String title;
  final bool generating;
  final TextStyle style;
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final ink = style.color ?? DefaultTextStyle.of(context).style.color ?? Colors.white;
    final text = _title(context);
    return AnimatedSwitcher(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, old) => Stack(
        alignment: AlignmentDirectional.centerStart,
        fit: StackFit.passthrough,
        children: [...old, ?current],
      ),
      child: generating && !reduced
          ? RepaintBoundary(
              key: const ValueKey('reply-shimmer'),
              child: Shimmer.fromColors(
                period: const Duration(milliseconds: 1550),
                direction: Directionality.of(context) == TextDirection.rtl
                    ? ShimmerDirection.rtl : ShimmerDirection.ltr,
                baseColor: ink.withValues(alpha: .48),
                highlightColor: ink,
                child: text,
              ),
            )
          : text,
    );
  }

  Widget _title(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200),
    layoutBuilder: (current, old) => Stack(
      alignment: AlignmentDirectional.centerStart,
      fit: StackFit.passthrough,
      children: [...old, ?current],
    ),
    transitionBuilder: (child, a) => AnimatedBuilder(
      animation: a,
      child: child,
      builder: (_, c) => FractionalTranslation(
        translation: Offset(-.12 * (1 - a.value), 0),
        child: Opacity(opacity: a.value, child: c),
      ),
    ),
    child: OverflowText(key: ValueKey(title), text: title, style: style),
  );
}
