import 'package:cortex/design.dart';
// lib/chat/screen/selected/widgets/input/panels/briefing.dart

import 'dart:async';

import 'package:cortex/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/server/subscription.dart';
import 'package:cortex/server/credits.dart';
import '../../../../../../theme.dart';

part 'briefing/panel.dart';
part 'briefing/decisions.dart';

/// The logical identity of a briefing. Dismissal is tracked per kind, not
/// per rendered string: a ticking `{renewalTime}` countdown changes the text
/// but never the kind, so a dismissed briefing stays dead while its state
/// holds, while crossing into another band surfaces the new briefing.
/// Dismissed credit briefings additionally sit out a two-hour,
/// app-session-wide cooldown owned by the credit engine
/// (`CreditsManager.dismissCreditBriefing`), which survives every widget
/// lifecycle.
enum _BriefingKind {
  freeDeclining,
  paidUpgrade,
  ultraLow,
  exhausted,
  ultraExhausted,
  usageLimitReached,
  chatLengthLimit,
  videoPremium,
  premiumTrial,
  inappropriate,
  storage,
  modelMissing,
  falOffline,
}

class _BriefingResolution {
  const _BriefingResolution(this.kind, this.text);

  final _BriefingKind kind;
  final String text;
}

/// The credit briefings: the five kinds that render the live
/// `{renewalTime}` countdown. Dismissing one of them starts the
/// app-session-wide cooldown in `CreditsManager`; they also decide whether
/// the countdown timer runs.
const Set<_BriefingKind> _creditBriefingKinds = {
  _BriefingKind.freeDeclining,
  _BriefingKind.paidUpgrade,
  _BriefingKind.ultraLow,
  _BriefingKind.exhausted,
  _BriefingKind.ultraExhausted,
};

class BriefingOverlay extends StatefulWidget {
  final int? availableCredits;

  /// Server-published debt floor for the user's tier (`creditLimits.debtFloor`
  /// on the user doc, cached by `CreditsManager`). At or below it nothing is
  /// sendable; between it and zero only degraded Dynamic Chat remains.
  final int debtFloor;

  /// Instant of the next daily credit renewal, from
  /// `CreditsManager.nextDailyRenewal` (mirrors the server's cron). Rendered
  /// as the human-readable `{renewalTime}` countdown in credit briefings.
  final DateTime renewalAt;
  final bool photoSelected;
  final bool isOfflineModel;
  final bool modelMissing;
  final bool inappropriate;
  final bool limitReached;
  final bool isStorageSufficient;
  final bool isPremiumModel;
  final bool isSubscribed;
  final bool isDynamicChat;
  final bool isSearchEnabled;
  final bool isFalOffline;
  final bool isUserStateReady;
  final String? conversationId;

  final ValueChanged<double>? onVisibleHeightChanged;

  /// Fires when the user taps a briefing that carries conversion intent —
  /// the premium/credit kinds. Production wires this to the shared
  /// conversion funnel (`openNextSubscriptionStep` in `funds/routing.dart`)
  /// so every premium briefing routes through one ladder: anonymous users
  /// open the account-upgrade flow, and each tier lands on its next plan.
  /// The panel itself never navigates, which keeps widget tests pure;
  /// `null` keeps the tap dismiss-only.
  final VoidCallback? onPremiumTap;
  final VoidCallback? onVideoUpgrade;

  final bool isVideoModel;
  final SubscriptionTier userTier;

  const BriefingOverlay({
    super.key,
    required this.availableCredits,
    required this.debtFloor,
    required this.renewalAt,
    required this.photoSelected,
    required this.isOfflineModel,
    required this.modelMissing,
    required this.inappropriate,
    required this.limitReached,
    required this.isStorageSufficient,
    required this.isPremiumModel,
    required this.isVideoModel,
    required this.isSubscribed,
    required this.userTier,
    required this.isDynamicChat,
    required this.isSearchEnabled,
    required this.isFalOffline,
    required this.isUserStateReady,
    required this.conversationId,
    this.onVisibleHeightChanged,
    this.onPremiumTap,
    this.onVideoUpgrade,
  });

  // Credit briefing dismissal cooldowns live in `CreditsManager` (the
  // engine owns the app-session-wide records); the tests drive them
  // through its debug hooks directly.

  @override
  State<BriefingOverlay> createState() => _BriefingOverlayState();
}

