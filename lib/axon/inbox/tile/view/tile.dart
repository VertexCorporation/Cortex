part of '../view.dart';

extension _AxonConversationTileStateTile on _AxonConversationTileState {
  Widget _buildTileContent() {
    // --- 1. Screen & Dynamic Sizing Logic ---

    final double screenWidth = MediaQuery.sizeOf(context).width;
    final double screenHeight = MediaQuery.sizeOf(context).height;

    // These tiles live in a narrow sidebar even on a large monitor.
    final outerPaddingV = (screenHeight * .003).clamp(2.0, 4.0);
    const outerPaddingH = 4.0;
    const innerPaddingV = 10.0;
    const innerPaddingH = 12.0;
    const borderRadius = 14.0;
    const avatarSize = 36.0;
    const fontSize = 15.0;
    const starIconSize = 18.0;
    const gapAvatarText = 12.0;
    const gapTextIcon = 6.0;

    // PERFORMANCE: Use context.select instead of context.watch to prevent
    // rebuilding ALL sidebar tiles on every stream chunk (~30fps).
    // We only need rebuilds when conversationID or selectedIndex actually changes.
    final generating = context.select<BackgroundTaskService, bool>(
      (bg) => bg.isActive(widget.manager.conversationID),
    ) || context.select<ConversationProvider, bool>(
      (p) => p.conversationID == widget.manager.conversationID && p.isWaitingForResponse,
    );
    final currentConversationId = context.select<ConversationProvider, String?>(
      (p) => p.conversationID,
    );

    // [FIX] Check if we are actually on the Chat tab (index 0).
    // If user is in Library (1) or News (2), the tile should NOT be highlighted
    // even if it matches the currentConversationId.
    final inboxViewModel = context.watch<InboxViewModel>();
    final isSelectionMode = inboxViewModel.isSelectionMode;
    final isSelected = inboxViewModel.selectedIDs.contains(
      widget.manager.conversationID,
    );

    final selectedTab = context.select<TabProvider, int>(
      (p) => p.selectedIndex,
    );
    final isActive =
        (selectedTab == 0) &&
        (currentConversationId == widget.manager.conversationID);
    final Color textColor = AppColors.primaryColor.inverted;

    if (CortexDesign.compactMenu(Size(screenWidth, screenHeight))) {
      final highlighted = _pressed || (isSelectionMode ? isSelected : isActive);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () {
          if (_panelController == null) _setPressed(false);
        },
        onTap: () {
          _setPressed(true);
          _releaseAfterTap();
          CortexHaptics.selectionClick();
          if (isSelectionMode) {
            inboxViewModel.toggleSelectConversation(
              widget.manager.conversationID,
            );
          } else {
            _openChat();
          }
        },
        onLongPressStart: isSelectionMode
            ? null
            : (details) {
                CortexHaptics.lightImpact();
                _setPressed(true);
                _showContextMenu(details.globalPosition);
              },
        child: AnimatedContainer(
          duration: Duration(milliseconds: highlighted ? 95 : 170),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: textColor.withValues(
              alpha: highlighted ? (_pressed ? 0.11 : 0.065) : 0,
            ),
          ),
          constraints: const BoxConstraints(minHeight: 44),
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: AxonMobileTitle(
            generating: generating,
            title: widget.manager.conversationTitle,
            starred: widget.manager.isStarred,
            wasStarred:widget.wasStarred,
            active: isActive,
            color: textColor,
          ),
        ),
      );
    }

    // In selection mode, we highlight selected tiles
    final Color targetBackgroundColor = _pressed
        ? textColor.withValues(alpha: 0.11)
        : isSelectionMode
        ? (isSelected
              ? AppColors.primaryColor.inverted.withValues(alpha: 0.08)
              : Colors.transparent)
        : (isActive
              ? AppColors.primaryColor.inverted.withValues(alpha: 0.05)
              : Colors.transparent);

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: outerPaddingV,
        horizontal: outerPaddingH,
      ),
      // --- 3. Animated Background Container ---
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: targetBackgroundColor,
          borderRadius: BorderRadius.circular(borderRadius),
          border: isSelectionMode && isSelected
              ? Border.all(
                  color: AppColors.senaryColor.withValues(alpha: 0.5),
                  width: 1.0,
                )
              : null,
        ),
        // Material is transparent to allow AnimatedContainer color to show,
        // but keeps InkWell functionality for ripples.
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(borderRadius),
          clipBehavior:
              Clip.hardEdge, // PERFORMANCE: hardEdge avoids saveLayer overhead
          child: InkWell(
            onTapDown: _onTapDown,
            onTapUp: _onTapUp,
            onTapCancel: _onTapCancel,
            splashColor: AppColors.primaryColor.inverted.withValues(alpha: 0.1),
            highlightColor: AppColors.primaryColor.inverted.withValues(
              alpha: 0.1,
            ),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: innerPaddingH,
                vertical: innerPaddingV,
              ),
              child: Row(
                children: [
                  if (isSelectionMode) ...[
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: EdgeInsets.only(right: gapAvatarText),
                      width: 20.0,
                      height: 20.0,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected
                            ? AppColors.primaryColor.inverted
                            : Colors.transparent,
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primaryColor.inverted
                              : AppColors.border.withValues(alpha: 0.5),
                          width: 2.0,
                        ),
                      ),
                      child: isSelected
                          ? VertexIcon(
                              Icons.check_rounded,
                              color: AppColors.primaryColor,
                              size: 15,
                            )
                          : null,
                    ),
                  ],
                  // Dynamic Avatar
                  TileAvatar(
                    imagePath: widget.manager.modelImagePath,
                    size: avatarSize,
                  ),

                  SizedBox(width: gapAvatarText),

                  Expanded(
                    child: AnimatedChatTitle(
                      generating: generating,
                      title: widget.manager.conversationTitle,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: isActive
                            ? textColor
                            : textColor.withValues(alpha: .85),
                        fontSize: fontSize,
                        fontWeight: isActive
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  SizedBox(width: gapTextIcon),

                  // Dynamic progress indicator (Background Task Indicator)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    switchInCurve: Curves.easeOutBack,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder:
                        (Widget child, Animation<double> animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(
                              scale: animation,
                              child: child,
                            ),
                          );
                        },
                    child:
                        context.select<BackgroundTaskService, bool>(
                          (bg) => bg.isActive(widget.manager.conversationID),
                        )
                        ? _BackgroundProgressIndicator(
                            key: const ValueKey('background_progress'),
                            size: starIconSize * 1.08,
                          )
                        : const SizedBox.shrink(
                            key: ValueKey('no_background_progress'),
                          ),
                  ),

                  if (widget.manager.isStarred) SizedBox(width: gapTextIcon),

                  // Dynamic Star Icon
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder:
                        (Widget child, Animation<double> animation) {
                          return ScaleTransition(
                            scale: animation,
                            child: child,
                          );
                        },
                    child: widget.manager.isStarred
                        ? VertexIcon(
                            Icons.push_pin,
                            key: const ValueKey('star'),
                            size: CortexDesign.icon,
                            color: AppColors.action,
                          )
                        : SizedBox.shrink(key: const ValueKey('empty')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
