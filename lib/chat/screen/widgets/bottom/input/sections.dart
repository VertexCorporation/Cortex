import 'package:cortex/overflow.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/design.dart';
// lib/chat/screen/widgets/bottom/input/sections.dart
//
// Extracted widget sections for InputField - keeps input.dart lean and focused.

import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/chat/services/speech.dart';
import 'package:cortex/chat/services/scroll.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/internet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../../app.dart';
import '../../../../../theme.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import '../../wave.dart';
import 'buttons.dart';
import 'input.dart';

part 'sections/attachments.dart';

// --- Waveform Section ---
class WaveformSection extends StatelessWidget {
  const WaveformSection({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final bool isDesktop = screenWidth >= 800;
    final bool isTablet = screenWidth >= 600;

    final double buttonSize = isDesktop ? 40.0 : (isTablet ? 40.0 : 36.0);
    final double buttonPadding =
        isDesktop ? 16.0 : (isTablet ? screenWidth * 0.02 : 16.0);
    final double rightPadding = buttonPadding + (buttonSize / 2);

    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(12.0, 24.0, rightPadding, 16.0),
      child: const WaveformVisualizer(origin: WaveOrigin.right),
    );
  }
}

// --- Text Field Section ---
class TextFieldSection extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final AppLocalizations localizations;
  final double screenWidth;
  final bool isTablet;
  final VoidCallback onEnterPressed;
  final bool showHintText;

  const TextFieldSection({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.localizations,
    required this.screenWidth,
    required this.isTablet,
    required this.onEnterPressed,
    this.showHintText = true,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = screenWidth >= 800;

    final double fontSize = isDesktop
        ? 16.0
        : (isTablet ? screenWidth * 0.025 : screenWidth * 0.04);
    final double verticalPadding = isDesktop
        ? 14.0
        : (isTablet ? screenWidth * 0.015 : screenWidth * 0.03);
    final double horizontalPadding = isDesktop
        ? 12.0
        : (isTablet ? screenWidth * 0.015 : screenWidth * 0.02);

    // [NEW] Intercept hardware 'Enter' key on desktop to send message directly, while Shift+Enter adds a new line.
    focusNode.onKeyEvent = (FocusNode node, KeyEvent event) {
      if (isDesktop &&
          event is KeyDownEvent &&
          event.logicalKey == LogicalKeyboardKey.enter) {
        if (!HardwareKeyboard.instance.isShiftPressed) {
          // Send message
          onEnterPressed();
          // Consume the key event to prevent TextField from inserting a new line
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    };

    return Padding(
      padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? 8.0 : screenWidth * 0.02),
      child: TextField(
        key: const ValueKey('chat_input_field'),
        focusNode: focusNode,
        cursorColor: AppColors.primaryColor.inverted,
        controller: controller,
        maxLength: 4000,
        maxLines: 1,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.send,
        decoration: InputDecoration(
          filled: false,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(
            vertical: verticalPadding,
            horizontal: horizontalPadding,
          ),
          hintText: showHintText ? localizations.messageHint : '',
          hintStyle: TextStyle(color: Colors.grey[600], fontSize: fontSize),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          counterText: '',
        ),
        style: TextStyle(
          color: AppColors.primaryColor.inverted,
          fontSize: fontSize,
        ),
        onSubmitted: (_) => onEnterPressed(),
      ),
    );
  }
}

// --- Send Button Section ---
class SendButtonSection extends StatelessWidget {
  final double screenWidth;
  final bool isTablet;
  final InputField widget;
  final bool isEnabled;
  final bool isActionPermitted;
  final TextEditingController controller;

  const SendButtonSection({
    super.key,
    required this.screenWidth,
    required this.isTablet,
    required this.widget,
    required this.isEnabled,
    required this.isActionPermitted,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final bool isConnected = context.watch<InternetProvider>().isConnected;
    final inputProvider = context.watch<InputProvider>();
    final speechService = context.watch<SpeechService>();

    bool effectiveEnabled = isEnabled;
    if ((widget.isServerSideModel || widget.isDynamicChatMode) &&
        !isConnected) {
      effectiveEnabled = false;
    }

    VoidCallback? effectiveOnStop;
    if (inputProvider.isVoiceRecording) {
      effectiveOnStop = () async {
        inputProvider.setVoiceRecording(false);
        await speechService.stopListening();
      };
    } else {
      effectiveOnStop = widget.onStop;
    }

    final bool isDesktop = screenWidth >= 800;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        end: isDesktop ? 16.0 : (screenWidth * (isTablet ? 0.02 : 0.04)),
        bottom: isDesktop ? 12.0 : (screenWidth * (isTablet ? 0.015 : 0.025)),
      ),
      child: ActionButtonWidget(
        isEnabled: effectiveEnabled,
        isActionPermitted: isActionPermitted,
        isSending: widget.isSending,
        isRecording: inputProvider.isVoiceRecording,
        isTextEmpty: controller.text.trim().isEmpty,
        onSend: widget.onSend,
        onStop: effectiveOnStop,
        controller: controller,
      ),
    );
  }
}

// --- Sequenced Tools Transition ---
class SequencedToolsTransition extends StatefulWidget {
  final bool isVisible;
  final Widget child;

  const SequencedToolsTransition({
    super.key,
    required this.isVisible,
    required this.child,
  });

  @override
  State<SequencedToolsTransition> createState() =>
      _SequencedToolsTransitionState();
}

class _SequencedToolsTransitionState extends State<SequencedToolsTransition>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacityAnimation;
  late Animation<double> _sizeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _opacityAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
        reverseCurve: const Interval(0.0, 0.4, curve: Curves.easeIn),
      ),
    );

    _sizeAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.4, 1.0, curve: Curves.easeInOutCubic),
        reverseCurve: const Interval(0.4, 1.0, curve: Curves.easeInOutCubic),
      ),
    );

    if (!widget.isVisible) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(SequencedToolsTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible != oldWidget.isVisible) {
      if (widget.isVisible) {
        _controller.reverse();
      } else {
        _controller.forward();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return SizeTransition(
          sizeFactor: _sizeAnimation,
          axis: Axis.vertical,
          alignment: Alignment.bottomCenter,
          child: FadeTransition(
            opacity: _opacityAnimation,
            child: widget.child,
          ),
        );
      },
    );
  }
}
