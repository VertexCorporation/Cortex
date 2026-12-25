part of '../content.dart';

extension _AxonContentMobile on AxonContent {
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
}
