import 'package:flutter/material.dart';

/// Keep the outgoing list alive until it is invisible. The session resets
/// only at zero opacity, so the same ScrollController never has two lists.
class ChatFade extends StatefulWidget {
  const ChatFade({super.key, required this.child});
  final Widget child;

  @override
  State<ChatFade> createState() => ChatFadeState();
}

class ChatFadeState extends State<ChatFade> with SingleTickerProviderStateMixin {
  late final _opacity = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 260),
    reverseDuration: const Duration(milliseconds: 180),
  );
  bool _changing = false;

  Future<void> replace(VoidCallback swap) async {
    if (_changing) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      swap();
      return;
    }
    setState(() => _changing = true);
    try {
      await _opacity.reverse().orCancel;
      if (mounted && ModalRoute.isCurrentOf(context) != false) swap();
      // startNewConversation commits in a post-frame callback.
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) await _opacity.forward().orCancel;
    } on TickerCanceled {
      // Navigation disposed the screen.
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: _changing,
    child: FadeTransition(
      opacity: _opacity.drive(CurveTween(curve: Curves.easeInOut)),
      child: widget.child,
    ),
  );
}
