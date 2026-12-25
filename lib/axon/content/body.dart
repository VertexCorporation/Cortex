part of '../content.dart';

extension _AxonContentBody on AxonContent {
  Widget _buildBody(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final screenWidth = referenceWidth;

    final inboxViewModel = context.watch<InboxViewModel>();

    final mobile = CortexDesign.compactMenu(MediaQuery.sizeOf(context));
    if (mobile) return _mobile(context);

    context.select<ConversationProvider, String?>((p) => p.conversationID);

    final (isUserStateReady, isAnonymous, isSubscribed, shouldShowSpecialOfferEntryPoint, hasFreeTrial) =
        _watchAccount(context);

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
