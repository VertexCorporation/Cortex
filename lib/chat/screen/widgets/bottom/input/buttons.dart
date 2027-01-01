import 'package:cortex/skills/scope.dart';
import 'package:cortex/overflow.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/app.dart';

import 'dart:async';

import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../voice_orb.dart';
import '../../call_invitation.dart';
import '../../voice.dart' show voiceAllowanceExhausted, openVoiceUpgrade;

import 'package:cortex/server/subscription.dart';
import 'package:cortex/server/user.dart';

import '../../../../../internet.dart';
import '../../../../../library/backend/data/service.dart';
import '../../../../../theme.dart';
import '../../../../services/select.dart';
import '../../../../services/speech.dart';
import '../../../../services/voice.dart';
import '../../../../services/flow.dart';
import '../../../../services/voice_sounds.dart';
import '../../../../services/voice_catalog.dart';
import '../../../../services/send.dart';
import '../../../../services/stop.dart';
import '../panels/features/sheet.dart';
import '../panels/selection/sheet.dart';

part 'buttons/microphone.dart';
part 'buttons/attachments.dart';

// -----------------------------------------------------------------------------
// 1. ACTION BUTTONS ROW (Left: Mic, Right: Main Action)
// -----------------------------------------------------------------------------
class ActionButtonWidget extends StatelessWidget {
  final bool isEnabled;
  final bool isActionPermitted;
  final bool isSending;
  final bool isTextEmpty;
  final double? recordingProgress;
  final bool isRecording; // To toggle Stop button during voice
  final VoidCallback onSend;
  final VoidCallback onStop;
  final TextEditingController controller;
  final bool includeMic;
  final double bubbleScale;

