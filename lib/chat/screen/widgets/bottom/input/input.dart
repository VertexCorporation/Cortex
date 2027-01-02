import 'package:cortex/brand/icon.dart';
import 'package:cortex/plugins/catalog.dart';
import 'package:cortex/skills/scope.dart';
import 'package:cortex/skills/sheet.dart';
import 'package:cortex/skills/skills.dart';
import 'package:cortex/arts/video_preview.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:flutter/services.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/design.dart';

import 'dart:async';
import 'dart:ui' show lerpDouble;
import 'dart:io';

import 'package:cortex/app.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/chat/services/speech.dart';

import '../../wave.dart';
import '../../voice_orb.dart';
import 'package:cortex/chat/services/stt_remote.dart';

import 'package:cortex/chat/screen/widgets/bottom/input/buttons.dart';
import 'package:cortex/chat/screen/widgets/bottom/input/service.dart';
import 'package:cortex/server/subscription.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/navigation.dart';
import 'package:cortex/rag/screens/documents.dart';
import 'package:flutter_svg/flutter_svg.dart';

part 'attachments.dart';

part 'rag.dart';

part 'field.dart';

part 'send.dart';

part 'input/composer.dart';
part 'input/layout.dart';

/// The horizontal inset of the composer capsule's border from the edge of
/// the reading band — the exact geometry build() paints for the pill in its
/// two morph states. Shared with the edit-mode banner so the banner hugs
/// the capsule instead of spanning the full bar.
double composerCapsuleInset(double viewportWidth, {required bool expanded}) {
  final double screenWidth = viewportWidth.clamp(
    0.0,
    CortexDesign.readingWidth,
  );
  final double available =
      viewportWidth - 2 * CortexDesign.readingInset(viewportWidth);
  if (available <= 0) return 0;

  final double share;
  if (expanded) {
    share = InputFieldState.expandedCapsuleShare;
  } else {
    final double buttonSize = InputFieldState.buttonSizeFor(screenWidth);
    final double collapsedControlInsets =
        (InputFieldState.edgeGap + buttonSize + InputFieldState.inputGap) +
        (InputFieldState.edgeGap +
            buttonSize * 2 +
            InputFieldState.buttonGap +
            InputFieldState.inputGap);
    final double responsiveFont = screenWidth >= CortexDesign.medium
        ? screenWidth * 0.025
        : screenWidth * 0.04;
    // A livable collapsed field: 1.2em of glyph room plus the field's
    // own horizontal paddings (2x4 content + 2x2 section). A hint that
    // outgrows it clips into the section's fog strip by design.
    final double minCollapsedField = responsiveFont * 1.2 + 12.0;
    // 6.0 = the capsule's 1px border gap plus the section's 2px
    // horizontal padding, per side.
    final double minCollapsedShare =
        (collapsedControlInsets + 6.0 + minCollapsedField) / available;
    // Grow the editable slot only. Keep the three controls unchanged
    // and never make a tablet's idle field wider than the active field.
    final oldWidth = available * (InputFieldState.collapsedCapsuleShare *
        InputFieldState.collapsedCapsuleShrink).clamp(minCollapsedShare, 1.0);
    final fixed = collapsedControlInsets + 6;
    final slot = (oldWidth - fixed).clamp(0.0, available);
    // Keep the compact shell narrower even when the controls reach their
    // minimum size. The editable area grows further when the bubbles detach.
    final maxSlot = (available * .64 - fixed).clamp(0.0, available);
    final width = fixed + (slot * 1.85).clamp(0.0, maxSlot);
    share = (width / available).clamp(0.0, 1.0);
  }
  final inset = available * (1.0 - share) / 2.0;
  // The platform caret snaps to physical pixels. Align the active text origin
  // to a whole logical pixel as well so the first glyph stays clear of it.
  return expanded ? inset.roundToDouble() : inset;
}

