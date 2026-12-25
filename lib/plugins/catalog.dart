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
  _Logo(this.bytes, this.vector, this.luminance);
  final double? luminance;
  Color? frame(Color surface) {
    final l = luminance;
    if (l == null) return null;
    final bg = surface.computeLuminance();
    if ((math.max(l, bg) + .05) / (math.min(l, bg) + .05) >= 3) return null;
    final accent = AppColors.action;
    final a = accent.computeLuminance();
    return (math.max(a, bg) + .05) / (math.min(a, bg) + .05) >= 3
        ? accent
        : AppColors.primaryColor.inverted;
  }

  static Future<double?> _sample(Uint8List bytes, bool svgImage) async {
    ui.Image? thumb;
    try {
      if (svgImage) {
        final p = await vg.loadPicture(SvgBytesLoader(bytes), null);
        try {
          final recorder = ui.PictureRecorder();
          ui.Canvas(recorder)
            ..scale(16 / p.size.width, 16 / p.size.height)
            ..drawPicture(p.picture);
          final picture = recorder.endRecording();
          try {
            thumb = await picture.toImage(16, 16);
          } finally {
            picture.dispose();
          }
        } finally {
          p.picture.dispose();
        }
      } else {
        final codec = await ui.instantiateImageCodec(
          bytes,
          targetWidth: 16,
          targetHeight: 16,
        );
        try {
          thumb = (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      }
      final data = await thumb.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      if (data == null) return null;
      var sum = 0.0, count = 0;
      for (int i = 0; i < data.lengthInBytes; i += 4) {
        if (data.getUint8(i + 3) < 128) continue;
        sum += Color.fromARGB(
          255,
          data.getUint8(i),
          data.getUint8(i + 1),
          data.getUint8(i + 2),
        ).computeLuminance();
        count++;
      }
      return count == 0 ? null : sum / count;
    } catch (_) {
      return null;
    } finally {
      thumb?.dispose();
    }
  }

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
      return _Logo(bytes, vector, await _sample(bytes, vector));
    } catch (_) {
      return null;
    }
  }

  static Future<void> prepare(Iterable<Plugin> plugins) async {
    for (final plugin in plugins) {
      if (_activityIcons.length >= 160) {
        _activityIcons.remove(_activityIcons.keys.first);
      }
      _activityIcons[plugin.name] = Plugin(
        plugin.slug,
        plugin.name,
        logo: plugin.logo,
      );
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
    await Future.wait(urls.take(6).map(load));
  }
}

// Public branding only. Never retain credentials or connected account IDs.
final _activityIcons = <String, Plugin>{};
Widget pluginActivityIcon(String step) {
  final name = step.substring(7).split(' | ').first;
  return PluginIcon(_activityIcons[name] ?? Plugin('', name), size: 20, inline: true);
}

class PluginIcon extends StatelessWidget {
  const PluginIcon(this.plugin, {super.key, this.size = 40, this.inline = false});
  final bool inline;
  final Plugin plugin;
  final double size;
  // Reopened messages have a display name but no account or logo URL.
  // Resolve common brands offline without refreshing any connections.
  Widget _fallback() {
    if (inline) {
      final name = plugin.name.trim().toLowerCase();
      final brand = switch (name) {
        'github' => FontAwesomeIcons.github,
        'google drive' => FontAwesomeIcons.googleDrive,
        'slack' => FontAwesomeIcons.slack,
        'discord' => FontAwesomeIcons.discord,
        'notion' => FontAwesomeIcons.notion,
        'dropbox' => FontAwesomeIcons.dropbox,
        'figma' => FontAwesomeIcons.figma,
        'jira' => FontAwesomeIcons.jira,
        'trello' => FontAwesomeIcons.trello,
        'youtube' => FontAwesomeIcons.youtube,
        'spotify' => FontAwesomeIcons.spotify,
        _ => null,
      };
      if (brand != null) {
        return Center(child: FaIcon(brand, size: size * .88, color: _ink));
      }
      final icon = switch (name) {
        'gmail' || 'outlook' => Icons.mail_outline,
        'google calendar' => Icons.calendar_month_outlined,
        'google sheets' => Icons.table_chart_outlined,
        'google docs' => Icons.description_outlined,
        _ => Icons.extension_outlined,
      };
      return Icon(icon, size: size * .94, color: _muted);
    }
    return VertexIcon(Icons.extension_outlined, color: _muted, size: size * .56);
  }

