import 'package:shimmer/shimmer.dart';
import 'package:cortex/search_results.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/search_bar.dart';
import 'package:cortex/plugins/categories.dart';
import 'package:cortex/loading.dart';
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

import 'client.dart';
import 'grants.dart';
import 'model.dart';

part 'connection.dart';
part 'picker.dart';

AppLocalizations _l(BuildContext context) => AppLocalizations.of(context)!;
Color get _ink => CortexGlass.ink;
Color get _muted => _ink.withValues(alpha: .65);
Duration _duration(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : CortexDesign.motion;

Future<void> _login(BuildContext context) => openLoginSheet(context);

// Store only public logo bytes, never account data or authentication headers.
class _Logo {
  _Logo(this.bytes, this.vector);
  final Uint8List bytes;
  final bool vector;
  static final _failed = <String>{};
  static final _ready = <String, _Logo>{};
  static final _pending = <String, Future<_Logo?>>{};
  static final _http = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 4),
      receiveTimeout: const Duration(seconds: 5),
    ),
  );
  static Future<_Logo?> load(String url) {
    if (_pending.length >= 160 && !_pending.containsKey(url)) {
      final oldest = _pending.keys.first;
      _pending.remove(oldest);
      _ready.remove(oldest);
      _failed.remove(oldest);
    }
    return _pending.putIfAbsent(url, () async {
      final token = CancelToken();
      final logo = await _read(url, token).timeout(
        const Duration(seconds: 8),
        onTimeout: () {
          token.cancel();
          return null;
        },
      );
      if (_pending.containsKey(url)) {
        if (logo == null) {
          _failed.add(url);
        } else {
          _ready[url] = logo;
        }
      }
      return logo;
    });
  }

  static Future<_Logo?> _read(String url, CancelToken token) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    try {
      final response = await _http.get<ResponseBody>(
        url,
        cancelToken: token,
        options: Options(responseType: ResponseType.stream),
      );
      final data = BytesBuilder(copy: false);
      await for (final chunk in response.data!.stream) {
        if (data.length + chunk.length > 1048576) return null;
        data.add(chunk);
      }
      final bytes = data.takeBytes();
      final vector = utf8
          .decode(bytes.take(512).toList(), allowMalformed: true)
          .contains('<svg');
      if (vector) {
        final loader = SvgBytesLoader(bytes);
        await svg.cache.putIfAbsent(
          loader.cacheKey(null),
          () => loader.loadBytes(null),
        );
      } else {
        final provider = ResizeImage.resizeIfNeeded(
          192,
          null,
          MemoryImage(bytes),
        );
        final stream = provider.resolve(ImageConfiguration.empty);
        final ready = Completer<void>();
        final listener = ImageStreamListener(
          (info, _) {
            info.dispose();
            if (!ready.isCompleted) ready.complete();
          },
          onError: (Object e, StackTrace? st) {
            if (!ready.isCompleted) ready.completeError(e);
          },
        );
        try {
          stream.addListener(listener);
          await ready.future.timeout(const Duration(seconds: 4));
        } finally {
          stream.removeListener(listener);
        }
      }
      return _Logo(bytes, vector);
    } catch (_) {
      return null;
    }
  }

  static Future<void> prepare(Iterable<Plugin> plugins) async {
    for (final plugin in plugins) {
      if (_activityIcons.length >= 160) _activityIcons.remove(_activityIcons.keys.first);
      _activityIcons[plugin.name] = Plugin(plugin.slug, plugin.name, logo: plugin.logo);
    }
    final urls = plugins
        .map((p) => p.logo)
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .toSet();
    // Retry failed icons only on a new catalog request, never on rebuild.
    for (final url in urls) {
      if (_failed.remove(url)) _pending.remove(url);
    }
    await Future.wait(urls.map(load));
  }
}

// Public branding only. Never retain credentials or connected account IDs.
final _activityIcons = <String, Plugin>{};
Widget pluginActivityIcon(String step) {
  final name = step.substring(7).split(' · ').first;
  return PluginIcon(_activityIcons[name] ?? Plugin('', name), size: 24);
}

