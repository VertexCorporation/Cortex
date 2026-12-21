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

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:cortex/axon/inbox/logic/general.dart';
import 'package:cortex/notifications/introvert.dart';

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
    final body = _buildBody(context);
    final selection =
        MediaQuery.sizeOf(context).width < 800 &&
        context.read<InboxViewModel>().isSelectionMode;
    return RepaintBoundary(child: selection ? AxonBody(child: body) : body);
  }

  Widget _mobile(BuildContext context) {
    final l = AppLocalizations.of(context)!;

    final ink = AppColors.primaryColor.inverted;
    final surface = AppColors.currentTheme == 'light'
        ? Colors.white
        : AppColors.background;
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
      (
        l.spaceTitle,
        shortcutAsset('space', 9),
        () => SpacePage.open(context),
      ),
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

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 18),
          GridView.count(
            shrinkWrap: true,
            primary: false,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            crossAxisCount: 3,
            mainAxisExtent: 78 + MediaQuery.textScalerOf(context).scale(14),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [for (final action in actions) shortcut(action)],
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
    );

    return Padding(
      // Ignore the outgoing composer IME, including the first launch frame.
      padding: EdgeInsets.only(
        bottom: isSearchActive ? MediaQuery.viewInsetsOf(context).bottom : 0,
      ),
      child: Stack(
        children: [
          AxonBody(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                  child: AnimatedBuilder(
                    animation: searchModeAnimation,
                    builder: (context, _) {
                      final t = Curves.easeInOutCubic.transform(
                        searchModeAnimation.value,
                      );
                      return LayoutBuilder(
                        builder: (context, box) => SizedBox(
                          height: 48,
                          child: Stack(
                            alignment: Alignment.centerRight,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: IgnorePointer(
                                  ignoring: isSearchActive,
                                  child: Opacity(
                                    opacity: (1 - t * 2).clamp(0, 1),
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
                              ),
                              SizedBox(
                                width: 48 + (box.maxWidth - 48) * t,
                                child: glassPill(
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: ClipRect(
                                          child: OverflowBox(
                                            alignment: Alignment.centerRight,
                                            minWidth: box.maxWidth - 48,
                                            maxWidth: box.maxWidth - 48,
                                            child: Opacity(
                                              opacity: t,
                                              child: IgnorePointer(
                                                ignoring: !isSearchActive,
                                                child: TextField(
                                                  controller: searchController,
                                                  focusNode: searchFocusNode,
                                                  onChanged: onSearchChanged,
                                                  style: TextStyle(color: ink),
                                                  decoration: InputDecoration(
                                                    filled: false,
                                                    border: InputBorder.none,
                                                    enabledBorder:
                                                        InputBorder.none,
                                                    focusedBorder:
                                                        InputBorder.none,
                                                    contentPadding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 18,
                                                        ),
                                                    hintText: l.searchHint,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox.square(
                                        dimension: 48,
                                        child: IconButton(
                                          tooltip: isSearchActive
                                              ? MaterialLocalizations.of(
                                                  context,
                                                ).closeButtonTooltip
                                              : l.searchHint,
                                          onPressed: isSearchActive
                                              ? onExitSearchTap
                                              : searchFocusNode.requestFocus,
                                          icon: AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 200,
                                            ),
                                            transitionBuilder: (child, a) =>
                                                FadeTransition(
                                                  opacity: a,
                                                  child: RotationTransition(
                                                    turns: Tween<double>(
                                                      begin: -.125,
                                                      end: 0,
                                                    ).animate(a),
                                                    child: child,
                                                  ),
                                                ),
                                            child: VertexIcon(
                                              isSearchActive
                                                  ? Icons.close
                                                  : Icons.search_rounded,
                                              key: ValueKey(isSearchActive),
                                              size: 22,
                                              color: ink,
                                            ),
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
                ),
                Expanded(
                  child: AxonConversationList(
                    header: AnimatedBuilder(
                      animation: searchModeAnimation,
                      child: header,
                      builder: (context, child) {
                        final t =
                            1 -
                            Curves.easeInOutCubic.transform(
                              searchModeAnimation.value,
                            );
                        return ClipRect(
                          child: Align(
                            heightFactor: t,
                            alignment: Alignment.bottomCenter,
                            child: IgnorePointer(
                              ignoring: isSearchActive,
                              child: Opacity(opacity: t, child: child),
                            ),
                          ),
                        );
                      },
                    ),
                    referenceWidth: referenceWidth,
                    screenHeight: MediaQuery.sizeOf(context).height,
                    scrollController: scrollController,
                    isSearchActive: isSearchActive,
                    searchController: searchController,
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
                ignoring: isSearchActive,
                child: FadeTransition(
                  opacity: ReverseAnimation(searchModeAnimation),
                  child: Row(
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
                                icon: CircleAvatar(
                                  radius: 16,
                                  backgroundColor: ink,
                                  foregroundColor: surface,
                                  foregroundImage:
                                      photo == null || photo.isEmpty
                                      ? null
                                      : NetworkImage(photo),
                                  child: Text(
                                    user.isAnonymous
                                        ? l.guest[0]
                                        : user.profileInitial,
                                  ),
                                ),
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
                                      child: Text(
                                        l.newChat,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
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
          ],
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final screenWidth = referenceWidth;

    final inboxViewModel = context.watch<InboxViewModel>();

    final mobile = MediaQuery.sizeOf(context).width < 800;
    if (mobile && !inboxViewModel.isSelectionMode) return _mobile(context);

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

            // 2-4. COLLAPSIBLE SECTION
            // PERFORMANCE: Consolidated from 9 implicit animations (3 sections
            // × AnimatedSlide+AnimatedOpacity+AnimatedSize) into 3 total.
            // This reduces from 9 independent AnimationControllers to 3.
            AnimatedSlide(
              offset: (isSearchActive || inboxViewModel.isSelectionMode)
                  ? const Offset(0, -0.3)
                  : Offset.zero,
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 100),
                opacity: (isSearchActive || inboxViewModel.isSelectionMode)
                    ? 0.0
                    : 1.0,
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 150),
                  curve: Curves.easeInOutCubic,
                  alignment: Alignment.topCenter,
                  child: (isSearchActive || inboxViewModel.isSelectionMode)
                      ? const SizedBox(width: double.infinity, height: 0)
                      : Column(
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
                                        color: const Color(0xFF333333),
                                        borderRadius: BorderRadius.circular(
                                          2.0,
                                        ),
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
                                            localizations.localeName == 'tr'
                                                ? 'Seçilenleri Sil?'
                                                : 'Delete Selected?',
                                            style: TextStyle(
                                              color: AppColors
                                                  .primaryColor
                                                  .inverted,
                                            ),
                                          ),
                                          content: Text(
                                            localizations.localeName == 'tr'
                                                ? 'Seçili ${inboxViewModel.selectedIDs.length} sohbeti silmek istediğinizden emin misiniz? Bu işlem geri alınamaz.'
                                                : 'Are you sure you want to delete the selected ${inboxViewModel.selectedIDs.length} chats? This action cannot be undone.',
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
                                                localizations.localeName == 'tr'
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
                                                Navigator.pop(dialogContext);
                                                inboxViewModel
                                                    .deleteSelectedConversations();
                                                Provider.of<
                                                      IntrovertNotificationService
                                                    >(context, listen: false)
                                                    .showNotification(
                                                      message:
                                                          localizations
                                                                  .localeName ==
                                                              'tr'
                                                          ? 'Seçili sohbetler silindi'
                                                          : 'Selected chats deleted',
                                                      type: NotificationType
                                                          .success,
                                                      isAxonMode: true,
                                                      axonWidth: referenceWidth,
                                                    );
                                              },
                                              child: const Text(
                                                'Sil',
                                                style: TextStyle(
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
                                color: const Color(0xFF333333),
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
            child: Material(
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
                highlightColor: AppColors.primaryColor.withValues(alpha: 0.05),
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
          ),

        // Login Button — bottom-left, shown only for anonymous users
        if (isUserStateReady && isAnonymous)
          Positioned(
            left: horizontalPadding,
            bottom: screenHeight * 0.03,
            child: Material(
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
                highlightColor: AppColors.primaryColor.withValues(alpha: 0.05),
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

                return Material(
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
                );
              },
            ),
          ),
      ],
    );
  }
}
