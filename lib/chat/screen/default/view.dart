import 'package:cortex/sheet.dart';
import 'package:cortex/main.dart' show mainScreenKey;
import 'package:cortex/brand/look.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/glass.dart';
import '../appbar/premium.dart';
import 'package:cortex/design.dart';
// lib/chat/screen/default/view.dart

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/library/providers/catalog.dart';
import 'package:cortex/library/providers/local.dart';
import 'package:cortex/chat/services/select.dart';
import 'package:cortex/chat/services/generation.dart';
import 'package:cortex/server/credits.dart';
import 'package:cortex/server/subscription.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/navigation.dart';
import 'package:cortex/login/upgrade.dart';
import 'package:cortex/app.dart';
import 'package:cortex/funds/funds.dart';
import '../widgets/offline_setup.dart';

part 'view/suggestions.dart';
part 'view/greetings.dart';
part 'view/layout.dart';

class ChatEmptyState extends StatefulWidget {
  final double bottomPadding;

  const ChatEmptyState({super.key, this.bottomPadding = 0});

  @override
  State<ChatEmptyState> createState() => _ChatEmptyStateState();
}

class _ChatEmptyStateState extends State<ChatEmptyState>
    with TickerProviderStateMixin {
  // 1. Breathing Animation (Continuous)
  late AnimationController _breathingController;
  late Animation<double> _breathingScaleAnimation;

  // 2. Entrance Animation (On Load)
  late AnimationController _entranceController;

  // 2.5 Timed sequence (description <-> buttons)
  late final AnimationController _swapController;
  int _sequenceToken = 0;

  // 2.6 Bounce Animation (Cortex Icon Tap)
  late AnimationController _bounceController;
  late Animation<double> _bounceAnimation;

  // 3. Mode Transition Animation (Standard <-> Flux)
  late AnimationController _modeController;
  late Animation<double> _modeAnimation;

  // State tracking to trigger animations
  bool? _wasFluxMode;
  int _subtitleIndex = 0;
  bool _offlinePromptShown = false;

  @override
  void initState() {
    super.initState();

    // --- Breathing Setup ---
    _breathingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _breathingScaleAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(
        parent: _breathingController,
        curve: Curves.easeInOutQuad,
      ),
    );

    // --- Entrance Setup ---
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _entranceController.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) mainScreenKey.currentState?.greetingReady();
      });
    });

    _swapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );

    // --- Bounce Setup (for Cortex icon tap) ---
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _bounceAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.85), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(
      parent: _bounceController,
      curve: Curves.easeInOut,
    ));

    // --- Mode Transition Setup ---
    _modeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _modeAnimation = CurvedAnimation(
      parent: _modeController,
      curve: Curves.easeInOutCubic,
    );

    _subtitleIndex = math.Random().nextInt(1000);
  }

  bool _isVisible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final reduced = MediaQuery.disableAnimationsOf(context);
    if (!StartupVisibility.coveredOf(context) && _entranceController.isDismissed) {
      if (reduced) {
        _entranceController.value = 1;
      } else {
        _entranceController.forward();
        _startStandardDefaultSequence();
      }
    }
    if (reduced) {
      _breathingController.stop();
      _sequenceTimer?.cancel();
    } else if (!_breathingController.isAnimating) {
      _breathingController.repeat(reverse: true);
    }

    // TickerMode Visibility Handling
    final bool isAnimationEnabled = TickerMode.valuesOf(context).enabled;
    if (_isVisible != isAnimationEnabled) {
      _isVisible = isAnimationEnabled;
      if (!isAnimationEnabled) {
        // Stop async sequence loop when hidden
        _sequenceToken++;
      } else {
        // Resume sequence when visible
        _startStandardDefaultSequence();
      }
    }

    // Flux Mode State Handling
    final isFlux = context.read<ChatSessionProvider>().isFluxMode;

    // Initialize state on first run
    if (_wasFluxMode == null) {
      _wasFluxMode = isFlux;
      if (isFlux) {
        _modeController.value = 1.0;
        _sequenceToken++;
      }
      return;
    }

    if (!_offlinePromptShown) {
      _offlinePromptShown = true;
      final internet = context.read<InternetProvider>();
      if (!internet.isConnected) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showOfflinePrompt(context);
        });
      }
    }

    // Handle subsequent mode changes
    if (_wasFluxMode != isFlux) {
      _wasFluxMode = isFlux;
      if (isFlux) {
        _sequenceToken++; // Cancel text cycle
        _modeController.forward();
      } else {
        _modeController.reverse();
        _startStandardDefaultSequence();
      }
    }
  }

  Timer? _sequenceTimer;

  void _startStandardDefaultSequence([bool? startingWithButtonsOverride]) {
    _sequenceTimer?.cancel();
    final int token = ++_sequenceToken;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _sequenceToken != token) return;
      setState(() {});
    });

    final bool startWithButtons =
        startingWithButtonsOverride ?? (_swapController.value > 0.5);

    void tick() {
      if (!mounted || _sequenceToken != token) {
        _sequenceTimer?.cancel();
        _sequenceTimer = null;
        return;
      }
      final isTextMode = _swapController.value <= 0.5;
      if (isTextMode) {
        _swapController.forward(from: 0.0).catchError((_) {});
        _sequenceTimer = Timer(const Duration(seconds: 8), tick);
      } else {
        _swapController.reverse(from: 1.0).catchError((_) {});
        _sequenceTimer = Timer(const Duration(seconds: 4), tick);
      }
    }

    if (startWithButtons) {
      _sequenceTimer = Timer(const Duration(seconds: 8), tick);
    } else {
      _sequenceTimer = Timer(const Duration(seconds: 4), tick);
    }
  }

  void _handleIconTap() {
    CortexHaptics.lightImpact();

    // 1. Play bounce animation
    _bounceController.forward(from: 0.0);

    bool targetAsButtons;
    // 2. Toggle current mode (let animation complete naturally)
    if (_swapController.value > 0.5) {
      // Currently showing buttons -> switch to text
      _swapController.reverse();
      targetAsButtons = false;
    } else {
      // Currently showing text -> switch to buttons
      _swapController.forward();
      targetAsButtons = true;
    }

    // 3. Restart the timer loop for the new mode
    _startStandardDefaultSequence(targetAsButtons);
  }

  @override
  void dispose() {
    _sequenceTimer?.cancel();
    _breathingController.dispose();
    _entranceController.dispose();
    _swapController.dispose();
    _bounceController.dispose();

    _modeController.dispose();
    super.dispose();
  }

  // --- Animation Helper for Initial Entrance ---
  Widget _buildEntranceItem({
    required Widget child,
    required double startTime,
    required double endTime,
  }) {
    final Animation<double> fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: Interval(startTime, endTime, curve: Curves.easeOut),
      ),
    );

    final Animation<Offset> slide = Tween<Offset>(
      begin: const Offset(0.0, -0.5),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: Interval(startTime, endTime, curve: Curves.easeOutCubic),
      ),
    );

    return FadeTransition(
      opacity: fade,
      child: SlideTransition(
        position: slide,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _layoutBuild(context);
}
