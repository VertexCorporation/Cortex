part of '../briefing.dart';

extension _BriefingOverlayStateDecisions on _BriefingOverlayState {
  _BriefingResolution? _resolveBriefing(AppLocalizations loc) {
    if (!widget.isUserStateReady) return null;

    final credits = widget.availableCredits;

    // At or below the debt floor nothing is sendable at all: the exhausted
    // briefing preempts every other consideration in both chat modes.
    if (credits != null && credits <= widget.debtFloor) {
      return _exhaustedBriefing(loc);
    }

    if (widget.isDynamicChat) {
      // Zero or negative but above the floor: Dynamic Chat stays open, the
      // server caps the lanes, and the tier decides the wording.
      if (credits != null && credits < 1) {
        return _decliningBriefing(loc);
      }
      if (widget.limitReached) {
        return _BriefingResolution(
            _BriefingKind.chatLengthLimit, loc.chatLengthLimitExceeded);
      }
      return null;
    }

    if (widget.isVideoModel && widget.userTier != SubscriptionTier.ultra) {
      return _BriefingResolution(
          _BriefingKind.videoPremium, loc.videoPremiumWarning);
    }
    if (_isPremiumUpgradeMessage) {
      return _BriefingResolution(
          _BriefingKind.premiumTrial, loc.premiumTrialExhaustedMessage);
    }
    if (widget.inappropriate) {
      return _BriefingResolution(
          _BriefingKind.inappropriate, loc.inappropriateContentDetected);
    }
    if (widget.limitReached) {
      return _BriefingResolution(
          _BriefingKind.chatLengthLimit, loc.chatLengthLimitExceeded);
    }
    if (!widget.isStorageSufficient) {
      return _BriefingResolution(
          _BriefingKind.storage, loc.notEnoughStorage);
    }
    if (widget.modelMissing) {
      return _BriefingResolution(
          _BriefingKind.modelMissing, loc.offlineModelNotInstalled);
    }
    if (widget.isFalOffline) {
      return _BriefingResolution(
          _BriefingKind.falOffline, loc.falOfflineMessage);
    }

    // Same credit bands as Dynamic Chat for manual models.
    if (credits != null && credits < 1) {
      return _decliningBriefing(loc);
    }
    if (credits != null && _requiredCredits() > credits) {
      return _BriefingResolution(
          _BriefingKind.usageLimitReached, loc.reachedLimit);
    }
    return null;
  }

  /// Full exhaustion: nothing is sendable until renewal. Ultra has no higher
  /// plan to sell, so its copy carries no upgrade nudge.
  _BriefingResolution _exhaustedBriefing(AppLocalizations loc) {
    final renewal = formatRenewalRemainingLocalized(
        widget.renewalAt.difference(DateTime.now()), loc);
    if (widget.userTier == SubscriptionTier.ultra) {
      return _BriefingResolution(_BriefingKind.ultraExhausted,
          loc.creditWarningUltraExhaustedMessage(renewal));
    }
    return _BriefingResolution(_BriefingKind.exhausted,
        loc.creditWarningExhaustedMessage(renewal));
  }

  /// Below zero but above the debt floor: intelligence is degraded but the
  /// conversation continues. Free, Plus and Pro see an upgrade nudge, Ultra
  /// gets the plain low-usage warning.
  _BriefingResolution _decliningBriefing(AppLocalizations loc) {
    final renewal = formatRenewalRemainingLocalized(
        widget.renewalAt.difference(DateTime.now()), loc);
    switch (widget.userTier) {
      case SubscriptionTier.free:
        return _BriefingResolution(_BriefingKind.freeDeclining,
            loc.creditWarningFreeDecliningMessage(renewal));
      case SubscriptionTier.plus:
      case SubscriptionTier.pro:
        return _BriefingResolution(_BriefingKind.paidUpgrade,
            loc.creditWarningPaidUpgradeMessage(renewal));
      case SubscriptionTier.ultra:
        return _BriefingResolution(
            _BriefingKind.ultraLow, loc.creditWarningUltraMessage(renewal));
    }
  }

