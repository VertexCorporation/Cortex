import 'package:cortex/search_results.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/design.dart';
// lib/axon/widgets/list.dart

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:provider/provider.dart';

// Logic & Data
import 'package:cortex/axon/inbox/logic/general.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/l10n/app_localizations.dart';

// Components
import 'package:cortex/axon/inbox/empty.dart';
import 'package:cortex/axon/inbox/tile/view.dart';
import 'package:cortex/axon/widgets/search.dart';
import 'package:cortex/axon/inbox/logic/search_hit.dart';

import '../../main.dart';

import 'package:shimmer/shimmer.dart';

import '../../app.dart';
import '../../fog.dart';
import '../../notifications/introvert.dart';

class AxonConversationList extends StatefulWidget {
  final Widget? header;
  final double referenceWidth;
  final double screenHeight;
  final ScrollController scrollController;
  final bool isSearchActive;
  final TextEditingController searchController;

  const AxonConversationList({
    super.key,
    this.header,
    required this.referenceWidth,
    required this.screenHeight,
    required this.scrollController,
    required this.isSearchActive,
    required this.searchController,
  });

  @override
  State<AxonConversationList> createState() => _AxonConversationListState();
}

class _AxonConversationListState extends State<AxonConversationList>
    with SingleTickerProviderStateMixin {
  late final _move =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 200),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {
            _rows.clear();
          });
        }
      });
  final _rows = <({String id, bool outgoing, bool moving, bool pinned})>[];
  final _beforeMove = <String, bool>{};
  final _pinState = <String, bool>{};
  void _track(List<String> ids, InboxViewModel vm, {bool animate = false}) {
    final pins = {
      for (final id in ids) id: vm.conversationManagers[id]?.isStarred == true,
    };
    // The tile has already collapsed. Replaying it as an outgoing move
    // would restore its full height and animate the next row a second time.
    if (animate && _displayedIds.any((id) =>
        !pins.containsKey(id) && vm.conversationManagers[id]?.isDeleted == true)) {
      animate = false;
      _move.stop();
    }
    final changed = ids
        .where((id) => _pinState.containsKey(id) && _pinState[id] != pins[id])
        .toSet();
    _beforeMove
      ..clear()
      ..addAll(_pinState);
    // A new reply moves only the most recent unpinned conversation.
    // The same outgoing/incoming transition also handles a new first row.
    if (animate && changed.isEmpty && vm.appliedQuery.isEmpty) {
      final first = ids.where((id) => pins[id] == false).firstOrNull;
      if (first != null && _displayedIds.indexOf(first) != ids.indexOf(first)) {
        changed.add(first);
      }
    }
    _rows.clear();
    if (animate &&
        changed.isNotEmpty &&
        !MediaQuery.disableAnimationsOf(context)) {
      final old = _displayedIds;
      // Keep stationary rows once. The source and destination share one clock.
      var i = 0, j = 0;
      while (i < old.length || j < ids.length) {
        if (i < old.length &&
            (changed.contains(old[i]) || !pins.containsKey(old[i]))) {
          final id = old[i++];
          _rows.add((
            id: id,
            outgoing: true,
            moving: true,
            pinned: pins[id] ?? false,
          ));
        } else if (j < ids.length &&
            (changed.contains(ids[j]) || !_pinState.containsKey(ids[j]))) {
          final id = ids[j++];
          _rows.add((id: id, outgoing: false, moving: true, pinned: pins[id]!));
        } else if (i < old.length && j < ids.length && old[i] == ids[j]) {
          final id = ids[j++];
          i++;
          _rows.add((id: id, outgoing: false, moving: false, pinned: false));
        } else {
          _rows.clear();
          break;
        }
      }
      if (_rows.isNotEmpty) _move.forward(from: 0);
    }
    _pinState
      ..clear()
      ..addAll(pins);
  }

  Widget _row(
    BuildContext context,
    int index,
    InboxViewModel vm,
    AppLocalizations l,
  ) {
    if (_rows.isEmpty) return _conversation(context, index, vm, l);
    final r = _rows[index];
    final child = _conversation(
      context,
      index,
      vm,
      l,
      rowId: r.id,
      wasStarred: r.moving ? _beforeMove[r.id] : null,
    );
    if (!r.moving) return child;
    return IgnorePointer(
      key: ValueKey((r.id, r.outgoing)),
      child: AnimatedBuilder(
        animation: _move,
        child: child,
        builder: (_, c) {
          final t = _move.value;
          final h = Curves.easeInOutCubic.transform(t);
          final fade = (r.outgoing ? 1 - t * 2 : t * 2 - 1).clamp(0.0, 1.0);
          return Align(
            heightFactor: r.outgoing ? 1 - h : h,
            alignment: Alignment.topCenter,
            child: FractionalTranslation(
              translation: Offset(
                0,
                (r.pinned ? -1 : 1) * (r.outgoing ? 1 : -1) * .32 * (1 - fade),
              ),
              child: Opacity(opacity: fade, child: c),
            ),
          );
        },
      ),
    );
  }

  List<String> _displayedIds = [];
  InboxViewModel? _viewModel;
  int _currentLimit = 15;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _viewModel = context.read<InboxViewModel>();
      _viewModel!.addListener(_onViewModelUpdate);

      widget.scrollController.addListener(_onScroll);

      if (_viewModel!.conversations.isNotEmpty) {
        setState(() {
          _updateDisplayedIds(_viewModel!.conversations);
        });
      }
    });
  }

  void _onScroll() {
    if (!widget.scrollController.hasClients) return;

    // Load more when user scrolls near the bottom
    if (widget.scrollController.position.pixels >=
        widget.scrollController.position.maxScrollExtent - 200) {
      if (_viewModel == null) return;

      final newIds = _viewModel!.conversations;
      if (_currentLimit < newIds.length) {
        setState(() {
          _currentLimit += 15;
          _updateDisplayedIds(newIds);
        });
      }
    }
  }

  @override
  void dispose() {
    _move.dispose();
    widget.scrollController.removeListener(_onScroll);
    _viewModel?.removeListener(_onViewModelUpdate);
    super.dispose();
  }

  void _onViewModelUpdate() {
    if (!mounted) return;
    _checkForUpdates();
  }

  void _updateDisplayedIds(List<String> newIds) {
    _track(newIds.take(_currentLimit).toList(), _viewModel!);
    if (newIds.length > _currentLimit) {
      _displayedIds = newIds.sublist(0, _currentLimit);
    } else {
      _displayedIds = List.from(newIds);
    }
  }

  void _checkForUpdates() {
    final vm = context.read<InboxViewModel>();
    final newIds = vm.conversations;

    List<String> newDisplayed;
    if (newIds.length > _currentLimit) {
      newDisplayed = newIds.sublist(0, _currentLimit);
    } else {
      newDisplayed = List.from(newIds);
    }

    if (_areListsEqual(_displayedIds, newDisplayed)) {
      for (final id in newDisplayed) {
        _pinState[id] = vm.conversationManagers[id]?.isStarred == true;
      }
      return;
    }

    setState(() {
      _track(newDisplayed, vm, animate: true);
      _displayedIds = newDisplayed;
    });
  }

  bool _areListsEqual(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final (session, query) = context.select<InboxViewModel, (int, String)>(
      (vm) => (vm.searchSession, vm.appliedQuery),
    );
    return SearchResults(
      (
        query,
        _displayedIds.isEmpty,
        context.select<InboxViewModel, bool>((vm) => vm.isLoading),
      ),
      key: ValueKey(session),
      child: _results(context, query),
    );
  }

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