class PluginIcon extends StatelessWidget {
  const PluginIcon(this.plugin, {super.key, this.size = 40});
  final Plugin plugin;
  final double size;
  @override
  Widget build(BuildContext context) {
    final url = plugin.logo;
    final fallback = VertexIcon(
      Icons.extension_outlined,
      color: _muted,
      size: size * .56,
    );
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .16),
      decoration: BoxDecoration(
        color: CortexGlass.raised,
        borderRadius: BorderRadius.circular(size * .29),
      ),
      child: url == null || url.isEmpty
          ? fallback
          : FutureBuilder<_Logo?>(
              key: ValueKey(url),
              initialData: _Logo._ready[url],
              future: _Logo.load(url),
              builder: (context, result) {
                final image = result.data;
                if (image == null) return fallback;
                return image.vector
                    ? SvgPicture.memory(
                        image.bytes,
                        errorBuilder: (_, _, _) => fallback,
                      )
                    : Image.memory(
                        image.bytes,
                        cacheWidth: 192,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => fallback,
                      );
              },
            ),
    );
  }
}

class _Glass extends StatelessWidget {
  const _Glass(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(CortexDesign.cardRadius);
    return GlassClip(
      radius: corners,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CortexGlass.fill,
          borderRadius: corners,
          border: Border.all(color: CortexGlass.line),
        ),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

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

class _PluginPageState extends State<PluginPage> {
  late final PluginCatalog catalog;
  late final StreamSubscription<bool> session;
  final search = TextEditingController();
  final scroll = ScrollController();
  Timer? debounce;
  bool initialized = false, onlyInstalled = false, ended = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    catalog = PluginCatalog(
      widget.api,
      Localizations.localeOf(context).languageCode,
      prepare: _Logo.prepare,
    )..load();
    session = widget.api.session.listen((current) {
      if (mounted && !current) setState(() => ended = true);
    });
  }

  @override
  void dispose() {
    session.cancel();
    debounce?.cancel();
    catalog.dispose();
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _filter({
    String category = '',
    bool installed = false,
    bool typing = false,
  }) {
    debounce?.cancel();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => onlyInstalled = installed);
    if (installed) return;
    if (!catalog.loading &&
        !catalog.failed &&
        catalog.items.isNotEmpty &&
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
    FocusScope.of(context).unfocus();
    await _showConnection(context, catalog, plugin);
    if (mounted && widget.api.current) {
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
      side: BorderSide(color: CortexGlass.line),
      labelStyle: TextStyle(
        color: active ? AppColors.background : _ink,
        fontSize: 13,
      ),
      showCheckmark: false,
    ),
  );

  Widget _tile(Plugin plugin, bool compact, {bool skeleton = false}) {
    final l = _l(context);
    final linked = catalog.installed[plugin.slug];
    final status = linked == null
        ? catalog.disconnected.contains(plugin.slug)
              ? '↻ ${l.pluginsConnect}'
              : '＋ ${l.pluginsConnect}'
        : switch (linked.permission) {
            'off' => l.pluginsOff,
            'ask' => '✓ ${l.pluginsAsk}',
            'read_only' => '✓ ${l.pluginsRead}',
            _ => l.pluginsConnected,
          };
    Widget line(Widget text, {double width = 1}) => !skeleton
        ? text
        : Stack(
            children: [
              Visibility(
                visible: false,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: text,
              ),
              Positioned.fill(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: width,
                    heightFactor: .66,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );

    final installed = catalog.installed.containsKey(plugin.slug);
    return Semantics(
      button: true,
      label: installed ? _l(context).pluginsConnected : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: skeleton ? null : () => _details(linked ?? plugin),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              skeleton
                  ? Container(
                      width: compact ? 34 : 44,
                      height: compact ? 34 : 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(
                          (compact ? 34 : 44) * .29,
                        ),
                      ),
                    )
                  : PluginIcon(plugin, size: compact ? 34 : 44),
              SizedBox(width: compact ? 8 : 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: line(
                            Text(
                              plugin.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _ink,
                                fontWeight: FontWeight.w600,
                                fontSize: compact ? 14 : 16,
                              ),
                            ),
                            width: .8,
                          ),
                        ),
                        const SizedBox(width: 4),
                        skeleton
                            ? const SizedBox.square(dimension: 20)
                            : VertexIcon(
                                installed
                                    ? Icons.more_horiz
                                    : Icons.add_rounded,
                                color: _ink,
                                size: 20,
                              ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    line(
                      Text(
                        status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _ink,
                        ),
                      ),
                      width: .65,
                    ),
                    const SizedBox(height: 4),
                    if (skeleton)
                      for (final width in [1.0, .92, .62])
                        line(
                          Text(
                            ' ',
                            style: TextStyle(
                              fontSize: compact ? 12 : 13,
                              height: 1.35,
                            ),
                          ),
                          width: width,
                        )
                    else
                      Text(
                        '${plugin.description.isEmpty ? plugin.categories.values.map((v) => pluginCategoryLabel(_l(context), v)).join(' · ') : plugin.description}\n\n',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _muted,
                          fontSize: compact ? 12 : 13,
                          height: 1.35,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: CortexDesign.pageWidth),
            child: LayoutBuilder(
              builder: (context, constraints) => ListenableBuilder(
                listenable: catalog,
                builder: (context, _) {
                  final gutter = CortexDesign.gutter(constraints.maxWidth);
                  final width = constraints.maxWidth - gutter * 2;
                  final plugins =
                      (onlyInstalled
                              ? catalog.installed.values.where(
                                  (p) => p.matches(search.text.trim()),
                                )
                              : <String, Plugin>{
                                  if (catalog.displayedCategory.isEmpty &&
                                      catalog.displayedQuery.isEmpty)
                                    ...catalog.installed,
                                  ...catalog.items,
                                }.values)
                          .toList();
                  final skeleton =
                      catalog.loading && plugins.isEmpty && !onlyInstalled;
                  final revision = (
                    onlyInstalled,
                    onlyInstalled ? search.text : catalog.displayedQuery,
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
                  final all = !onlyInstalled && catalog.category.isEmpty;
                  return Stack(
                    children: [
                      ScrollFog(
                        scrollController: scroll,
                        topFogHeight: MediaQuery.sizeOf(context).height * .02,
                        bottomFogHeight: 92,
                        child: RefreshIndicator(
                          onRefresh: () => catalog.load(),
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
                                      SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: Row(
                                          children: [
                                            _chip(
                                              l.pluginsAll,
                                              all,
                                              () => _filter(),
                                            ),
                                            _chip(
                                              l.pluginsInstalled,
                                              onlyInstalled,
                                              () => _filter(installed: true),
                                            ),
                                            for (final entry
                                                in catalog.categories.entries)
                                              _chip(
                                                pluginCategoryLabel(
                                                  l,
                                                  entry.value,
                                                ),
                                                !onlyInstalled &&
                                                    catalog.category ==
                                                        entry.key,
                                                () => _filter(
                                                  category: entry.key,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                  ),
                                ),
                              ),
                              SliverPadding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: gutter,
                                ),
                                sliver: SearchResults.sliver(
                                  revision,
                                  child:
                                      plugins.isEmpty &&
                                          !skeleton &&
                                          !catalog.failed
                                      ? SliverToBoxAdapter(
                                          child: Padding(
                                            padding: const EdgeInsets.all(24),
                                            child: Center(
                                              child: Text(l.pluginsEmpty),
                                            ),
                                          ),
                                        )
                                      : SliverList.builder(
                                          itemCount: skeleton
                                              ? 8
                                              : (plugins.length / cols).ceil(),
                                          itemBuilder: (context, row) {
                                            final content = Row(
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
                                                    child: skeleton
                                                        ? _tile(
                                                            const Plugin(
                                                              "",
                                                              " ",
                                                            ),
                                                            width / cols < 240,
                                                            skeleton: true,
                                                          )
                                                        : row * cols + i >=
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
                                            );
                                            return skeleton
                                                ? ExcludeSemantics(
                                                    child: Shimmer.fromColors(
                                                      baseColor: _ink
                                                          .withValues(
                                                            alpha: .09,
                                                          ),
                                                      highlightColor: _ink
                                                          .withValues(
                                                            alpha: .2,
                                                          ),
                                                      child: content,
                                                    ),
                                                  )
                                                : content;
                                          },
                                        ),
                                ),
                              ),
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    22,
                                    18,
                                    22,
                                    115,
                                  ),
                                  child: Center(
                                    child: skeleton
                                        ? null
                                        : catalog.loading && !onlyInstalled
                                        ? const SizedBox(
                                            height: 128,
                                            child: CortexSkeleton(
                                              LoadingLayout.picker,
                                            ),
                                          )
                                        : catalog.failed
                                        ? Column(
                                            children: [
                                              Text(l.pluginsError),
                                              TextButton(
                                                onPressed: () => catalog.load(
                                                  more: catalog.cursor != null,
                                                ),
                                                child: Text(l.retry),
                                              ),
                                            ],
                                          )
                                        : !onlyInstalled &&
                                              catalog.cursor != null
                                        ? TextButton(
                                            onPressed: () =>
                                                catalog.load(more: true),
                                            child: Text(l.pluginsMore),
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 16,
                        left: gutter,
                        right: gutter,
                        child: CortexSearchBar(
                          controller: search,
                          hintText: l.pluginsSearch,
                          onChanged: (_) => _filter(
                            typing: true,
                            category: catalog.category,
                            installed: onlyInstalled,
                          ),
                          onClear: () => _filter(
                            category: catalog.category,
                            installed: onlyInstalled,
                          ),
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
