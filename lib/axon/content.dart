import 'package:cortex/design.dart';
// lib/axon/content.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:cortex/axon/inbox/logic/general.dart';
import 'package:cortex/notifications/introvert.dart';

// Theme & Logic
import 'package:cortex/theme.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/login/upgrade.dart';
import 'package:cortex/funds/funds.dart';
import 'package:cortex/funds/backend/service.dart';

// Modular Widgets
import '../app.dart';
import '../../navigation.dart';
import 'widgets/header.dart';
import 'widgets/menu.dart';
import 'widgets/list.dart';
import 'helpers.dart';

class AxonContent extends StatelessWidget {
  final double referenceWidth;
  final ScrollController scrollController;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final Animation<double> searchModeAnimation;
  final bool isSearchActive;
  final VoidCallback onNewChatTap;
  final VoidCallback onLibraryTap;
  final VoidCallback onTasksTap;
  final VoidCallback onDocumentsTap;
  final VoidCallback onCreateAITap;
  final VoidCallback onArtsTap;
  final VoidCallback onRoleplayTap;
  final VoidCallback onNewsTap;
  final VoidCallback onSettingsTap;
  final VoidCallback onExitSearchTap;
  final VoidCallback onCloseAxon;
  final ValueChanged<String> onSearchChanged;
  final int activeTab;