class _BriefingOverlayState extends State<BriefingOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _slideController;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  String? _currentMessageText;
  _BriefingKind? _currentKind;

  /// The non-credit kind the user dismissed (tap or downward swipe). It
  /// stays hidden across rebuilds and conversation switches until the
  /// underlying state resolves to a different kind. Credit briefings sit
  /// out the app-session-wide cooldown in `CreditsManager` instead: they
  /// become eligible again two hours after dismissal.
  _BriefingKind? _dismissedKind;

  /// Refreshes the visible `{renewalTime}` countdown without replaying the
  /// slide/fade. Runs only while a credit briefing is on screen; stopped
  /// as soon as it is dismissed, so a cooling briefing has no timer left
  /// that could pop it back open.
  Timer? _countdownTimer;

  final GlobalKey _panelKey = GlobalKey();
  double _measuredPanelHeight = 0.0;
  double _lastReportedVisibleHeight = -1.0;
  double? _pendingVisibleHeight;
  bool _isVisibleHeightReportQueued = false;

  static const Duration _animationDuration = Duration(milliseconds: 300);

  bool get _isPremiumUpgradeMessage {
    if (widget.isDynamicChat) return false;
    if (widget.isSubscribed || !widget.isPremiumModel) return false;
    // Free user using a premium model requires at least 10 credits
    return (widget.availableCredits ?? 0) < 10;
  }

  @override
  void initState() {
    super.initState();

    _slideController =
        AnimationController(vsync: this, duration: _animationDuration);

    final curvedAnimation =
        CurvedAnimation(parent: _slideController, curve: Curves.easeOut);

    _slideAnimation = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
        .animate(curvedAnimation);

    _fadeAnimation =
        Tween<double>(begin: 0.0, end: 1.0).animate(curvedAnimation);

    _slideController.addListener(_reportVisibleHeightThrottled);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _evaluateAndAnimate();
        _measurePanelHeightAndReport();
      }
    });
  }

  @override
  void didUpdateWidget(covariant BriefingOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.conversationId != oldWidget.conversationId) {
      // Force re-evaluation and replay animation for new chats. Dismissed
      // messages stay dismissed: the state that produced them did not change.
      _currentMessageText = null;
      _currentKind = null;
      _slideController.value = 0.0;
    }
    _evaluateAndAnimate();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measurePanelHeightAndReport();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _slideController.removeListener(_reportVisibleHeightThrottled);
    _slideController.dispose();
    super.dispose();
  }

  void _syncCountdownTimer(_BriefingKind? kind) {
    final needed = kind != null && _creditBriefingKinds.contains(kind);
    if (needed) {
      _countdownTimer ??= Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) _evaluateAndAnimate();
      });
    } else {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    }
  }

  void _handlePanEnd(DragEndDetails details) {
    final double velocity = details.primaryVelocity ?? 0.0;
    if (velocity > 0.0) {
      // Fling down: dismiss, wherever the drag left the panel.
      _handleDismiss();
    } else if (velocity < 0.0) {
      _slideController.forward();
    } else if (_slideController.value < 0.5) {
      // Released below the halfway point: treat it as a dismissal.
      _handleDismiss();
    } else if (!_slideController.isCompleted) {
      _slideController.forward();
    }
  }

  /// The briefings that carry conversion intent (plan/credit upsells).
  /// Tapping one of them routes through the shared premium funnel (see
  /// [BriefingOverlay.onPremiumTap]); every other kind keeps the classic
  /// dismiss-only tap.
  static bool _isPremiumKind(_BriefingKind? kind) => switch (kind) {
        _BriefingKind.videoPremium ||
        _BriefingKind.premiumTrial ||
        _BriefingKind.usageLimitReached ||
        _BriefingKind.freeDeclining ||
        _BriefingKind.paidUpgrade ||
        _BriefingKind.ultraLow ||
        _BriefingKind.exhausted ||
        _BriefingKind.ultraExhausted =>
          true,
        _ => false,
      };

  void _handleTap() {
    if (_isPremiumKind(_currentKind)) {
      final action = _currentKind == _BriefingKind.videoPremium
          ? widget.onVideoUpgrade ?? widget.onPremiumTap
          : widget.onPremiumTap;
      action?.call();
    }
    // Navigation (when routed) and dismissal are not mutually exclusive:
    // the briefing leaves the screen either way, exactly as before.
    _handleDismiss();
  }

  void _handleDismiss() {
    if (_slideController.isDismissed) return;
    final kind = _currentKind;
    // Remember the dismissal, keyed to the logical kind so the ticking
    // countdown text never counts as a change. Credit briefings enter the
    // app-session-wide two-hour cooldown owned by the credit engine, which
    // survives every chat switch and overlay remount; every other kind
    // keeps the widget-local hide-until-the-condition-changes behavior.
    if (kind != null && _creditBriefingKinds.contains(kind)) {
      CreditsManager.instance.dismissCreditBriefing(kind.name);
    } else {
      _dismissedKind = kind;
    }
    // The panel is leaving the screen: its countdown timer goes with it.
    _syncCountdownTimer(null);
    _slideController.reverse().then((_) {
      if (!mounted) return;
      setState(() {});
      _reportVisibleHeight();
    });
  }

  void _measurePanelHeightAndReport() {
    final RenderBox? box =
        _panelKey.currentContext?.findRenderObject() as RenderBox?;
    final newHeight = box?.size.height ?? 0.0;
    if (newHeight != _measuredPanelHeight) {
      _measuredPanelHeight = newHeight;
    }
    _reportVisibleHeight();
  }

  void _reportVisibleHeightThrottled() {
    _reportVisibleHeight();
  }

  void _reportVisibleHeight() {
    if (!mounted) return;
    final double base = _measuredPanelHeight;
    final double slideT = _slideController.value.clamp(0.0, 1.0);
    double visible = base * slideT;

    if (visible < 0.5) visible = 0.0;
    _scheduleVisibleHeightReport(visible);
  }

  void _scheduleVisibleHeightReport(double visible) {
    if (!mounted) return;
    if (_lastReportedVisibleHeight == visible &&
        _pendingVisibleHeight == null) {
      return;
    }

    _pendingVisibleHeight = visible;
    if (_isVisibleHeightReportQueued) return;
    _isVisibleHeightReportQueued = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isVisibleHeightReportQueued = false;
      if (!mounted) return;

      final double? pending = _pendingVisibleHeight;
      _pendingVisibleHeight = null;
      if (pending == null || pending == _lastReportedVisibleHeight) return;

      _lastReportedVisibleHeight = pending;
      widget.onVisibleHeightChanged?.call(pending);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isUserStateReady) {
      _scheduleVisibleHeightReport(0.0);
      return const SizedBox.shrink();
    }

    if (_currentMessageText == null ||
        _currentMessageText!.trim().isEmpty ||
        (_currentMessageText != null && _slideController.isDismissed)) {
      if (_measuredPanelHeight != 0 && _slideController.isDismissed) {
        _scheduleVisibleHeightReport(0.0);
      }
      if (_slideController.isDismissed) return const SizedBox.shrink();
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: GestureDetector(
          onVerticalDragUpdate: (details) {
            if (details.primaryDelta! > 0) {
              if (_measuredPanelHeight <= 0) return;
              final double nextValue = (_slideController.value -
                      (details.primaryDelta! / _measuredPanelHeight))
                  .clamp(0.0, 1.0);
              _slideController.value = nextValue;
            }
          },
          onVerticalDragEnd: _handlePanEnd,
          onTap: _handleTap,
          child: Builder(builder: (context) {
            final bool usesPremiumUpgradeVisuals = _isPremiumUpgradeMessage;
            final bool isPremiumMessage = _isPremiumKind(_currentKind);
            return _BriefingPanelContent(
              key: _panelKey,
              message: _currentMessageText ?? "",
              isPremiumUpgradeMessage: usesPremiumUpgradeVisuals,
              isPremiumStyling: !widget.isSubscribed && isPremiumMessage,
            );
          }),
        ),
      ),
    );
  }

  int _requiredCredits() {
    if (widget.isOfflineModel || widget.isDynamicChat) {
      return 0;
    }

    // Wait, is it Fal.ai? Currently we only know via photoSelected = true?
    // Actually, we don't have the model category here directly, but photoSelected gives a hint.
    // Fal default cut is 100.
    if (widget.photoSelected) {
      return 100;
    }

    int base = 20; // Default for text models (Premium or not)
    if (widget.isSearchEnabled) base += 5;
    return base;
  }

  void _updateView(void Function() change) => setState(change);
}
