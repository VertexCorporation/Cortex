import 'package:cortex/design.dart';
// lib/chat/screen/appbar/appbar.dart

import 'dart:async';
import 'package:cortex/chat/flux.dart';

import 'package:cortex/app.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/screen/appbar/offer.dart';
import 'package:cortex/chat/screen/appbar/login.dart';
import 'package:cortex/chat/services/storage.dart';
import 'package:cortex/funds/funds.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/login/upgrade.dart';
import 'package:cortex/navigation.dart';

import 'package:cortex/server/user.dart';
import 'package:flutter/material.dart';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

// Theme & Global Widgets
import 'package:cortex/theme.dart';
import 'package:cortex/main.dart';
import 'package:cortex/appbar.dart';
import 'package:cortex/chat/screen/widgets/bottom/input/buttons.dart';

class Appbar extends StatefulWidget implements PreferredSizeWidget {
  final VoidCallback? onNewChat;
  const Appbar({
    this.onNewChat,
    super.key,
  });

  @override
  State<Appbar> createState() => AppbarState();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 10);
}

class AppbarState extends State<Appbar> {
  bool _premiumDelayed = false;
  Timer? _premiumTimer;
  String? _lastModelId;

  @override
  void initState() {
    super.initState();
    _premiumDelayed = false;
  }

  @override
  void dispose() {
    _premiumTimer?.cancel();
    super.dispose();
  }