/// PERFORMANCE: Plain skeleton tile without its own Shimmer wrapper.
/// The parent wraps all tiles in a single Shimmer.fromColors to avoid
/// creating 8 independent AnimationControllers.
class _SkeletonTilePlain extends StatelessWidget {
  final double referenceWidth;
  final double screenHeight;

  const _SkeletonTilePlain({
    required this.referenceWidth,
    required this.screenHeight,
  });

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    // 1. Margins
    final double marginV = screenHeight * 0.003;
    final double marginH = referenceWidth * 0.01;

    // 2. Padding (Inner)
    final double innerPaddingV = screenHeight * 0.012;

    // 3. Avatar Size
    final double avatarSize = referenceWidth * 0.072;

    // 4. Border Radius
    final double borderRadius = referenceWidth * 0.03;

    // 5. Total Height = Avatar + (InnerPadding * 2)
    final double contentHeight = avatarSize + (innerPaddingV * 2);

    return Container(
      height: contentHeight,
      margin: EdgeInsets.symmetric(horizontal: marginH, vertical: marginV),
      decoration: BoxDecoration(
        color: AppColors.secondaryColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Row(
        children: [
          SizedBox(width: referenceWidth * 0.03),
          Container(
            width: avatarSize,
            height: avatarSize,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: referenceWidth * 0.03),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: double.infinity,
                  height: referenceWidth * 0.035,
                  color: Colors.white,
                  margin: EdgeInsets.only(right: referenceWidth * 0.15),
                ),
              ],
            ),
          ),
          SizedBox(width: referenceWidth * 0.03),
        ],
      ),
    );
  }
}
