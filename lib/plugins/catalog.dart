import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cortex/design.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/login/upgrade.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'client.dart';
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

Future<void> _login(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => const UpgradeAccountScreen(showLoginFirst: true),
  ),
);

class PluginIcon extends StatelessWidget {
  const PluginIcon(this.plugin, {super.key, this.size = 40});
  final Plugin plugin;
  final double size;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(plugin.logo ?? '');
    final fallback = Icon(
      Icons.extension_outlined,
      color: _muted,
      size: size * .58,
    );
    final valid = uri != null && uri.isScheme('https') && uri.host.isNotEmpty;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .16),
      decoration: BoxDecoration(
        color: valid ? Colors.white : CortexGlass.fill,
        border: Border.all(color: CortexGlass.line),
        borderRadius: BorderRadius.circular(size * .29),
      ),
      child: !valid
          ? fallback
          : uri.path.toLowerCase().endsWith('.svg')
          ? SvgPicture.network(
              uri.toString(),
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.extension_outlined, color: Colors.black54),
            )
          : Image.network(
              uri.toString(),
              fit: BoxFit.contain,
              // Some brand logo URLs negotiate SVG without a file extension.
              errorBuilder: (_, _, _) => SvgPicture.network(
                uri.toString(),
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.extension_outlined, color: Colors.black54),
              ),
            ),
    );
  }
}

class _Glass extends StatelessWidget {
  const _Glass(this.child, {this.radius = CortexDesign.cardRadius});
  final Widget child;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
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
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PluginPage(api: PluginClient(uid)),
      ),
    );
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
    void run() => catalog.load(query: search.text.trim(), filter: category);
    if (typing) {
      debounce = Timer(const Duration(milliseconds: 260), run);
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
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(_l(context).pluginsError)));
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

  Widget _heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 12),
    child: Text(
      title,
      style: CortexDesign.typography.titleLarge?.copyWith(color: _ink),
    ),
  );

  Widget _installed(double width) {
    final plugins = catalog.installed.values.toList();
    final slots = math.max(2, (width / 62).floor());
    final count = plugins.length > slots ? slots - 1 : plugins.length;
    return Row(
      children: [
        for (final plugin in plugins.take(count))
          Tooltip(
            message: plugin.name,
            child: InkWell(
              onTap: () => _details(plugin),
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: PluginIcon(plugin, size: 50),
              ),
            ),
          ),
        if (count < plugins.length)
          TextButton(
            onPressed: () => _filter(installed: true),
            style: TextButton.styleFrom(
              foregroundColor: _ink,
              backgroundColor: CortexGlass.fill,
              minimumSize: const Size.square(48),
              padding: EdgeInsets.zero,
            ),
            child: Text('+${plugins.length - count}'),
          ),
      ],
    );
  }

  Widget _tile(Plugin plugin, bool compact) {
    final installed = catalog.installed.containsKey(plugin.slug);
    return Semantics(
      button: true,
      label: installed ? _l(context).pluginsConnected : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _details(plugin),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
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
                          child: Text(
                            plugin.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w600,
                              fontSize: compact ? 14 : 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          installed ? Icons.more_horiz : Icons.add_rounded,
                          color: _ink,
                          size: 20,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      plugin.description.isEmpty
                          ? plugin.categories.values.join(' · ')
                          : plugin.description,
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
        appBar: AppBar(),
        body: Center(child: Text(l.loginToYourAccount)),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: _ink,
        surfaceTintColor: Colors.transparent,
        title: Text(
          l.pluginsTitle,
          style: CortexDesign.typography.headlineSmall?.copyWith(color: _ink),
        ),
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
                              : catalog.items.values)
                          .toList();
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
                      RefreshIndicator(
                        onRefresh: () => catalog.load(),
                        child: CustomScrollView(
                          controller: scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          slivers: [
                            SliverPadding(
                              padding: EdgeInsets.symmetric(horizontal: gutter),
                              sliver: SliverToBoxAdapter(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (all &&
                                        search.text.isEmpty &&
                                        catalog.installed.isNotEmpty) ...[
                                      _heading(l.pluginsInstalled),
                                      _installed(width),
                                      const SizedBox(height: 18),
                                    ],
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
                                              entry.value,
                                              !onlyInstalled &&
                                                  catalog.category == entry.key,
                                              () =>
                                                  _filter(category: entry.key),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (all && search.text.isEmpty)
                                      _heading(l.pluginsPopular)
                                    else
                                      const SizedBox(height: 12),
                                  ],
                                ),
                              ),
                            ),
                            SliverPadding(
                              padding: EdgeInsets.symmetric(horizontal: gutter),
                              sliver: SliverList.builder(
                                itemCount: (plugins.length / cols).ceil(),
                                itemBuilder: (context, row) => Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (int i = 0; i < cols; i++) ...[
                                      if (i > 0) const SizedBox(width: 18),
                                      Expanded(
                                        child: row * cols + i >= plugins.length
                                            ? const SizedBox.shrink()
                                            : _tile(
                                                plugins[row * cols + i],
                                                width / cols < 240,
                                              ),
                                      ),
                                    ],
                                  ],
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
                                  child: catalog.loading
                                      ? const CircularProgressIndicator.adaptive()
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
                                      : !onlyInstalled && catalog.cursor != null
                                      ? TextButton(
                                          onPressed: () =>
                                              catalog.load(more: true),
                                          child: Text(l.pluginsMore),
                                        )
                                      : plugins.isEmpty
                                      ? Text(l.pluginsEmpty)
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        bottom: 16,
                        left: gutter,
                        right: gutter,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: _Glass(
                              TextField(
                                controller: search,
                                style: TextStyle(color: _ink),
                                cursorColor: _ink,
                                onChanged: (_) => _filter(
                                  typing: true,
                                  installed: onlyInstalled,
                                ),
                                textInputAction: TextInputAction.search,
                                decoration: InputDecoration(
                                  hintText: l.pluginsSearch,
                                  hintStyle: TextStyle(color: _muted),
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.search_rounded,
                                    color: _muted,
                                  ),
                                  suffixIcon: search.text.isEmpty
                                      ? null
                                      : IconButton(
                                          icon: Icon(Icons.close, color: _ink),
                                          onPressed: () {
                                            search.clear();
                                            _filter();
                                          },
                                        ),
                                ),
                              ),
                              radius: 30,
                            ),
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
