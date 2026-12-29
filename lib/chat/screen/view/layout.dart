part of '../view.dart';

extension _ChatViewStateLayout on ChatViewState {
  Widget _buildMainContent(
    bool isLoading,
    bool isEmpty,
    bool isVoiceMode,
    bool isVoiceExpanded,
  ) {
    // Voice Mode V2: the conversation STAYS visible in compact mode — the
    // orb floats above the composer over live chat. Only the fullscreen
    // expansion recedes it slightly, and the orb's own backdrop dims it.
    final targetScale = isVoiceMode && isVoiceExpanded ? 0.96 : 1.0;
    final targetOpacity = isVoiceMode && isVoiceExpanded ? 0.35 : 1.0;
    return AnimatedScale(
      scale: targetScale,
      duration: const Duration(milliseconds: 300),
      curve: isVoiceExpanded ? Curves.easeInBack : Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: targetOpacity,
        duration: const Duration(milliseconds: 300),
        child: AnimatedBuilder(
          animation: _combinedLayoutNotifier,
          builder: (context, _) {
            // Briefings are pure overlays: the message area reserves room for
            // the input panel only and lets a briefing draw on top of it, so
            // no briefing may ever shift the chat up. (The scroll-down button
            // still dodges a visible briefing via the combined height.)
            final bottomPadding =
                bottomPanelHeightNotifier.value +
                MediaQuery.paddingOf(context).bottom;
            if (isLoading) {
              return Padding(
                padding: EdgeInsets.only(
                  top: MediaQuery.paddingOf(context).top + kToolbarHeight + 10,
                  bottom: bottomPadding,
                ),
                child: const MessageListSkeleton(key: ValueKey('skeleton')),
              );
            }
            if (isEmpty) {
              return ChatEmptyState(
                key: const ValueKey('empty'),
                bottomPadding: bottomPadding,
              );
            }
            context.select<ConversationProvider, (String?, bool, bool)>((c) =>
                (c.conversationID, c.isWaitingForResponse, c.savingFlux));
            context.select<InputProvider, bool>((i) => i.isEditingMode || i.isVoiceRecording);
            final conversation = context.read<ConversationProvider>();
            final input = context.read<InputProvider>();
            final sync = context.watch<SyncController>();
            final id = conversation.conversationID;
            bool idle() => context.mounted && conversation.conversationID == id &&
                !conversation.isWaitingForResponse && !conversation.isLoadingMessages &&
                !conversation.savingFlux && !input.isEditingMode &&
                !input.isVoiceModeActive && !input.isVoiceRecording;
            final canSync = idle() && id != null && !isFluxId(id) &&
                SyncController.cloudAvailable && sync.isSignedIn &&
                sync.enabled && sync.syncChats && !sync.isBusy;
            return ChatPull(
              key: ValueKey(id),
              bottom: bottomPadding,
              label: AppLocalizations.of(context)!.newChat,
              onNew: !idle() ? null : () {
                if (idle()) mainScreenKey.currentState?.startNewConversation(closeSidebar: false, autoFocus: true);
              },
              onSync: !canSync ? null : () async {
                final reader = context.read<ReadService>();
                final sameAccount = sync.captureAccountGuard();
                bool current() => idle() && sameAccount();
                final ok = await sync.syncNow(openChat: id, stillIdle: current);
                if (!ok || !current()) return false;
                return reader.refreshSnapshot(id, current);
              },
              child: ChatMessageList(
                key: const ValueKey('list'),
                scrollController: scrollController,
                editService: editService,
                bottomPadding: bottomPadding,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBottomPanel(double bottomSafe) {
    // The composer STAYS MOUNTED in Voice Mode — the compact orb anchors to
    // its top edge (VoiceSessionOverlay tracks the live panel height), so it
    // must never slide away. The fullscreen expansion morphs the capsule
    // from inside the composer widgets themselves.
    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        top: false,
        bottom: true,
        child: NotificationListener<SizeChangedLayoutNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _updateBottomPanelHeight(),
            );
            return true;
          },
          child: SizeChangedLayoutNotifier(
            child: SizedBox(
              key: _bottomPanelKey,
              width: double.infinity,
              child: ChatInputPanel(
                editService: editService,
                scrollService: _scrollService,
                editPanelController: editPanelController,
                slideAnimation: slideAnimation,
                fadeAnimation: fadeAnimation,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBriefingOverlay(double bottomSafe, bool isVoiceMode) {
    // The briefing must track the panel's live height: opening edit mode
    // grows the panel over 300ms and SizeChangedLayoutNotifier reports every
    // frame, so this AnimatedBuilder keeps the briefing gliding up in
    // lockstep with the banner — reading the notifier once would freeze the
    // bottom offset at the last full rebuild and let the newly opened edit
    // banner slide straight under the briefing. Only the briefing moves:
    // the chat content keeps its own padding rule (see _buildMainContent).
    //
    // Voice Mode moves the briefing slightly DOWN and fades it out quickly
    // (instead of unmounting it cold): the panel slides under the composer
    // zone without ever colliding with it, and restores with the reverse
    // animation on exit. The shared premium funnel is wired once here for
    // every briefing the composer can show. The layout reserve is still
    // cleared instantly while voice mode is open (see build), so the
    // scroll-down button never dodges a phantom briefing.
    return AnimatedBuilder(
      animation: bottomPanelHeightNotifier,
      builder: (context, _) {
        return Positioned(
          left: CortexDesign.readingInset(MediaQuery.sizeOf(context).width),
          right: CortexDesign.readingInset(MediaQuery.sizeOf(context).width),
          bottom:
              bottomPanelHeightNotifier.value +
              bottomSafe +
              ChatViewState._briefingBottomOffset,
          child: IgnorePointer(
            ignoring: isVoiceMode,
            child: AnimatedSlide(
              offset: isVoiceMode ? const Offset(0, 0.22) : Offset.zero,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeIn,
              child: AnimatedOpacity(
                opacity: isVoiceMode ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 180),
                child: _BriefingOverlayWrapper(
                  onPremiumTap: () => openNextSubscriptionStep(context),
                  onVisibleHeightChanged: (h) {
                    // A briefing that is fading out under Voice Mode must not
                    // reserve layout space for its dying height.
                    if (isVoiceMode) return;
                    if (briefingVisibleHeightNotifier.value != h) {
                      briefingVisibleHeightNotifier.value = h;
                    }
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildScrollDownButton(
    bool isVoiceMode,
    double bottomSafe,
    double screenWidth,
    double screenHeight,
  ) {
    return AnimatedBuilder(
      animation: _combinedLayoutNotifier,
      builder: (context, _) {
        final combined =
            bottomPanelHeightNotifier.value +
            briefingVisibleHeightNotifier.value +
            ChatViewState._briefingBottomOffset +
            bottomSafe;
        return _scrollService.buildScrollDownButton(
          screenWidth: screenWidth,
          screenHeight: screenHeight,
          bottomPanelHeight: combined,
          showScrollDownButton: showScrollDownButtonNotifier.value,
          isKeyboardOpen: false,
          keyboardHeight: 0.0,
          slideOffset: isVoiceMode ? const Offset(0, 2) : Offset.zero,
        );
      },
    );
  }
}