  @override
  Widget build(BuildContext context) {
    final url = plugin.logo;
    final fallback = _fallback();
    Widget tile(Widget child, Color? frame) => inline
        ? SizedBox.square(dimension: size, child: child)
        : Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .16),
      decoration: BoxDecoration(
        color: CortexGlass.raised,
        borderRadius: BorderRadius.circular(size * .29),
        border: frame == null ? null : Border.all(color: frame),
      ),
      child: child,
    );
    if (url == null || url.isEmpty) return tile(fallback, null);
    return FutureBuilder<_Logo?>(
      key: ValueKey(url),
      initialData: _Logo._ready[url],
      future: _Logo.load(url),
      builder: (context, result) {
        final image = result.data;
        final child = image == null
            ? fallback
            : image.vector
            ? SvgPicture.memory(
                image.bytes,
                placeholderBuilder: (_) => fallback,
                errorBuilder: (_, _, _) => fallback,
              )
            : Image.memory(
                image.bytes,
                cacheWidth: 192,
                fit: BoxFit.contain,
                frameBuilder: (_, child, frame, _) =>
                    frame == null ? fallback : child,
                errorBuilder: (_, _, _) => fallback,
              );
        return tile(
          AnimatedSwitcher(
            duration: _duration(context),
            child: KeyedSubtree(key: ValueKey(image), child: child),
          ),
          image?.frame(CortexGlass.raised),
        );
      },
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
    if (scroll.hasClients && scroll.offset > 0) {
      scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }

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

  Widget _loadingCards(int columns, bool compact, double height, {bool more = false}) {
    Widget bar(double width, double height) => FractionallySizedBox(
      widthFactor: width,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    );
    final scale = MediaQuery.textScalerOf(context);
    final line = scale.scale(compact ? 12 : 13) * 1.35;
    final rowHeight = 24 + math.max(20, scale.scale(compact ? 14 : 16) * 1.2)
        + 4 + scale.scale(12) * 1.2 + 3 * line;
    final rows = pluginSkeletonRows(height, rowHeight, more: more);
    return ExcludeSemantics(
      child: Shimmer.fromColors(
        enabled: !MediaQuery.disableAnimationsOf(context),
        baseColor: _ink.withValues(alpha: .085),
        highlightColor: _ink.withValues(alpha: .18),
        child: Column(
          children: [
            for (int r = 0; r < rows; r++)
              Row(
                spacing: 18,
                children: [
                  for (int c = 0; c < columns; c++)
                    Expanded(
                      child: Padding(
                        key: ValueKey('plugin-skeleton-${r * columns + c}'),
                        padding: EdgeInsets.fromLTRB(
                          4, 12, 4, r == rows - 1 ? 0 : 12,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: compact ? 34 : 44,
                              height: compact ? 34 : 44,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            SizedBox(width: compact ? 8 : 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    height: math.max(
                                      20,
                                      scale.scale(compact ? 14 : 16) * 1.2,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: bar(.75, 13),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(Icons.add, size: 20),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  SizedBox(
                                    height: scale.scale(12) * 1.2,
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: bar(.58, 10),
                                    ),
                                  ),
                                  for (final w in [1.0, .93, .66])
                                    SizedBox(
                                      height: line,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: bar(w, 9),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _tile(Plugin plugin, bool compact) {
    final l = _l(context);
    final linked = catalog.installed[plugin.slug];
    final status = catalog.accountsUnavailable
        ? '—'
        : linked == null
        ? catalog.disconnected.contains(plugin.slug)
              ? '↻ ${l.pluginsConnect}'
              : '＋ ${l.pluginsConnect}'
        : switch (linked.permission) {
            'off' => l.pluginsOff,
            'ask' => '✓ ${l.pluginsAsk}',
            'read_only' => '✓ ${l.pluginsRead}',
            _ => l.pluginsConnected,
          };
    final installed = !catalog.accountsUnavailable && catalog.installed.containsKey(plugin.slug);
    return Semantics(
      button: true,
      label: installed ? _l(context).pluginsConnected : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: catalog.accountsUnavailable ? null : () => _details(linked ?? plugin),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PluginIcon(plugin, size: compact ? 34 : 44),
              SizedBox(width: compact ? 8 : 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OverflowText(
                            text: plugin.name,
                            maxLines: 1,

                            style: TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w600,
                              fontSize: compact ? 14 : 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        if (!catalog.accountsUnavailable) VertexIcon(
                          installed ? Icons.more_horiz : Icons.add_rounded,
                          color: _ink,
                          size: 20,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    OverflowText(
                      text: status,
                      maxLines: 1,

                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _muted,
                      ),
                    ),
                    OverflowText(
                      text:
                          '${plugin.description.isEmpty ? plugin.categories.values.map((v) => pluginCategoryLabel(_l(context), v)).join(' · ') : plugin.description}\n\n',
                      maxLines: 3,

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
                  return Column(
                    children: [
                      Expanded(
                        child: ScrollFog(
                          scrollController: scroll,
                          topFogHeight: MediaQuery.sizeOf(context).height * .02,
                          bottomFogHeight: searchGap,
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
                                        SingleChildScrollView(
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
                                              ),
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
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Reserve the actual search surface plus equal gaps on both sides.
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: gutter, vertical: searchGap),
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
