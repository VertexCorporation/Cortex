import 'package:cortex/design.dart';
// lib/stack.dart

import 'package:flutter/material.dart';

class FadeIndexedStack extends StatefulWidget {
  final int index;
  final List<Widget> children;
  final Duration duration;

  const FadeIndexedStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = CortexMotion.crossFade,
  });

  @override
  State<FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<FadeIndexedStack> {
  // Reserve each slot, but defer its providers, subscriptions and layout until
  // first use. Once mounted, keep the subtree (including focus and scroll state).
  final _visited = <int>{};

  @override
  void initState() {
    super.initState();
    _visited.add(widget.index);
  }

  @override
  void didUpdateWidget(FadeIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _visited.removeWhere((index) => index >= widget.children.length);
    _visited.add(widget.index);
  }

  @override
  Widget build(BuildContext context) {
    final idx = widget.index;
    final list = widget.children;
    final media = MediaQuery.of(context);
    final inactive = media.copyWith(viewInsets: EdgeInsets.zero);
    return Stack(
      fit: StackFit.expand,
      children: List<Widget>.generate(list.length, (int i) {
        if (!_visited.contains(i)) return const SizedBox.shrink();
        final isActive = idx == i;
        return IgnorePointer(
          ignoring: !isActive,
          child: AnimatedOpacity(
            curve: CortexMotion.dissolve,
            opacity: isActive ? 1.0 : 0.0,
            duration: media.disableAnimations ? Duration.zero : widget.duration,
            child: TickerMode(
              enabled: isActive,
              // Keep the same element shape while a screen becomes active or
              // inactive. Swapping this MediaQuery wrapper in and out tears
              // down descendants (including inherited-widget dependents and
              // GlobalKey subtrees) on every tab change.
              child: MediaQuery(
                data: isActive ? media : inactive,
                child: list[i],
              ),
            ),
          ),
        );
      }),
    );
  }
}