  void _resetPremiumDelay() {
    _premiumTimer?.cancel();
    setState(() => _premiumDelayed = false);
    _premiumTimer = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _premiumDelayed = true);
    });
  }

  // --- LOGIC: Flux Mode Toggle ---
  void _handleFluxModeToggle(BuildContext context) {
    final session = context.read<ChatSessionProvider>();
    final conversation = context.read<ConversationProvider>();

    // Toggle state
    final bool newState = !session.isFluxMode;
    session.setFluxMode(newState);
    ChatStorageService.isFluxMode = newState;

    // Logic requires clearing conversation on mode switch
    conversation.clearConversation();
  }

  // --- LOGIC: Offline Mode Toggle ---

  // --- LOGIC: Start New Chat ---
  void _handleNewChat(BuildContext context) {
    // Calls the global key method to reset everything properly
    mainScreenKey.currentState?.startNewConversation(closeSidebar: false);
  }

  @override
  Widget build(BuildContext context) {
    // Providers
    final session = context.watch<ChatSessionProvider>();
    final conversation = context.watch<ConversationProvider>();
    final userProvider = context.watch<UserProvider>();
    context.watch<ThemeProvider>();

    // Responsive Calcs
    final size = MediaQuery.of(context).size;
    final bool isTablet = size.width >= CortexDesign.medium;
    final bool isDesktop = SidebarPane.present(context);
    final double buttonSize = isTablet ? 48.0 : 42.0;

    // State Checks
    final bool isChatActive = conversation.messages.isNotEmpty;
    final bool isUserStateReady = userProvider.isUserStateReady;
    final bool isAnonymous = userProvider.isAnonymous;
    final bool isSubscribed = userProvider.subscription.isActive;
    final bool showCenterButton =
        isUserStateReady && !isChatActive && (isAnonymous || !isSubscribed);

    final currentId = session.modelId;
    if (currentId != _lastModelId) {
      _lastModelId = currentId;
      if (session.selectedModel?.type == 'offline') {
        _resetPremiumDelay();
      } else {
        _premiumTimer?.cancel();
        _premiumDelayed = true;
      }
    }

    final bool effectiveShowCenter = showCenterButton && _premiumDelayed;

    // --- GLOBAL APP BAR IMPLEMENTATION ---
    return CortexAppBar(
      // Hide leading button on desktop since sidebar is fixed
      leadingMode: isDesktop ? CortexLeadingMode.none : CortexLeadingMode.auto,

      // 1. Left Button: Sidebar Toggle
      onLeadingPressed: () => mainScreenKey.currentState?.toggleAxon(),

      // Model Selection for Premium Users
      leadingActions: isSubscribed
          ? [
              ModelSelectButton(
                screenWidth: size.width,
                isTablet: isTablet,
                localizations: AppLocalizations.of(context)!,
              )
            ]
          : null,

      // 2. Center: Premium / Claim Offer / Login Button XOR Model Info
      title: AnimatedSwitcher(
        duration: const Duration(milliseconds: 100),
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: animation, child: child),
          );
        },
        child: effectiveShowCenter
            ? (isAnonymous
                ? LoginBubbleButton(
                    key: const ValueKey('LoginBtn'),
                    onTap: () {
                      final target =
                          const UpgradeAccountScreen(showLoginFirst: true);
                      navigateToScreen(target,
                          direction: const Offset(0.0, 1.0));
                      FocusScope.of(context).unfocus();
                    },
                  )
                : _buildOfferOrPremiumButton(context))
            : const SizedBox.shrink(),
      ),

      // 3. Right Action: The Dual-Action Pill
      actionButton: Row(mainAxisSize: MainAxisSize.min, children: [
        DualActionPill(
        size: buttonSize,
        // Always dual mode now.
        isDual: false,

        // --- MAIN ICON (Right Side) ---
        // If chat active -> New Chat Icon
        // If chat empty -> Flux Icon (On/Off)
        mainIcon: isChatActive
            ? SvgPicture.asset(
                'assets/icons/new.svg',
                key: const ValueKey('new_chat_icon'),
                width: CortexDesign.icon,
                height: CortexDesign.icon,
                colorFilter: ColorFilter.mode(
                  AppColors.primaryColor.inverted,
                  BlendMode.srcIn,
                ),
              )
            : SvgPicture.asset(
                session.isFluxMode
                    ? 'assets/icons/on/ghost.svg'
                    : 'assets/icons/off/ghost.svg',
                key: ValueKey('ghost_${session.isFluxMode}'),
                width: CortexDesign.icon,
                height: CortexDesign.icon,
                colorFilter: ColorFilter.mode(
                  AppColors.primaryColor.inverted,
                  BlendMode.srcIn,
                ),
              ),
        onMainTap: () {
          if (isChatActive) {
            (widget.onNewChat ?? () => _handleNewChat(context))();
          } else {
            _handleFluxModeToggle(context);
          }
        },
        ),
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero : const Duration(milliseconds: 220),
          transitionBuilder: (child, progress) => SizeTransition(
            axis: Axis.horizontal,
            sizeFactor: progress,
            child: FadeTransition(opacity: progress, child: child),
          ),
          child: !session.isFluxMode ? const SizedBox.shrink() : IconButton(
            key: const ValueKey('flux-save'),
            tooltip: MaterialLocalizations.of(context).saveButtonLabel,
            icon: SvgPicture.asset(
              'assets/icons/${conversation.savingFlux ? "on" : "off"}/bookmark.svg',
              width: 22, height: 22,
              colorFilter: ColorFilter.mode(AppColors.primaryColor.inverted, BlendMode.srcIn),
            ),
            onPressed: !isFluxId(conversation.conversationID) ||
                conversation.isWaitingForResponse || conversation.savingFlux
                ? null : () async {
              try {
                await conversation.saveFlux(
                  modelId: session.modelId,
                  modelTitle: session.modelTitle,
                  modelImagePath: session.modelImagePath,
                  onSaved: () {
                    ChatStorageService.isFluxMode = false;
                    session.setFluxMode(false);
                  },
                );
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(AppLocalizations.of(context)!.anErrorOccurred),
                  ));
                }
              }
            },
          ),
        ),
      ]),
    );
  }

  /// Shows "Claim Offer" button for non-subscribed users.
  Widget _buildOfferOrPremiumButton(BuildContext context) {
    return ClaimOfferButton(
      key: const ValueKey('ClaimOfferBtn'),
      onTap: () {
        final target = const FundsScreen();
        navigateToScreen(target, direction: const Offset(1.0, 0.0));
        FocusScope.of(context).unfocus();
      },
    );
  }
}