  const ActionButtonWidget({
    super.key,
    required this.isEnabled,
    required this.isActionPermitted,
    required this.isSending,
    required this.isTextEmpty,
    this.isRecording = false,
    this.recordingProgress,
    required this.onSend,
    required this.onStop,
    required this.controller,
    this.includeMic = true,
    this.bubbleScale = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    PreferenceScope.watch(context);
    final bool isConnected = context.watch<InternetProvider>().isConnected;
    final speechService = context.watch<SpeechService>();
    final inputProvider = context.watch<InputProvider>();

    final screenWidth = MediaQuery.sizeOf(context).width;
    // The whole bubble grows with the capsule expansion (bubbleScale); the
    // icon and its padding are size-relative, so they scale along.
    final double buttonSize =
        (screenWidth * 0.086).clamp(32.0, 38.0) * bubbleScale;

    bool isDeviceSupported = speechService.isDeviceSupported;

    // --- LOGIC MATRIX ---
    // 1. Sending OR Recording -> STOP
    // 2. Text NOT empty OR Has Attachments -> SEND
    // 3. Empty & No Files & Supported -> VOICE CHAT
    // 4. Fallback -> DISABLED SEND

    Widget rightButton;
    Key rightButtonKey;

    final bool hasContent = !isTextEmpty || inputProvider.hasAttachments;

    if (inputProvider.isVoiceModeActive) {
      // X exits both compact and expanded Voice Mode.
      rightButtonKey = const ValueKey('voice_exit');
      rightButton = _buildVoiceExitButton(context, buttonSize);
    } else if (isSending || isRecording) {
      // STATE: STOP (Used for both AI gen and Voice Recording)
      rightButtonKey = const ValueKey('stop');
      rightButton = _buildStopButton(buttonSize);
    } else if (hasContent) {
      // STATE: SEND (If user typed text OR attached a file)
      rightButtonKey = const ValueKey('send');
      rightButton = _buildSendButton(buttonSize, isEnabled, isConnected);
    } else {
      // STATE: IDLE
      if (isDeviceSupported) {
        rightButtonKey = const ValueKey('voice_chat');
        rightButton = _buildVoiceChatButton(
          context,
          buttonSize,
          isActionPermitted,
        );
      } else {
        rightButtonKey = const ValueKey('send_disabled');
        rightButton = _buildSendButton(buttonSize, false, isConnected);
      }
    }

    final rightAction = AnimatedSwitcher(
      duration: CortexMotion.of(context, CortexMotion.crossFade),
      switchInCurve: Curves.easeOutQuad,
      switchOutCurve: Curves.easeInQuad,
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: KeyedSubtree(
        key: ValueKey((rightButtonKey, isEnabled, isActionPermitted, isConnected,
          inputProvider.featureMode, context.watch<ChatSessionProvider?>()?.selectedModel?.id)),
        child: KeyedSubtree(key: rightButtonKey, child: rightButton),
      ),
    );

    if (!includeMic) {
      return rightAction;
    }

    final mic = MicButton(
      controller: controller,
      isSending: isSending,
      recordingProgress: recordingProgress,
    );

    final micVisibility =
        1 -
        const Interval(
          0,
          0.4,
          curve: Curves.easeOut,
        ).transform(recordingProgress ?? 0);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (recordingProgress != null)
          IgnorePointer(
            ignoring: isRecording || recordingProgress! > 0,
            child: ClipRect(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                widthFactor: micVisibility,
                child: Opacity(opacity: micVisibility, child: mic),
              ),
            ),
          )
        else
          mic,
        // MicButton no longer carries trailing padding of its own.
        const SizedBox(width: 4.0),

        // Main Action Button (Send/Stop/Voice)
        rightAction,
      ],
    );
  }

  /// The composer owns container growth; the X glyph stays at its design size.
  Widget _buildVoiceExitButton(BuildContext context, double size) {
    return GestureDetector(
      onTap: () {
        CortexHaptics.lightImpact();
        VoiceInteractionSounds.leavingVoice();
        context.read<VoiceService>().stopSession();
        final input = context.read<InputProvider>();
        input.setVoiceOverlayExpanded(false);
        input.setVoiceModeActive(false);
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: CortexGlass.panel,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        child: Center(
          child: SvgPicture.asset(
            'assets/icons/x.svg',
            width: CortexDesign.icon,
            height: CortexDesign.icon,
            colorFilter: ColorFilter.mode(
              AppColors.primaryColor.inverted,
              BlendMode.srcIn,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStopButton(double size) {
    return GestureDetector(
      onTap: () {
        CortexHaptics.lightImpact();
        onStop();
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: CortexGlass.panel,
          borderRadius: BorderRadius.circular(size / 2),
          border: Border.all(color: AppColors.border, width: 1.0),
        ),
        child: Center(
          child: SvgPicture.asset(
            'assets/icons/stop.svg',
            width: CortexDesign.icon,
            height: CortexDesign.icon,
            colorFilter: ColorFilter.mode(
              AppColors.primaryColor.inverted,
              BlendMode.srcIn,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSendButton(double size, bool enabled, bool isConnected) {
    final backgroundColor = AppColors.action;
    final iconColor = AppColors.primaryColor.withValues(
      alpha: enabled ? 1 : 0.45,
    );

    return GestureDetector(
      onTap: enabled
          ? () async {
              CortexHaptics.lightImpact();
              onSend();
            }
          : null,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor,
          border: Border.all(color: AppColors.action),
          shape: BoxShape.circle,
        ),
        child: Padding(
          padding: EdgeInsets.all(size * 0.22),
          child: SvgPicture.asset(
            height: CortexDesign.icon,
            width: CortexDesign.icon,
            'assets/icons/arrow.svg',
            colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
          ),
        ),
      ),
    );
  }

  Widget _buildVoiceChatButton(
    BuildContext context,
    double size,
    bool isEnabled,
  ) {
    Future<void> openVoice([String? greeting]) async {
      final tappedAt = DateTime.now();
      CortexHaptics.lightImpact();

      // Voice Mode takes the screen — kill the keyboard
      // SYNCHRONOUSLY, before any async session work runs: the
      // overlay must never start under an open keyboard. Pending
      // focus chains are aborted by the voice-mode guards in
      // screen.dart/view.dart/EditService (a state check, not a
      // timing hack), so nothing re-opens it after this either.
      context.read<InputProvider>().setVoiceModeActive(true);
      FocusScope.of(context).unfocus();
      SystemChannels.textInput.invokeMethod('TextInput.hide');

      // Prewarm the orb's fragment shader NOW, before the first
      // visible transition: the program compiles once per process,
      // off the entry animation's critical path.
      unawaited(VoiceOrbController.prewarm());

      final voiceService = context.read<VoiceService>();

      // [FIX] Ensure we always start in Standard Voice Mode, not Flow Mode
      voiceService.setFlowMode(false);

      final session = context.read<ChatSessionProvider>();
      final inputProvider = context.read<InputProvider>();
      inputProvider.setVoiceModeActive(true);
      if (voiceAllowanceExhausted(
        voiceService,
        context.read<UserProvider?>(),
      )) {
        return;
      }
      VoiceInteractionSounds.enteringVoice();
      final sendService = context.read<SendService>();
      final localizations = AppLocalizations.of(context)!;
      final localeCode = session.getLocale().languageCode;
      // Voice is an input mode inside the current chat. Do not reset
      // the conversation here: SendService owns the normal lazy chat
      // creation path when the first spoken turn is committed.
      final conversationProvider = context.read<ConversationProvider>();

      // [INTERRUPTION] Stop any active text generation
      if (conversationProvider.isWaitingForResponse) {
        conversationProvider.stopGenerating();
      }

      // Only tear down an existing session. Avoid paying the full
      // recorder/player cleanup cost on the common first entry.
      if (voiceService.isSessionActive ||
          voiceService.state != VoiceState.idle) {
        await voiceService.stopSession(resetState: true);
      }

      if (!context.mounted) return;

      // X may have been pressed while audio teardown was pending.
      if (!inputProvider.isVoiceModeActive) return;

      final responseStopper = context.read<StopService>();
      voiceService.configureFlow(
        modelIds: List.filled(
          FlowParticipant.values.length,
          session.modelId ?? 'cortex/auto',
        ),
        voiceIds: context.read<VoiceCatalogProvider?>()?.flowVoiceIds,
        onFlowTurn: (participant, modelId) async {
          if (!context.mounted) return;
          final sent = await sendService.sendMessage(
            context: context,
            localizations: localizations,
            messageText: '',
            overrideModelId: modelId,
            flowMode: true,
            flowParticipant: participant.key,
            flowParticipantTurn: true,
          );
          if (!sent) {
            throw StateError('Flow participant generation failed');
          }
        },
        onAssistantInterrupted: () {
          // Barge-in must cancel the active model request as well as
          // TTS; otherwise the old SendService lane can hold the
          // conversation guard when the new user turn commits.
          unawaited(responseStopper.stopResponse());
        },
      );

      // Start Voice Session
      await voiceService.startSession(
        tappedAt: tappedAt,
        context: context,
        locale: localeCode,
        greeting: greeting,
        onFinalSentence: (String text) {
          if (!context.mounted) return;
          if (text.trim().isNotEmpty) {
            sendService.sendMessage(
              context: context,
              localizations: localizations,
              messageText: text,
              overrideModelId: voiceService.isFlowActive
                  ? voiceService.flowModelIds[voiceService
                        .currentFlowParticipant
                        .index]
                  : 'cortex/auto',
              flowMode: voiceService.isFlowActive,
              flowParticipant: voiceService.isFlowActive
                  ? voiceService.currentFlowParticipant.key
                  : null,
            );
          }
        },
      );
    }

    return CallInvitation(
      available:
          isEnabled &&
          controller.text.isEmpty &&
          context.watch<InternetProvider>().isConnected,
      answer: openVoice,
      child: GestureDetector(
        onTap: !isEnabled
            ? () {
                CortexHaptics.heavyImpact();
              }
            : () => openVoice(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.primaryColor.inverted,
            border: Border.all(color: AppColors.primaryColor.inverted),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: SvgPicture.asset(
              'assets/icons/voice.svg',
              width: CortexDesign.icon,
              height: CortexDesign.icon,
              colorFilter: ColorFilter.mode(
                AppColors.primaryColor.withValues(alpha: isEnabled ? 1.0 : 0.3),
                BlendMode.srcIn,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
