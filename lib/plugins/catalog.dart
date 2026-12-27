import 'package:cortex/brand/refresh.dart';
import 'package:cortex/app.dart';
import 'package:cortex/overflow.dart';

import 'dart:ui' as ui;

import 'package:cortex/search_results.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/search_bar.dart';
import 'package:cortex/plugins/categories.dart';
import 'package:cortex/loading.dart';
import 'package:shimmer/shimmer.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/screen.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/appbar.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'dart:convert';
import 'dart:math' as math;

import 'package:cortex/design.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/navigation.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'client.dart';
import 'grants.dart';
import 'model.dart';

part 'connection.dart';
part 'picker.dart';

part 'catalog/icons.dart';
part 'catalog/tiles.dart';

AppLocalizations _l(BuildContext context) => AppLocalizations.of(context)!;
Color get _ink => CortexGlass.ink;
Color get _muted => _ink.withValues(alpha: .65);
Duration _duration(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : CortexDesign.motion;

Future<void> _login(BuildContext context) => openLoginSheet(context);

class PluginPage extends StatefulWidget {
  const PluginPage({super.key, required this.api});
  final PluginApi api;
  static void open(BuildContext context) {
    FocusManager.instance.primaryFocus?.unfocus();
    final uid = PluginClient.signedIn;
    if (uid == null) {
      _login(context);
      return;
    }
    context.findAncestorStateOfType<MainScreenState>()?.openPlugins(uid);
  }

  @override
  State<PluginPage> createState() => _PluginPageState();
}

// Keep one short-lived catalog in memory, tied to the live account.
PluginCatalog? _warm;
Timer? _expiry;
StreamSubscription<bool>? _warmSession;
void _releaseWarm({bool dispose = true}) {
  _expiry?.cancel();
  _warmSession?.cancel();
  if (dispose) _warm?.dispose();
  _warm = null;
}

void _remember(PluginCatalog model) {
  _releaseWarm();
  _warm = model;
  _expiry = Timer(const Duration(minutes: 3), _releaseWarm);
  _warmSession = model.api.session.listen((valid) {
    if (!valid && identical(_warm, model)) _releaseWarm();
  });
}

void warmPluginCatalog(String language) {
  final uid = PluginClient.signedIn;
  if (uid == null || _warm != null) return;
  final api = PluginClient(uid);
  final model = PluginCatalog(api, language, prepare: _Logo.prepare);
  _remember(model);
  unawaited(model.load());
}

int pluginSkeletonRows(double height, double rowHeight, {bool more = false}) {
  final rows = math.max(1, (height / rowHeight).ceil());
  return more ? (rows + 1) ~/ 2 : rows;
}

class _PluginPageState extends State<PluginPage> {
  late final PluginCatalog catalog;
  late final StreamSubscription<bool> session;
  final search = TextEditingController();
  final scroll = ScrollController();
  Timer? debounce;
  bool initialized = false, ended = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    final lang = Localizations.localeOf(context).languageCode;
    final warm = _warm;
    if (widget.api is PluginClient &&
        warm != null &&
        warm.language == lang &&
        warm.api.uid == widget.api.uid &&
        warm.api.current &&
        !warm.failed) {
      catalog = warm;
      _releaseWarm(dispose: false);
      if (catalog.search.isNotEmpty || catalog.category.isNotEmpty) {
        unawaited(catalog.load(query: '', filter: ''));
      }
    } else {
      catalog = PluginCatalog(widget.api, lang, prepare: _Logo.prepare)..load();
    }
    session = widget.api.session.listen((current) {
      if (mounted && !current) setState(() => ended = true);
    });
  }

  @override
  void dispose() {
    session.cancel();
    debounce?.cancel();
    if (widget.api is PluginClient &&
        !ended &&
        catalog.ready &&
        !catalog.loading &&
        !catalog.failed &&
        widget.api.current) {
      _remember(catalog);
    } else {
      catalog.dispose();
    }
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _filter({String category = '', bool typing = false}) {
    debounce?.cancel();
    if (catalog.loading &&
        catalog.search == search.text.trim() &&
        catalog.category == category) {
      return;
    }
    if (!catalog.loading &&
        !catalog.failed &&
        catalog.ready &&
        catalog.displayedQuery == search.text.trim() &&
        catalog.displayedCategory == category) {
      return;
    }
    void run() => catalog.load(query: search.text.trim(), filter: category);
    if (typing) {
      catalog.invalidateSearch();
      debounce = Timer(const Duration(milliseconds: 210), run);
    } else {
      run();
    }
  }

  Future<void> _details(Plugin plugin) async {
    if (catalog.accountsUnavailable) return;
    FocusScope.of(context).unfocus();
    final before = catalog.installed[plugin.slug];
    await _showConnection(context, catalog, plugin);
    // Permission saves, disconnects and completed links already reconciled the
    // account. A second request may fail or return an older provider snapshot.
    if (mounted && widget.api.current && identical(before, catalog.installed[plugin.slug])) {
      try {
        await catalog.refreshAccounts();
      } catch (_) {
        if (mounted) {
          IntrovertNotificationService.show(
            context,
            _l(context).pluginsError,
            type: NotificationType.error,
          );
        }
      }
    }
  }

  Widget _chip(String title, bool active, VoidCallback tap) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 7),
    child: ChoiceChip(
      label: Text(title),
      onSelected: (_) => tap(),
      selected: active,
      selectedColor: _ink,
      backgroundColor: CortexGlass.fill,
      shape: const StadiumBorder(),
      side: BorderSide.none,
      labelStyle: TextStyle(
        color: active ? AppColors.background : _ink,
        fontSize: 13,
      ),
      showCheckmark: false,
    ),
  );

  Widget _retry(AppLocalizations l) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(l.pluginsError, textAlign: TextAlign.center),
      TextButton(
        onPressed: () => catalog.load(more: catalog.cursor != null),
        child: Text(l.retry),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final l = _l(context);
    if (ended) {
      return Scaffold(
        appBar: CortexAppBar(
          titleText: l.pluginsTitle,
          leadingMode: CortexLeadingMode.axon,
        ),
        body: Center(child: Text(l.loginToYourAccount)),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      extendBodyBehindAppBar: true,
      appBar: CortexAppBar(
        titleText: l.pluginsTitle,
        scrollController: scroll,
        leadingMode: CortexLeadingMode.axon,
      ),
      body: SafeArea(
        bottom: false, top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: CortexDesign.pageWidth),
            child: LayoutBuilder(
              builder: (context, constraints) => ListenableBuilder(
                listenable: catalog,
                builder: (context, _) {
                  final gutter = CortexDesign.gutter(constraints.maxWidth);
                  final width = constraints.maxWidth - gutter * 2;
                  final plugins = catalog.items.values.toList();
                  final skeleton =
                      catalog.loading && plugins.isEmpty;
                  final revision = (
                    plugins.length,
                    catalog.displayedQuery,
                    catalog.displayedCategory,
                    skeleton,
                    catalog.failed,
                  );
                  final cols =
                      MediaQuery.textScalerOf(context).scale(14) > 18 ||
                          width < 300
                      ? 1
                      : width >= 850
                      ? 3
                      : 2;
                  final all = catalog.category.isEmpty;
                  const searchGap = 16.0;
                  final bottom = MediaQuery.paddingOf(context).bottom;
                  return Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Positioned.fill(
                        child: ScrollFog(
                          scrollController: scroll,
                          topFogHeight: MediaQuery.sizeOf(context).height * .02,
                          bottomFogHeight: bottom + searchGap,
                          child: CortexRefresh(
                            onRefresh: () {
                              PluginClient.clearCatalog();
                              return catalog.load();
                            },
                            child: CustomScrollView(
                              controller: scroll,
                              physics: const AlwaysScrollableScrollPhysics(),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              slivers: [
                                SliverToBoxAdapter(
                                  child: SizedBox(
                                    height: MediaQuery.paddingOf(context).top,
                                  ),
                                ),
                                SliverPadding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: gutter,
                                  ),
                                  sliver: SliverToBoxAdapter(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        AnimatedSwitcher(
                                          duration: _duration(context),
                                          layoutBuilder: (current, previous) => Stack(
                                            alignment: AlignmentDirectional.centerStart,
                                            children: [
                                              for (final child in previous) IgnorePointer(child: child),
                                              if (current != null) current,
                                            ],
                                          ),
                                          child: SingleChildScrollView(
                                          key: ValueKey((catalog.categories.entries.join('|'), catalog.category)),
                                          scrollDirection: Axis.horizontal,
                                          child: Row(
                                            children: [
                                              _chip(
                                                l.pluginsAll,
                                                all,
                                                () => _filter(),
                                              ),
                                              for (final entry
                                                  in catalog.categories.entries)
                                                _chip(
                                                  pluginCategoryLabel(
                                                    l,
                                                    entry.value,
                                                  ),
                                                  catalog.category == entry.key,
                                                  () => _filter(
                                                    category: entry.key,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        ),
                                        const SizedBox(height: 12),
                                      ],
                                    ),
                                  ),
                                ),
                                if (catalog.accountsUnavailable && catalog.failed && plugins.isNotEmpty)
                                  SliverToBoxAdapter(child: _retry(l)),
                                SliverPadding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: gutter,
                                  ),
                                  sliver: SearchResults.sliver(
                                    revision,
                                    child: plugins.isEmpty && !skeleton
                                        ? SliverFillRemaining(
                                            hasScrollBody: false,
                                            child: Padding(
                                              padding: EdgeInsets.only(bottom: bottom + 88),
                                              child: Center(
                                              child: Column(
                                                key: const ValueKey('plugin-empty'),
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  VertexIcon(
                                                    Icons.extension_outlined,
                                                    size: 82,
                                                    color: _ink.withValues(alpha: .15),
                                                    semanticLabel: l.pluginsEmpty,
                                                  ),
                                                  if (catalog.failed) ...[
                                                    const SizedBox(height: 8),
                                                    _retry(l),
                                                  ],
                                                ],
                                              )),
                                            ),
                                          )
                                        : skeleton
                                        ? SliverLayoutBuilder(
                                            builder: (_, viewport) => SliverToBoxAdapter(
                                              child: _loadingCards(
                                                cols,
                                                width / cols < 240,
                                                viewport.viewportMainAxisExtent -
                                                    viewport.precedingScrollExtent,
                                              ),
                                            ),
                                          )
                                        : SliverList.builder(
                                            itemCount: (plugins.length / cols)
                                                .ceil(),
                                            itemBuilder: (context, row) => Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                for (
                                                  int i = 0;
                                                  i < cols;
                                                  i++
                                                ) ...[
                                                  if (i > 0)
                                                    const SizedBox(width: 18),
                                                  Expanded(
                                                    child:
                                                        row * cols + i >=
                                                            plugins.length
                                                        ? const SizedBox.shrink()
                                                        : _tile(
                                                            plugins[row * cols +
                                                                i],
                                                            width / cols < 240,
                                                          ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                  ),
                                ),
                                if (plugins.isNotEmpty && !catalog.accountsUnavailable &&
                                    (catalog.moreLoading || catalog.failed || catalog.cursor != null))
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(horizontal: gutter),
                                      child: CortexSwap(
                                        child: Center(
                                          key: ValueKey((
                                            catalog.moreLoading,
                                            catalog.failed,
                                            catalog.cursor,
                                          )),
                                          child: catalog.moreLoading
                                              ? _loadingCards(
                                                  cols,
                                                  width / cols < 240,
                                                  constraints.maxHeight,
                                                  more: true,
                                                )
                                              : catalog.failed
                                              ? _retry(l)
                                              : TextButton(
                                                  onPressed: () => catalog.load(more: true),
                                                  child: Text(l.pluginsMore),
                                                ),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (plugins.isNotEmpty) SliverToBoxAdapter(child: SizedBox(height: bottom + 100)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: gutter,
                        right: gutter,
                        bottom: bottom + searchGap,
                        child: CortexSearchBar(
                          key: IntrovertNotificationService.pluginsSearch,
                          controller: search,
                          hintText: l.pluginsSearch,
                          onChanged: (_) =>
                              _filter(typing: true, category: catalog.category),
                          onClear: () => _filter(category: catalog.category),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
