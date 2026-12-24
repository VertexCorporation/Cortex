import 'package:cortex/settings/widgets/profile_photo.dart';
import 'package:cortex/overflow.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/search_bar.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/axon/transition.dart';
import 'package:cortex/plugins/catalog.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/space/view.dart';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:cortex/design.dart';
// lib/axon/content.dart

import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:cortex/axon/inbox/logic/general.dart';

// Theme & Logic
import 'package:cortex/theme.dart';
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

class AxonContent extends StatelessWidget {
  final double referenceWidth;
  final ScrollController scrollController;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final Animation<double> searchModeAnimation;
  final Animation<double> entranceAnimation;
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
    required this.entranceAnimation,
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

  Widget _revealBottomButton(
    BuildContext context,
    Widget child, {
    required double start,
    required double end,
  }) {
    return AnimatedBuilder(
      animation: entranceAnimation,
      child: AxonSearchTransition(
        animation: searchModeAnimation,
        footer: true,
        child: child,
      ),
      builder: (context, child) {
        final double progress = Curves.easeOutCubic.transform(
          ((entranceAnimation.value - start) / (end - start)).clamp(0.0, 1.0),
        );
        final double direction = Directionality.of(context) == TextDirection.rtl
            ? 1.0
            : -1.0;
        final double remaining = 1.0 - progress;

        return IgnorePointer(
          ignoring: progress < 1.0,
          child: Opacity(
            opacity: progress,
            child: Transform.translate(
              offset: Offset(direction * 18.0 * remaining, 0),
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 7.0 * remaining,
                  sigmaY: 7.0 * remaining,
                ),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final body = _buildBody(context);
    // Only Axon search owns this inset. Ignore a departing chat keyboard.
    return MediaQuery(
      data: isSearchActive ? MediaQuery.of(context)
          : MediaQuery.of(context).removeViewInsets(removeBottom: true),
      child: KeyboardInset(
        smoothJumps: true,
        child: RepaintBoundary(child: body),
      ),
    );
  }

  Widget _mobile(BuildContext context) {
    final l = AppLocalizations.of(context)!;

    final ink = AppColors.primaryColor.inverted;
    final surface = AppColors.background;
    final neutral = CortexGlass.fill;
    final user = context.watch<UserProvider>();
    final photo = user.isAnonymous || !user.isUserStateReady
        ? null
        : FirebaseAuth.instance.currentUser?.photoURL;

    String shortcutAsset(String name, int? tab) {
      final state = tab != null && activeTab == tab ? 'on' : 'off';
      return 'assets/icons/$state/$name.svg';
    }

    final actions = <(String, String, VoidCallback)>[
      (l.library, shortcutAsset('library', 1), onLibraryTap),
      (l.tasksTitle, shortcutAsset('tasks', 7), onTasksTap),
      (
        l.pluginsTitle,
        shortcutAsset('plugins', 8),
        () => PluginPage.open(context),
      ),
      (l.spaceTitle, shortcutAsset('space', 9), () => SpacePage.open(context)),
      (l.create, shortcutAsset('create', 3), onCreateAITap),
      (l.news, shortcutAsset('news', 2), onNewsTap),
    ];

    Widget shortcut((String, String, VoidCallback) action) {
      return Material(
        color: neutral,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            CortexHaptics.selectionClick();
            action.$3();
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset(
                action.$2,
                width: 24,
                height: 24,
                colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
              ),
              const SizedBox(height: 9),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    action.$1,
                    maxLines: 1,
                    style: TextStyle(
                      color: ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget glassPill({required Widget child, bool primary = false}) {
      final tint = primary ? ink.withValues(alpha: 0.86) : neutral;
      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: CortexGlass.blur,
          blendMode: BlendMode.src,
          child: Material(
            color: tint,
            shape: StadiumBorder(side: BorderSide(color: CortexGlass.line)),
            child: SizedBox(height: 48, child: child),
          ),
        ),
      );
    }

    final vm = context.watch<InboxViewModel>();
    final selecting = vm.isSelectionMode;
    final duration = CortexMotion.of(
      context,
      const Duration(milliseconds: 300),
    );
    final pinButton = IconButton(
      tooltip: vm.selectedPinned ? l.unstarConversation : l.starConversation,
      icon: VertexIcon(
        vm.selectedPinned ? Icons.push_pin : Icons.push_pin_outlined,
        color: ink,
      ),
      onPressed: vm.selectedIDs.isEmpty
          ? null
          : () async {
              if (await vm.toggleSelectedPins()) {
                vm.setSelectionMode(false);
              } else if (context.mounted) {
                IntrovertNotificationService.show(context, l.pinLimitReached);
              }
            },
    );
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSize(
            duration: duration,
            alignment: Alignment.topCenter,
            curve: Curves.easeInOut,
            child: AnimatedSwitcher(
              duration: duration,
              layoutBuilder: (current, old) => Stack(
                alignment: Alignment.topLeft,
                children: [
                  for (final c in old)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(child: c),
                    ),
                  ?current,
                ],
              ),
              child: selecting
                  ? Column(
                      key: const ValueKey('selection'),
                      children: [
                        SizedBox(
                          height: 48,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${l.selectedChats} (${vm.selectedIDs.length})',
                                  style: TextStyle(
                                    color: ink,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 17,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.fade,
                                  softWrap: false,
                                ),
                              ),
                              const SizedBox(width: 52),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            pinButton,
                            IconButton(
                              icon: VertexIcon(
                                vm.selectedIDs.length == vm.conversations.length
                                    ? Icons.deselect_rounded
                                    : Icons.select_all_rounded,
                                color: ink,
                              ),
                              onPressed:
                                  vm.selectedIDs.length ==
                                      vm.conversations.length
                                  ? vm.clearSelection
                                  : vm.selectAllConversations,
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: l.delete,
                              icon: const VertexIcon(
                                Icons.delete_outline_rounded,
                                color: Colors.redAccent,
                              ),
                              onPressed: vm.selectedIDs.isEmpty
                                  ? null
                                  : () async {
                                      final ok = await showCortexDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          shape: CortexGlass.shape,
                                          backgroundColor: CortexGlass.dialog,
                                          title: Text(l.delete),
                                          content: Text(
                                            '${l.selectedChats} (${vm.selectedIDs.length})',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx, false),
                                              child: Text(l.cancel),
                                            ),
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx, true),
                                              child: Text(l.delete),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (ok == true && context.mounted) {
                                        await vm.deleteSelectedConversations();
                                      }
                                    },
                            ),
                          ],
                        ),
                      ],
                    )
                  : Column(
                      key: const ValueKey('shortcuts'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 48,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Semantics(
                              button: true,
                              label: MaterialLocalizations.of(context)
                                  .closeButtonTooltip,
                              child: GestureDetector(
                                onTap: onCloseAxon,
                                behavior: HitTestBehavior.opaque,
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: SvgPicture.asset(
                                    'assets/cortext.svg',
                                    height: 26,
                                    colorFilter: ColorFilter.mode(
                                      ink,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        GridView.count(
                          shrinkWrap: true,
                          primary: false,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.zero,
                          crossAxisCount: 3,
                          mainAxisExtent:
                              78 + MediaQuery.textScalerOf(context).scale(14),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          children: [
                            for (final action in actions) shortcut(action),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 30, 4, 4),
                          child: Text(
                            l.chats,
                            style: TextStyle(
                              color: ink.withValues(alpha: 0.62),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );

    return Stack(
        children: [
          AxonBody(
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedBuilder(
                  animation: searchModeAnimation,
                  builder: (_, child) => Padding(
                    padding: EdgeInsets.only(
                      top:
                          64 *
                          Curves.easeInOutCubic.transform(
                            searchModeAnimation.value,
                          ),
                    ),
                    child: child,
                  ),
                  child: AxonConversationList(
                    header: AxonSearchTransition(
                      animation: searchModeAnimation,
                      child: header,
                    ),
                    referenceWidth: referenceWidth,
                    screenHeight: MediaQuery.sizeOf(context).height,
                    scrollController: scrollController,
                    isSearchActive: isSearchActive,
                    searchController: searchController,
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                    child: AxonSearchControl(
                      animation: searchModeAnimation,
                      active: isSearchActive,
                      selecting: selecting,
                      controller: searchController,
                      focusNode: searchFocusNode,
                      hint: l.searchHint,
                      onChanged: onSearchChanged,
                      onClose: onExitSearchTap,
                      onCancelSelection: () => vm.setSelectionMode(false),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...[
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 94,
              child: AxonFooterAction(
                child: IgnorePointer(
                  child: FadeTransition(
                    opacity: ReverseAnimation(searchModeAnimation),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            surface.withValues(alpha: 0),
                            surface.withValues(alpha: 0.48),
                            surface.withValues(alpha: 0.75),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 14,
              child: IgnorePointer(
                ignoring: isSearchActive || selecting,
                child: AnimatedOpacity(
                  duration: duration,
                  opacity: selecting ? 0 : 1,
                  child: AxonSearchTransition(
                    animation: searchModeAnimation,
                    footer: true,
                    child: Row(
                      key: IntrovertNotificationService.footer,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        AxonFooterAction(
                          child: glassPill(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: l.settings,
                                  onPressed: onSettingsTap,
                                  icon: ProfilePhoto(
                                    size:32, url:photo,loading:!user.isUserStateReady,
                                    fallback:CircleAvatar(
                                    radius: 16,
                                    backgroundColor: ink,
                                    foregroundColor: surface,
                                    child: Text(
                                      user.isAnonymous
                                          ? l.guest[0]
                                          : user.profileInitial,
                                    ),
                                  )),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: AxonFooterAction(
                            child: glassPill(
                              primary: true,
                              child: InkWell(
                                customBorder: const StadiumBorder(),
                                onTap: () {
                                  CortexHaptics.selectionClick();
                                  onNewChatTap();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SvgPicture.asset(
                                        'assets/icons/new.svg',
                                        width: CortexDesign.icon,
                                        height: CortexDesign.icon,
                                        colorFilter: ColorFilter.mode(
                                          surface,
                                          BlendMode.srcIn,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: OverflowText(
                                          text: l.newChat,
                                          maxLines: 1,

                                          style: TextStyle(
                                            color: surface,
                                            fontFamily: 'Inter',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
    );
  }

  Widget _buildBody(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final screenWidth = referenceWidth;

    final inboxViewModel = context.watch<InboxViewModel>();

    final mobile = CortexDesign.compactMenu(MediaQuery.sizeOf(context));
    if (mobile) return _mobile(context);

    context.select<ConversationProvider, String?>((p) => p.conversationID);

    // PERFORMANCE: Granular selects instead of full watch to prevent
    // unnecessary rebuilds when unrelated UserProvider fields change.
    final isUserStateReady = context.select<UserProvider, bool>(
      (u) => u.isUserStateReady,
    );
    final isAnonymous = context.select<UserProvider, bool>(
      (u) => u.isAnonymous,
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. HEADER
            if (!mobile)
              AxonHeader(
                referenceWidth: referenceWidth,
                screenHeight: screenHeight,
                screenWidth: screenWidth,
                searchController: searchController,
                searchFocusNode: searchFocusNode,
                searchModeAnimation: searchModeAnimation,
                isSearchActive: isSearchActive,
                onExitSearchTap: onExitSearchTap,
                onCloseAxon: onCloseAxon,
                onSearchChanged: onSearchChanged,
                onSettingsTap: onSettingsTap,
              ),

            if (!inboxViewModel.isSelectionMode)
              AxonSearchTransition(
                animation: searchModeAnimation,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                              color: AppColors.primaryColor.inverted,
                              fontSize: fontSizeBody * 0.95,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          SizedBox(width: referenceWidth * 0.04),
                          Expanded(
                            child: Container(
                              height: 0.8,
                              margin: EdgeInsets.only(
                                right: horizontalPadding * 0.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.border,
                                borderRadius: BorderRadius.circular(2.0),
                              ),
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

            // 3. RECENTS / SELECTION HEADER (Visible unless searching)
            if (!isSearchActive)
              Padding(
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
                            icon: VertexIcon(
                              Icons.close_rounded,
                              color: AppColors.primaryColor.inverted,
                              size: CortexDesign.icon,
                            ),
                            onPressed: () {
                              CortexHaptics.lightImpact();
                              inboxViewModel.setSelectionMode(false);
                            },
                          ),
                          const SizedBox(width: 8.0),
                          Text(
                            '${localizations.selectedChats} (${inboxViewModel.selectedIDs.length})',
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
                            icon: VertexIcon(
                              inboxViewModel.selectedIDs.length ==
                                      inboxViewModel.conversations.length
                                  ? Icons.deselect_rounded
                                  : Icons.select_all_rounded,
                              color: AppColors.primaryColor.inverted,
                              size: CortexDesign.icon,
                            ),
                            onPressed: () {
                              CortexHaptics.lightImpact();
                              if (inboxViewModel.selectedIDs.length ==
                                  inboxViewModel.conversations.length) {
                                inboxViewModel.clearSelection();
                              } else {
                                inboxViewModel.selectAllConversations();
                              }
                            },
                          ),
                          IconButton(
                            icon: VertexIcon(
                              inboxViewModel.selectedPinned
                                  ? Icons.push_pin
                                  : Icons.push_pin_outlined,
                            ),
                            onPressed: inboxViewModel.selectedIDs.isEmpty
                                ? null
                                : () async {
                                    if (await inboxViewModel
                                        .toggleSelectedPins()) {
                                      inboxViewModel.setSelectionMode(false);
                                    } else if (context.mounted) {
                                      IntrovertNotificationService.show(
                                        context,
                                        localizations.pinLimitReached,
                                      );
                                    }
                                  },
                          ),
                          // Delete Selected
                          IconButton(
                            icon: VertexIcon(
                              Icons.delete_outline_rounded,
                              color: inboxViewModel.selectedIDs.isEmpty
                                  ? AppColors.primaryColor.inverted.withValues(
                                      alpha: 0.3,
                                    )
                                  : Colors.redAccent,
                              size: CortexDesign.icon,
                            ),
                            onPressed: inboxViewModel.selectedIDs.isEmpty
                                ? null
                                : () {
                                    CortexHaptics.heavyImpact();
                                    showCortexDialog(
                                      context: context,
                                      builder: (BuildContext dialogContext) {
                                        return AlertDialog(
                                          shape: CortexGlass.shape,
                                          backgroundColor: CortexGlass.dialog,
                                          title: Text(
                                            localizations.delete,
                                            style: TextStyle(
                                              color: AppColors
                                                  .primaryColor
                                                  .inverted,
                                            ),
                                          ),
                                          content: Text(
                                            '${localizations.selectedChats} (${inboxViewModel.selectedIDs.length})',
                                            style: TextStyle(
                                              color: AppColors
                                                  .primaryColor
                                                  .inverted
                                                  .withValues(alpha: 0.8),
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(dialogContext),
                                              child: Text(
                                                localizations.cancel,
                                                style: TextStyle(
                                                  color: AppColors
                                                      .primaryColor
                                                      .inverted,
                                                ),
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () {
                                                Navigator.pop(dialogContext);
                                                inboxViewModel
                                                    .deleteSelectedConversations();
                                              },
                                              child: Text(
                                                localizations.delete,
                                                style: const TextStyle(
                                                  color: Colors.redAccent,
                                                  fontWeight: FontWeight.bold,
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
                          SizedBox(width: referenceWidth * 0.04),
                          Expanded(
                            child: Container(
                              height: 0.8,
                              margin: EdgeInsets.only(
                                right: horizontalPadding * 0.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.border,
                                borderRadius: BorderRadius.circular(2.0),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),

            // 4. LIST AREA
            Expanded(
              child: AxonConversationList(
                referenceWidth: referenceWidth,
                screenHeight: screenHeight,
                scrollController: scrollController,
                isSearchActive: isSearchActive,
                searchController: searchController,
              ),
            ),
          ],
        ),
        if (!inboxViewModel.isSelectionMode)
          Positioned(
            right: horizontalPadding,
            bottom: screenHeight * 0.03,
            child: _revealBottomButton(
              context,
              Material(
                color: AppColors.primaryColor.inverted,
                shape: StadiumBorder(
                  side: BorderSide(color: AppColors.primaryColor.inverted),
                ),
                elevation: 0,
                shadowColor: Colors.black54,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    CortexHaptics.lightImpact();
                    onNewChatTap();
                  },
                  customBorder: const StadiumBorder(),
                  splashFactory: InkRipple.splashFactory,
                  splashColor: AppColors.primaryColor.withValues(alpha: 0.15),
                  highlightColor: AppColors.primaryColor.withValues(
                    alpha: 0.05,
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: referenceWidth * 0.05,
                      vertical: referenceWidth * 0.035,
                    ),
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
              start: 0.34,
              end: 0.78,
            ),
          ),

        // Login Button — bottom-left, shown only for anonymous users
        if (isUserStateReady && isAnonymous)
          Positioned(
            left: horizontalPadding,
            bottom: screenHeight * 0.03,
            child: _revealBottomButton(
              context,
              Material(
                color: AppColors.primaryColor.inverted,
                shape: StadiumBorder(
                  side: BorderSide(color: AppColors.primaryColor.inverted),
                ),
                elevation: 0,
                shadowColor: Colors.black54,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    CortexHaptics.lightImpact();
                    navigateToScreen(
                      const UpgradeAccountScreen(showLoginFirst: true),
                      direction: const Offset(0.0, 1.0),
                    );
                  },
                  customBorder: const StadiumBorder(),
                  splashColor: AppColors.primaryColor.withValues(alpha: 0.15),
                  highlightColor: AppColors.primaryColor.withValues(
                    alpha: 0.05,
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: referenceWidth * 0.05,
                      vertical: referenceWidth * 0.035,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        VertexIcon(
                          Icons.person_rounded,
                          color: AppColors.primaryColor,
                          size: CortexDesign.icon,
                        ),
                        SizedBox(width: referenceWidth * 0.02),
                        Text(
                          localizations.logIn,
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
              start: 0.48,
              end: 0.9,
            ),
          ),

        // Special Offer Button — bottom-left
        if (isUserStateReady &&
            !isAnonymous &&
            !isSubscribed &&
            (shouldShowSpecialOfferEntryPoint || hasFreeTrial))
          Positioned(
            left: horizontalPadding,
            bottom: screenHeight * 0.03,
            child: Builder(
              builder: (context) {
                // Glassmorphism: same formula as the appbar ClaimOfferButton
                final Color glassBackground = AppColors.background;
                final Color borderColor = AppColors.border;
                final Color contentColor = AppColors.primaryColor.inverted;

                return _revealBottomButton(
                  context,
                  Material(
                    color: glassBackground,
                    shape: StadiumBorder(
                      side: BorderSide(color: borderColor, width: 0.8),
                    ),
                    elevation: 0.0,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        CortexHaptics.lightImpact();
                        navigateToScreen(
                          const FundsScreen(),
                          direction: const Offset(1.0, 0.0),
                        );
                      },
                      customBorder: const StadiumBorder(),
                      splashColor: contentColor.withValues(alpha: 0.2),
                      highlightColor: contentColor.withValues(alpha: 0.1),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: referenceWidth * 0.05,
                          vertical: referenceWidth * 0.035,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            VertexIcon(
                              Icons.card_giftcard_rounded,
                              color: contentColor,
                              size: CortexDesign.icon,
                            ),
                            SizedBox(width: referenceWidth * 0.02),
                            Text(
                              shouldShowSpecialOfferEntryPoint
                                  ? AppLocalizations.of(context)!.claimOffer
                                  : AppLocalizations.of(context)!.freeOffer,
                              style: TextStyle(
                                color: contentColor,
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
                  start: 0.62,
                  end: 1.0,
                );
              },
            ),
          ),
      ],
    );
  }
}

class AxonSearchTransition extends StatelessWidget {
  const AxonSearchTransition({
    super.key,
    required this.animation,
    required this.child,
    this.footer = false,
  });
  final Animation<double> animation;
  final Widget child;
  final bool footer;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final reduced = MediaQuery.disableAnimationsOf(context);
      final t = reduced
          ? (animation.status == AnimationStatus.forward ||
                    animation.isCompleted
                ? 1.0
                : 0.0)
          : Curves.easeInOutCubic.transform(animation.value);
      final fade = IgnorePointer(
        ignoring: t > 0,
        child: Opacity(opacity: 1 - t, child: child),
      );
      if (footer) {
        return ImageFiltered(
          enabled: t > 0 && t < 1,
          imageFilter: ImageFilter.blur(sigmaX: t * 6, sigmaY: t * 6),
          child: fade,
        );
      }
      return ClipRect(
        child: Align(
          heightFactor: 1 - t,
          alignment: Alignment.topCenter,
          child: Transform.translate(offset: Offset(0, -48 * t), child: fade),
        ),
      );
    },
  );
}


/// A single surface expands from the trailing action. Only the foreground
/// fades, so no backdrop read or offscreen blend crosses the moving clip.
class AxonSearchControl extends StatelessWidget {
  const AxonSearchControl({
    super.key,
    required this.animation,
    required this.active,
    required this.selecting,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.onChanged,
    required this.onClose,
    required this.onCancelSelection,
  });

  final Animation<double> animation;
  final bool active;
  final bool selecting;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;
  final VoidCallback onCancelSelection;

  static const _side = 48.0;

  @override
  Widget build(BuildContext context) {
    final ink = CortexGlass.ink;
    final close = MaterialLocalizations.of(context).closeButtonTooltip;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth.clamp(_side, 560.0).toDouble();
        return Align(
          alignment: Alignment.centerRight,
          heightFactor: 1,
          child: AnimatedBuilder(
            animation: animation,
            // Keep the full-size editor mounted even with a closed clip.
            // Requesting focus on it is what starts the opening animation.
            child: CortexSearchBar(
              embedded: true,
              controller: controller,
              focusNode: focusNode,
              hintText: hint,
              onChanged: onChanged,
            ),
            builder: (context, editor) {
              final t = Curves.easeInOutCubic.transform(animation.value);
              final reveal = const Interval(.22, .95).transform(t);
              final x = selecting ? 1.0 : animation.value;
              return SizedBox(
                height: _side,
                width: _side + (width - _side) * t,
                child: Material(
                  color: CortexGlass.panel,
                  animationDuration: Duration.zero,
                  shape: StadiumBorder(side: BorderSide(color: CortexGlass.line)),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      Positioned(
                        right: _side,
                        width: width - _side,
                        top: 0,
                        bottom: 0,
                        child: ExcludeSemantics(
                          excluding: !active,
                          child: IgnorePointer(
                            ignoring: !active,
                            child: Opacity(opacity: reveal, child: editor),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        width: _side,
                        height: _side,
                        child: IconButton(
                          tooltip: active || selecting ? close : hint,
                          onPressed: active
                              ? onClose
                              : selecting
                              ? onCancelSelection
                              : () => focusNode.requestFocus(),
                          icon: Stack(
                            alignment: Alignment.center,
                            children: [
                              Opacity(
                                opacity: (1.4 * (1 - x)).clamp(0.0, 1.0),
                                child: VertexIcon(
                                  Icons.search_rounded,
                                  size: 22,
                                  color: ink,
                                ),
                              ),
                              Transform.rotate(
                                angle: (x - 1) * .785398,
                                child: Opacity(
                                  opacity: (1.4 * x).clamp(0.0, 1.0),
                                  child: VertexIcon(
                                    Icons.close,
                                    size: 20,
                                    color: ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