class InputField extends StatefulWidget {
  final AppLocalizations localizations;
  final bool isDynamicChatMode;
  final bool isLimitExceeded;
  final TextEditingController controller;
  final FocusNode textFieldFocusNode;
  final Future<void> Function() onSend;
  final Future<void> Function() onApplyEditedMessage;
  final bool isPhotoLoading;
  final bool isSending;
  final bool isPremiumModel;
  final bool isSubscribed;
  final SubscriptionTier userTier;
  final String? originalMessageText;
  final bool isStorageSufficient;
  final int? totalCredits;
  final String? role;
  final bool isServerSideModel;
  final VoidCallback onStop;
  final bool canHandleImage; // Maintained for legacy check logic
  final bool isEditingMode;
  final File?
  preselectedPhoto; // Deprecated but kept for signature compatibility
  final bool modelMissing;
  final VoidCallback onCancelEditing;

  const InputField({
    super.key,
    required this.localizations,
    required this.isDynamicChatMode,
    required this.isLimitExceeded,
    required this.controller,
    required this.textFieldFocusNode,
    required this.onSend,
    required this.onApplyEditedMessage,
    required this.isPhotoLoading,
    required this.isSending,
    required this.isPremiumModel,
    required this.isSubscribed,
    required this.userTier,
    this.originalMessageText,
    required this.isStorageSufficient,
    required this.totalCredits,
    this.role,
    required this.isServerSideModel,
    required this.onStop,
    this.onPhotoSelected, // Deprecated parameter, unused
    required this.canHandleImage,
    this.isEditingMode = false,
    this.preselectedPhoto,
    required this.modelMissing,
    required this.onCancelEditing,
  });

  // Deprecated parameter kept for signature compatibility
  final ValueChanged<File?>? onPhotoSelected;

  @override
  InputFieldState createState() => InputFieldState();
}

class InputFieldState extends State<InputField> with TickerProviderStateMixin implements DraftBackTarget {
  late final _editor = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  bool _enlarged = false;

  void _setEditor(bool open) {
    if (!mounted || _enlarged == open) return;
    final provider = _featureProvider;
    if (open) {
      provider?.draftBack = this;
    } else if (provider?.draftBack == this) {
      provider?.draftBack = null;
    }
    setState(() => _enlarged = open);
    _editor.animateTo(open ? 1 : 0, curve: Curves.easeOutCubic);
  }

  @override
  void previewDraftBack(double progress) {
    if (!mounted || !_enlarged) return;
    _editor.value = 1 - progress.clamp(0.0, 1.0);
  }

  @override
  void finishDraftBack(bool commit) {
    if (!mounted || !_enlarged) return;
    if (commit) {
      _setEditor(false);
    } else {
      _editor.animateTo(1, curve: Curves.easeOutCubic);
    }
  }

  final _textScroll = ScrollController();
  final _plugins = GlobalKey<PluginPickerState>();
  final InputService _inputService = InputService();

  // Reference footprint for calculating the idle field's width.
  static const double collapsedCapsuleShare = 0.68;
  static const double expandedCapsuleShare = 0.67;
  static const double collapsedCapsuleShrink = 0.85;
  // Control gaps, shared by the capsule share math in build() and the
  // row's own layout below.
  static const double edgeGap = 8.0; // control -> capsule interior edge
  static const double buttonGap = 4.0; // mic -> action while both are inside
  static const double inputGap = 14.0; // breathing room around the text field
  static const double inputEdgeGap =
      14.0; // text field -> capsule border (expanded)
  static const double screenEdgeGap = 8.0; // detached bubble -> screen edge
  static const double detachedScreenShare = 0.75;
  static const double expandedButtonGrow = 1.25;

  static double buttonSizeFor(double screenWidth) =>
      (screenWidth * 0.086).clamp(32.0, 38.0);

  // Morphing composer expand/collapse animation
  late AnimationController _expandController;
  late Animation<double> _expandAnimation;