  const AxonContent({
    super.key,
    required this.referenceWidth,
    required this.scrollController,
    required this.searchController,
    required this.searchFocusNode,
    required this.searchModeAnimation,
    required this.isSearchActive,
    required this.onNewChatTap,
    required this.onLibraryTap,
    required this.onTasksTap,
    required this.onDocumentsTap,
    required this.onCreateAITap,
    required this.onArtsTap,
    required this.onRoleplayTap,
    required this.onNewsTap,
    required this.onSettingsTap,
    required this.onExitSearchTap,
    required this.onCloseAxon,
    required this.onSearchChanged,
    required this.activeTab,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(child: _buildBody(context));
  }

  Widget _buildBody(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final screenHeight = MediaQuery.sizeOf(context).height.clamp(740.0, 880.0);

    final inboxViewModel = context.watch<InboxViewModel>();

    context.select<ConversationProvider, String?>((p) => p.conversationID);

    // PERFORMANCE: Granular selects instead of full watch to prevent
    // unnecessary rebuilds when unrelated UserProvider fields change.
    final isUserStateReady = context.select<UserProvider, bool>(
      (u) => u.isUserStateReady,
    );
    final isGuest = context.select<UserProvider, bool>((u) => !u.isLoggedIn);
    final profileInitial = context.select<UserProvider, String>(
      (u) => u.profileInitial,
    );
    final isSubscribed = context.select<UserProvider, bool>(
      (u) => u.subscription.isActive,
    );
    final shouldShowSpecialOfferEntryPoint = context.select<FundsBackend, bool>(
      (f) => f.shouldShowSpecialOfferEntryPoint,
    );
    final hasFreeTrial = context.select<FundsBackend, bool>(
      (f) => f.hasFreeTrial,
    );

    final double horizontalPadding = CortexDesign.gutter(referenceWidth);
    final double fontSizeBody = referenceWidth * 0.04;

    return Stack(
      children: [
        Column(
          children: [
            Expanded(
              child: ScrollFog(
                scrollController: scrollController,
                topFogHeight: 24,
                bottomFogHeight: 48,
                child: CustomScrollView(
                  controller: scrollController,
                  physics: const ClampingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // The header, shortcuts, section labels and chats share
                          // one scroll surface so the sidebar moves as a whole.
                          AxonHeader(
                            referenceWidth: referenceWidth,
                            screenHeight: screenHeight,
                            searchController: searchController,
                            searchFocusNode: searchFocusNode,
                            searchModeAnimation: searchModeAnimation,
                            isSearchActive: isSearchActive,
                            onExitSearchTap: onExitSearchTap,
                            onCloseAxon: onCloseAxon,
                            onSearchChanged: onSearchChanged,
                          ),

                          // 2-4. COLLAPSIBLE SECTION
                          // PERFORMANCE: Consolidated from 9 implicit animations (3 sections
                          // × AnimatedSlide+AnimatedOpacity+AnimatedSize) into 3 total.
                          // This reduces from 9 independent AnimationControllers to 3.
                          AnimatedSlide(
                            offset:
                                (isSearchActive ||
                                    inboxViewModel.isSelectionMode)
                                ? const Offset(0, -0.3)
                                : Offset.zero,
                            duration: const Duration(milliseconds: 150),
                            curve: Curves.easeOut,
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 100),
                              opacity:
                                  (isSearchActive ||
                                      inboxViewModel.isSelectionMode)
                                  ? 0.0
                                  : 1.0,
                              child: AnimatedSize(
                                duration: const Duration(milliseconds: 150),
                                curve: Curves.easeInOutCubic,
                                alignment: Alignment.topCenter,
                                child:
                                    (isSearchActive ||
                                        inboxViewModel.isSelectionMode)
                                    ? const SizedBox(
                                        width: double.infinity,
                                        height: 0,
                                      )
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          // SHORTCUTS HEADER
                                          Padding(
                                            padding: EdgeInsets.only(
                                              left: horizontalPadding * 1.5,
                                              right: horizontalPadding,
                                              bottom: screenHeight * 0.008,
                                            ),
                                            child: Row(
                                              children: [
                                                Text(
                                                  localizations.shortcuts,
                                                  style: TextStyle(
                                                    fontFamily: 'Inter',
                                                    color: AppColors
                                                        .primaryColor
                                                        .inverted,
                                                    fontSize:
                                                        fontSizeBody * 0.95,
                                                    fontWeight: FontWeight.bold,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),

                                          // MENU
                                          AxonMenu(
                                            referenceWidth: referenceWidth,
                                            screenHeight: screenHeight,
                                            activeTab: activeTab,
                                            onLibraryTap: onLibraryTap,
                                            onTasksTap: onTasksTap,
                                            onDocumentsTap: onDocumentsTap,
                                            onCreateAITap: onCreateAITap,
                                            onArtsTap: onArtsTap,
                                            onRoleplayTap: onRoleplayTap,
                                            onNewsTap: onNewsTap,
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 3. RECENTS / SELECTION HEADER (Visible unless searching)
                    if (!isSearchActive)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: inboxViewModel.isSelectionMode
                                ? horizontalPadding * 0.5
                                : horizontalPadding * 1.5,
                            right: horizontalPadding,
                            top: inboxViewModel.isSelectionMode ? 8.0 : 0.0,
                            bottom: screenHeight * 0.008,
                          ),
                          child: inboxViewModel.isSelectionMode
                              ? Row(
                                  children: [
                                    IconButton(
                                      icon: Icon(
                                        Icons.close_rounded,
                                        color: AppColors.primaryColor.inverted,
                                        size: CortexDesign.icon,
                                      ),
                                      onPressed: () {
                                        HapticFeedback.lightImpact();
                                        inboxViewModel.setSelectionMode(false);
                                      },
                                    ),
                                    const SizedBox(width: 8.0),
                                    Text(
                                      localizations.localeName == 'tr'
                                          ? '${inboxViewModel.selectedIDs.length} Seçildi'
                                          : '${inboxViewModel.selectedIDs.length} Selected',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: AppColors.primaryColor.inverted,
                                        fontSize: fontSizeBody * 0.95,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const Spacer(),
                                    // Select All / Deselect All
                                    IconButton(
                                      icon: Icon(
                                        inboxViewModel.selectedIDs.length ==
                                                inboxViewModel
                                                    .conversations
                                                    .length
                                            ? Icons.deselect_rounded
                                            : Icons.select_all_rounded,
                                        color: AppColors.primaryColor.inverted,
                                        size: CortexDesign.icon,
                                      ),
                                      onPressed: () {
                                        HapticFeedback.lightImpact();
                                        if (inboxViewModel.selectedIDs.length ==
                                            inboxViewModel
                                                .conversations
                                                .length) {
                                          inboxViewModel.clearSelection();
                                        } else {
                                          inboxViewModel
                                              .selectAllConversations();
                                        }
                                      },
                                    ),
                                    // Delete Selected
                                    IconButton(
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        color:
                                            inboxViewModel.selectedIDs.isEmpty
                                            ? AppColors.primaryColor.inverted
                                                  .withValues(alpha: 0.3)
                                            : Colors.redAccent,
                                        size: CortexDesign.icon,
                                      ),
                                      onPressed:
                                          inboxViewModel.selectedIDs.isEmpty
                                          ? null
                                          : () {
                                              HapticFeedback.heavyImpact();
                                              showDialog(
                                                context: context,
                                                builder: (BuildContext dialogContext) {
                                                  return AlertDialog(
                                                    backgroundColor: AppColors
                                                        .secondaryColor,
                                                    title: Text(
                                                      localizations
                                                                  .localeName ==
                                                              'tr'
                                                          ? 'Seçilenleri Sil?'
                                                          : 'Delete Selected?',
                                                      style: TextStyle(
                                                        color: AppColors
                                                            .primaryColor
                                                            .inverted,
                                                      ),
                                                    ),
                                                    content: Text(
                                                      localizations
                                                                  .localeName ==
                                                              'tr'
                                                          ? 'Seçili ${inboxViewModel.selectedIDs.length} sohbeti silmek istediğinizden emin misiniz? Bu işlem geri alınamaz.'
                                                          : 'Are you sure you want to delete the selected ${inboxViewModel.selectedIDs.length} chats? This action cannot be undone.',
                                                      style: TextStyle(
                                                        color: AppColors
                                                            .primaryColor
                                                            .inverted
                                                            .withValues(
                                                              alpha: 0.8,
                                                            ),
                                                      ),
                                                    ),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.pop(
                                                              dialogContext,
                                                            ),
                                                        child: Text(
                                                          localizations
                                                                      .localeName ==
                                                                  'tr'
                                                              ? 'Vazgeç'
                                                              : 'Cancel',
                                                          style: TextStyle(
                                                            color: AppColors
                                                                .primaryColor
                                                                .inverted,
                                                          ),
                                                        ),
                                                      ),
                                                      TextButton(
                                                        onPressed: () {
                                                          Navigator.pop(
                                                            dialogContext,
                                                          );
                                                          inboxViewModel
                                                              .deleteSelectedConversations();
                                                          Provider.of<IntrovertNotificationService>(
                                                            context,
                                                            listen: false,
                                                          ).showNotification(
                                                            message:
                                                                localizations
                                                                        .localeName ==
                                                                    'tr'
                                                                ? 'Seçili sohbetler silindi'
                                                                : 'Selected chats deleted',
                                                            type:
                                                                NotificationType
                                                                    .success,
                                                            isAxonMode: true,
                                                            axonWidth:
                                                                referenceWidth,
                                                          );
                                                        },
                                                        child: const Text(
                                                          'Sil',
                                                          style: TextStyle(
                                                            color: Colors
                                                                .redAccent,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  );
                                                },
                                              );
                                            },
                                    ),
                                  ],
                                )
                              : Row(
                                  children: [
                                    Text(
                                      localizations.chats,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: AppColors.primaryColor.inverted,
                                        fontSize: fontSizeBody * 0.95,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),

                    // 4. LIST AREA
                    AxonConversationList(
                      referenceWidth: referenceWidth,
                      screenHeight: screenHeight,
                      scrollController: scrollController,
                      isSearchActive: isSearchActive,
                      searchController: searchController,
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(height: screenHeight * 0.13),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Positioned(
          left: horizontalPadding,
          right: horizontalPadding,
          bottom: screenHeight * 0.03,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (!inboxViewModel.isSelectionMode)
                Flexible(
                  child: Material(
                    color: AppColors.primaryColor.inverted,
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onNewChatTap();
                      },
                      customBorder: const StadiumBorder(),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: referenceWidth * 0.05,
                          vertical: referenceWidth * 0.035,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SvgPicture.asset(
                                'assets/icons/new.svg',
                                width: CortexDesign.icon,
                                height: CortexDesign.icon,
                                colorFilter: ColorFilter.mode(
                                  AppColors.primaryColor,
                                  BlendMode.srcIn,
                                ),
                              ),
                              SizedBox(width: referenceWidth * 0.02),
                              Text(
                                localizations.newChat,
                                style: TextStyle(
                                  color: AppColors.primaryColor,
                                  fontSize: referenceWidth * 0.04,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Inter',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                const SizedBox.shrink(),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isUserStateReady &&
                      !isGuest &&
                      !isSubscribed &&
                      (shouldShowSpecialOfferEntryPoint || hasFreeTrial)) ...[
                    _CircleAction(
                      label: shouldShowSpecialOfferEntryPoint
                          ? localizations.claimOffer
                          : localizations.freeOffer,
                      icon: Icons.card_giftcard_rounded,
                      onTap: () => navigateToScreen(
                        const FundsScreen(),
                        direction: const Offset(1.0, 0.0),
                      ),
                    ),
                    SizedBox(width: referenceWidth * 0.025),
                  ],
                  Material(
                    color: AppColors.background,
                    shape: StadiumBorder(
                      side: BorderSide(color: AppColors.border, width: .8),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: localizations.searchHint,
                          icon: const Icon(Icons.search_rounded),
                          color: AppColors.primaryColor.inverted,
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            if (scrollController.hasClients) {
                              scrollController.jumpTo(
                                scrollController.position.minScrollExtent,
                              );
                            }
                            searchFocusNode.requestFocus();
                          },
                        ),
                        Container(
                          width: 1.5,
                          height: 22,
                          decoration: BoxDecoration(
                            color: AppColors.primaryColor.inverted.withValues(
                              alpha: .22,
                            ),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        if (isGuest)
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.primaryColor.inverted,
                            ),
                            onPressed: () => navigateToScreen(
                              const UpgradeAccountScreen(showLoginFirst: true),
                              direction: const Offset(0, 1),
                            ),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width * .26,
                              ),
                              child: Text(
                                localizations.loginToYourAccount,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                        else
                          InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onSettingsTap,
                            child: Padding(
                              padding: const EdgeInsets.all(5),
                              child: AxonAvatar(
                                initials: profileInitial,
                                isSubscribed: isSubscribed,
                                size: 38,
                                fontSize: 16,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CircleAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _CircleAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const size = 48.0;
    return Tooltip(
      message: label,
      child: Material(
        color: AppColors.background,
        shape: CircleBorder(
          side: BorderSide(color: AppColors.border, width: 0.8),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              color: AppColors.primaryColor.inverted,
              size: CortexDesign.icon,
            ),
          ),
        ),
      ),
    );
  }
}
