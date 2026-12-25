part of '../list.dart';

extension _AxonConversationListStateResults on _AxonConversationListState {
  Widget _results(BuildContext context, String query) {
    AppColors.watch(context);
    final localizations = AppLocalizations.of(context)!;
    // Use context.select to only rebuild when isLoading changes.
    final bool isLoading = context.select<InboxViewModel, bool>(
      (vm) => vm.isLoading,
    );

    final double horizontalPadding = widget.referenceWidth * 0.05;
    final bool showSkeletons = isLoading && _displayedIds.isEmpty;

    // Keep shortcuts accessible even with an empty or loading inbox.
    final header = widget.header;
    if (header != null && !(widget.isSearchActive && query.isNotEmpty)) {
      final vm = context.watch<InboxViewModel>();
      return ScrollFog(
        scrollController: widget.scrollController,
        topFogHeight: 42,
        scrollThreshold: 4,
        showBottom: false,
        child: ListView.builder(
          controller: widget.scrollController,
          padding: const EdgeInsets.only(bottom: 88),
          findChildIndexCallback: (key) {
            if (_rows.isNotEmpty || key is! ValueKey<String>) return null;
            final index = _displayedIds.indexOf(key.value);
            return index < 0 ? null : index + 1; // Header occupies index zero.
          },
          itemCount: _displayedIds.isEmpty
              ? 2
              : (_rows.isEmpty ? _displayedIds.length : _rows.length) + 1,
          itemBuilder: (context, index) => index == 0
              ? header
              : _displayedIds.isEmpty
              ? showSkeletons
                    ? const SizedBox(
                        height: 240,
                        child: CortexSkeleton(LoadingLayout.rows),
                      )
                    : const Padding(
                        padding: EdgeInsets.only(top: 48),
                        child: EmptyStateView(isForStarred: false),
                      )
              : _row(context, index - 1, vm, localizations),
        ),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
        return Stack(
          alignment: Alignment.topCenter,
          children: <Widget>[...previousChildren, ?currentChild],
        );
      },
      child: showSkeletons
          ? Shimmer.fromColors(
              key: const ValueKey('loading_skeletons'),
              baseColor: AppColors.secondaryColor,
              highlightColor: AppColors.tertiaryColor.withValues(alpha: 0.1),
              child: ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding * 0.5,
                  0,
                  horizontalPadding * 0.5,
                  0,
                ),
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 8,
                separatorBuilder: (context, index) => const SizedBox(height: 0),
                itemBuilder: (context, index) {
                  return _SkeletonTilePlain(
                    referenceWidth: widget.referenceWidth,
                    screenHeight: widget.screenHeight,
                  );
                },
              ),
            )
          : _buildListContent(
              localizations,
              context.read<InboxViewModel>(),
              horizontalPadding,
            ),
    );
  }

  Widget _buildListContent(
    AppLocalizations localizations,
    InboxViewModel inboxViewModel,
    double horizontalPadding,
  ) {
    final bool hasSearchText = inboxViewModel.appliedQuery.isNotEmpty;
    final bool isDeepSearch =
        widget.isSearchActive &&
        hasSearchText &&
        inboxViewModel.appliedQuery.length >= 2;

    final List<String> currentIds = inboxViewModel.conversations;
    final List<SearchHit> searchHits = inboxViewModel.searchHits;

    final bool isEmpty = isDeepSearch
        ? searchHits.isEmpty
        : (currentIds.isEmpty && _displayedIds.isEmpty);

    final bool showNoResults =
        widget.isSearchActive && hasSearchText && isEmpty;

    return Stack(
      key: const ValueKey('loaded_content'),
      children: [
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            child: isEmpty
                ? Center(
                    key: ValueKey(showNoResults ? 'no_results' : 'empty'),
                    child: showNoResults
                        ? _buildNoResultsFound(context, localizations)
                        : const EmptyStateView(isForStarred: false),
                  )
                : const SizedBox.shrink(key: ValueKey('not_empty')),
          ),
        ),
        Positioned.fill(
          child: ScrollFog(
            key: const ValueKey('list'),
            scrollController: widget.scrollController,
            topFogHeight: 15,
            bottomFogHeight: 30,
            showTop: true,
            showBottom: true,
            child: isDeepSearch
                ? ListView.builder(
                    controller: widget.scrollController,
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding * 0.5,
                      0,
                      horizontalPadding * 0.5,
                      0,
                    ),
                    itemCount: searchHits.length,
                    itemBuilder: (context, index) {
                      final hit = searchHits[index];
                      return SearchHitTile(
                        hit: hit,
                        onTap: () {
                          mainScreenKey.currentState?.closeAxon();
                          final manager = inboxViewModel
                              .conversationManagers[hit.conversationId];
                          if (manager != null) {
                            mainScreenKey.currentState?.openConversation(
                              manager,
                            );
                          }
                        },
                      );
                    },
                  )
                : ListView.builder(
                    controller: widget.scrollController,
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: true,
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding * 0.5,
                      0,
                      horizontalPadding * 0.5,
                      0,
                    ),
                    itemCount: _rows.isEmpty
                        ? _displayedIds.length
                        : _rows.length,
                    itemBuilder: (context, index) {
                      return _row(
                        context,
                        index,
                        inboxViewModel,
                        localizations,
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _conversation(
    BuildContext context,
    int index,
    InboxViewModel inboxViewModel,
    AppLocalizations localizations, {
    String? rowId,
    bool? wasStarred,
  }) {
    if (rowId == null && index >= _displayedIds.length) {
      return const SizedBox.shrink();
    }
    final id = rowId ?? _displayedIds[index];
    final manager = inboxViewModel.conversationManagers[id];

    if (manager == null) return const SizedBox.shrink();

    return AxonConversationTile(
      key: ValueKey(id),
      manager: manager,
      wasStarred: wasStarred,
      onDelete: () {
        inboxViewModel.deleteConversation(id);
      },
      onEdit: (newTitle) => inboxViewModel.editConversation(id, newTitle),
      onTogglePin: () async {
        bool success = await inboxViewModel.togglePinStatus(id);
        if (!success) {
          if (!context.mounted) return;
          Provider.of<IntrovertNotificationService>(
            context,
            listen: false,
          ).showNotification(
            message: localizations.pinLimitReached,
            type: NotificationType.error,
          );
        }
      },
    );
  }

  Widget _buildNoResultsFound(
    BuildContext context,
    AppLocalizations localizations,
  ) {
    return Padding(
      key: const ValueKey('no_results'),
      padding: EdgeInsets.only(
        top: widget.screenHeight * 0.05,
        left: widget.referenceWidth * 0.05,
        right: widget.referenceWidth * 0.05,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(
            'assets/icons/warning.svg',
            width: CortexDesign.icon,
            height: CortexDesign.icon,
            colorFilter: ColorFilter.mode(
              AppColors.tertiaryColor.withValues(alpha: 0.4),
              BlendMode.srcIn,
            ),
          ),
          SizedBox(height: widget.screenHeight * 0.02),
          Text(
            localizations.noFoundTitle,
            style: TextStyle(
              fontFamily: 'Inter',
              color: AppColors.primaryColor.inverted,
              fontSize: widget.referenceWidth * 0.045,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: widget.screenHeight * 0.008),
          Text(
            localizations.noFoundMessage,
            style: TextStyle(
              fontFamily: 'Inter',
              color: AppColors.tertiaryColor,
              fontSize: widget.referenceWidth * 0.038,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