  /// Voice entry shrinks/fades the capsule while Flow/X move outward.
  /// This clock is independent of compact/expanded orb presentation.
  late AnimationController _voiceMorphController;
  late Animation<double> _voiceMorphAnimation;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(RemoteSttService.instance.prepareInput());
      VoiceOrbController.prewarm().ignore();
    });

    // Composer expand/collapse animation (ChatGPT-style morph)
    _expandController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _expandAnimation = CurvedAnimation(
      parent: _expandController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    _voiceMorphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _voiceMorphAnimation = CurvedAnimation(
      parent: _voiceMorphController,
      curve: Curves.easeInOutCubic,
    );

    widget.textFieldFocusNode.addListener(_onFocusChange);

    // PERFORMANCE: Only rebuild when the send button enabled state actually changes,
    // not on every single keystroke. This prevents full widget tree rebuilds during typing.
    bool lastSendEnabled = isSendButtonEnabled;
    bool lastHasTypedContent = widget.controller.text.trim().isNotEmpty;
    String lastText = widget.controller.text;
    widget.controller.addListener(() {
      if (!mounted) return;
      final text = widget.controller.text;
      if (text == '/' && lastText.isEmpty) _openSkills();
      lastText = text;
      final nowEnabled = isSendButtonEnabled;
      final nowHasTypedContent = widget.controller.text.trim().isNotEmpty;
      if (nowEnabled != lastSendEnabled ||
          nowHasTypedContent != lastHasTypedContent) {
        lastSendEnabled = nowEnabled;
        lastHasTypedContent = nowHasTypedContent;
        setState(() {});
      }
    });
  }

  @override
  void didUpdateWidget(covariant InputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_enlarged && (widget.isSending || oldWidget.controller != widget.controller)) {
      _setEditor(false);
    }
    if (oldWidget.textFieldFocusNode != widget.textFieldFocusNode) {
      oldWidget.textFieldFocusNode.removeListener(_onFocusChange);
      widget.textFieldFocusNode.addListener(_onFocusChange);
    }
    if (oldWidget.isSending != widget.isSending ||
        oldWidget.isLimitExceeded != widget.isLimitExceeded ||
        oldWidget.modelMissing != widget.modelMissing ||
        oldWidget.totalCredits != widget.totalCredits ||
        oldWidget.isServerSideModel != widget.isServerSideModel ||
        oldWidget.isDynamicChatMode != widget.isDynamicChatMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    if (_featureProvider?.draftBack == this) _featureProvider?.draftBack = null;
    _editor.dispose();
    _textScroll.dispose();
    _expandController.dispose();
    _voiceMorphController.dispose();
    _speechService?.removeListener(_onSpeechStatusChange);
    _featureProvider?.removeListener(_onFeatureModeChanged);
    widget.textFieldFocusNode.removeListener(_onFocusChange);
    super.dispose();
  }

  SpeechService? _speechService;

  // The composer capsule reacts to the SELECTED FEATURE state too: a feature
  // (image/video/audio/offline/reasoning) keeps the composer visually ACTIVE
  // even with an empty field and no focus. Feature mode can change WITHOUT a
  // route transition (model-change rewrites in ChatView, the offline chip in
  // the + button, post-send clears), so the composer must re-evaluate on the
  // provider's notification itself — never only when a sheet/route rebuild
  // happens to pass by. Without this listener the capsule's expanded state
  // went stale (stuck expanded after a clear, stuck collapsed after a
  // selection made outside the sheet).
  InputProvider? _featureProvider;
  ChatInputMode? _lastFeatureMode;
  Skill? _lastSkill;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newService = context.read<SpeechService>();
    if (_speechService != newService) {
      _speechService?.removeListener(_onSpeechStatusChange);
      _speechService = newService;
      _speechService?.addListener(_onSpeechStatusChange);
    }
    final newProvider = context.read<InputProvider>();
    if (_featureProvider != newProvider) {
      _featureProvider?.removeListener(_onFeatureModeChanged);
      if (_featureProvider?.draftBack == this) _featureProvider?.draftBack = null;
      _featureProvider = newProvider;
      if (_enlarged) newProvider.draftBack = this;
      _lastFeatureMode = newProvider.featureMode;
      _lastSkill = newProvider.skill;
      _featureProvider?.addListener(_onFeatureModeChanged);
    }
  }

  void _onFeatureModeChanged() {
    final provider = _featureProvider;
    if (provider == null) return;
    if (provider.featureMode == _lastFeatureMode &&
        provider.skill == _lastSkill) {
      return;
    }
    _lastFeatureMode = provider.featureMode;
    _lastSkill = provider.skill;
    _rebuildComposerState();
  }

  void _onSpeechStatusChange() {
    if (!mounted) return;
    final inputProvider = context.read<InputProvider>();
    final speechService = _speechService;

    if (speechService == null) return;

    if (inputProvider.isVoiceRecording && !speechService.isListening) {
      inputProvider.setVoiceRecording(false);
    }
  }

  /// Scheduler-safe re-evaluation of the composer state (focus changes,
  /// feature-mode changes): setState during layout/paint is deferred to the
  /// next frame instead of asserting.
  void _rebuildComposerState() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  /// A slash typed into an empty field opens the skills. It stays in the
  /// field when nothing is picked, so text can still start with one.
  Future<void> _openSkills() async {
    final model = context.read<ChatSessionProvider>().selectedModel;
    if (!widget.textFieldFocusNode.hasFocus ||
        widget.isEditingMode ||
        !skillsFitModel(model)) {
      return;
    }
    final picked = await showSkillsSheet(context);
    if (!mounted) return;
    if (picked && widget.controller.text == '/') widget.controller.clear();
    widget.textFieldFocusNode.requestFocus();
  }

  void _onFocusChange() {
    _rebuildComposerState();
  }

  /// Drives the Voice Mode entry morph from the provider flag. Guarded
  /// like [_syncExpandAnimation]: never starts an animation from inside a
  /// layout/paint phase.
  void _syncVoiceMorphAnimation(bool expanded) {
    void animate() {
      if (expanded) {
        if (_voiceMorphController.status != AnimationStatus.forward &&
            _voiceMorphController.status != AnimationStatus.completed) {
          _voiceMorphController.forward();
        }
      } else {
        if (_voiceMorphController.status != AnimationStatus.reverse &&
            _voiceMorphController.status != AnimationStatus.dismissed) {
          _voiceMorphController.reverse();
        }
      }
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) animate();
      });
    } else {
      animate();
    }
  }

  void _syncExpandAnimation(bool shouldExpand) {
    void animate() {
      if (shouldExpand) {
        if (_expandController.status != AnimationStatus.forward &&
            _expandController.status != AnimationStatus.completed) {
          _expandController.forward();
        }
      } else {
        if (_expandController.status != AnimationStatus.reverse &&
            _expandController.status != AnimationStatus.dismissed) {
          _expandController.reverse();
        }
      }
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) animate();
      });
    } else {
      animate();
    }
  }

  void clearPhotoPanel() {
    context.read<InputProvider>().clearAttachments();
  }

  bool get isActionPermitted {
    final sessionProvider = context.read<ChatSessionProvider>();
    final currentModel = sessionProvider.selectedModel;
    final isVideoModel =
        !widget.isDynamicChatMode &&
        currentModel != null &&
        (currentModel.outputs['video'] == true ||
            currentModel.category == 'video');

    return _inputService.isActionPermitted(
      context: context,
      isServerSideModel: widget.isServerSideModel,
      isDynamicChatMode: widget.isDynamicChatMode,
      isLimitExceeded: widget.isLimitExceeded,
      isSending: widget.isSending,
      modelMissing: widget.modelMissing,
      isStorageSufficient: widget.isStorageSufficient,
      isPremiumModel: widget.isPremiumModel,
      isSubscribed: widget.isSubscribed,
      isVideoModel: isVideoModel,
      userTier: widget.userTier,
      totalCredits: widget.totalCredits,
    );
  }

  bool get isSendButtonEnabled {
    final sessionProvider = context.read<ChatSessionProvider>();
    final currentModel = sessionProvider.selectedModel;
    final isVideoModel =
        !widget.isDynamicChatMode &&
        currentModel != null &&
        (currentModel.outputs['video'] == true ||
            currentModel.category == 'video');

    return _inputService.isSendButtonEnabled(
      context: context,
      controller: widget.controller,
      isServerSideModel: widget.isServerSideModel,
      isDynamicChatMode: widget.isDynamicChatMode,
      isLimitExceeded: widget.isLimitExceeded,
      isSending: widget.isSending,
      modelMissing: widget.modelMissing,
      isStorageSufficient: widget.isStorageSufficient,
      isPremiumModel: widget.isPremiumModel,
      isSubscribed: widget.isSubscribed,
      isVideoModel: isVideoModel,
      userTier: widget.userTier,
      totalCredits: widget.totalCredits,
    );
  }

  @override
  Widget build(BuildContext context) => _layoutBuild(context);

}