  /// Whether a resolved briefing [kind] is currently hidden by a dismissal.
  /// Credit kinds sit out the app-session-wide two-hour window owned by the
  /// credit engine — no rebuild, input focus, chat switch or countdown tick
  /// can bypass it; every other kind keeps the widget-local
  /// hide-until-the-condition-changes behavior. Identity is the logical
  /// kind, never the rendered message, so the ticking countdown text cannot
  /// dodge a dismissal.
  bool _isSuppressed(_BriefingKind kind) {
    if (_creditBriefingKinds.contains(kind)) {
      return CreditsManager.instance.isCreditBriefingSuppressed(kind.name);
    }
    return kind == _dismissedKind;
  }

  void _evaluateAndAnimate() {
    if (!mounted) return;
    if (!widget.isUserStateReady) {
      _syncCountdownTimer(null);
      if (_currentMessageText != null || _currentKind != null) {
        _updateView(() {
          _currentMessageText = null;
          _currentKind = null;
        });
      }
      if (_slideController.value > 0.0) {
        _slideController.reverse().then((_) {
          if (mounted) _reportVisibleHeight();
        });
      } else {
        _scheduleVisibleHeightReport(0.0);
      }
      return;
    }

    final loc = AppLocalizations.of(context)!;
    final next = _resolveBriefing(loc);

    // Report the observed balance to the credit engine, which owns the
    // briefing cooldowns: only a *known healthy* balance clears dismissal
    // records there. A transient snapshot gap (unknown balance), a loading
    // state or a chat that resolves no briefing never does — this widget no
    // longer mutates any dismissal state itself.
    CreditsManager.instance.observeCreditBriefingState(
      credits: widget.availableCredits,
      debtFloor: widget.debtFloor,
    );

    // A dismissed briefing stays hidden: credit kinds sit out the
    // app-session-wide two-hour cooldown — input focus, rebuilds, chat
    // switches and countdown ticks re-run this evaluation but never bypass
    // it — while every other kind waits until its underlying state resolves
    // to something else. The ticking countdown text never resurrects either.
    if (next != null && _isSuppressed(next.kind)) {
      _syncCountdownTimer(null);
      if (_currentMessageText != null || _currentKind != null) {
        _updateView(() {
          _currentMessageText = null;
          _currentKind = null;
        });
      }
      if (_slideController.value > 0.0) {
        _slideController.reverse().then((_) {
          if (mounted) _reportVisibleHeight();
        });
      } else if (_measuredPanelHeight != 0.0) {
        _scheduleVisibleHeightReport(0.0);
      }
      return;
    }
    _dismissedKind = null;

    // Keep the visible countdown ticking while a credit briefing is shown.
    _syncCountdownTimer(next?.kind);

    // Same kind already on screen: refresh only the countdown text, never
    // replay the slide/fade — a minute tick is not a new briefing.
    if (next != null &&
        next.kind == _currentKind &&
        _slideController.value > 0.0) {
      if (next.text != _currentMessageText) {
        _updateView(() => _currentMessageText = next.text);
        _measurePanelHeightAndReport();
      }
      return;
    }

    // Nothing to show and nothing on screen: no transition needed.
    if (next == null && _currentKind == null) {
      return;
    }

    final bool isShowingMessage = _slideController.value > 0.0;
    final bool hasNewMessage = next?.text.trim().isNotEmpty == true;

    if (isShowingMessage) {
      _slideController.reverse().then((_) {
        if (!mounted) return;

        if (hasNewMessage) {
          _updateView(() {
            _currentMessageText = next!.text;
            _currentKind = next.kind;
          });
          _slideController.forward(from: 0.0);
        } else {
          _updateView(() {
            _currentMessageText = null;
            _currentKind = null;
          });
        }
        _measurePanelHeightAndReport();
      });
    } else if (hasNewMessage) {
      _updateView(() {
        _currentMessageText = next!.text;
        _currentKind = next.kind;
      });
      _slideController.forward(from: 0.0);
      _measurePanelHeightAndReport();
    } else {
      _updateView(() {
        _currentMessageText = null;
        _currentKind = null;
      });
      _measurePanelHeightAndReport();
    }
  }
}
