part of 'catalog.dart';

class PluginPicker extends StatefulWidget {
  const PluginPicker({
    super.key,
    required this.controller,
    required this.focus,
    required this.draft,
    required this.enabled,
    this.api,
  });
  final TextEditingController controller;
  final FocusNode focus;
  final PluginDraft draft;
  final bool enabled;
  final PluginApi? api;
  @override
  State<PluginPicker> createState() => PluginPickerState();
}

class PluginPickerState extends State<PluginPicker>
    with SingleTickerProviderStateMixin {
  late final animation = AnimationController(
    vsync: this,
    duration: CortexDesign.motion,
  );
  late final curve = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
  );
  final _portal = OverlayPortalController()..show();
  PluginCatalog? catalog;
  StreamSubscription<bool>? session;
  Timer? debounce;
  PluginMention? mention;
  String query = '';
  bool choosing = false;

  String? _browsing;
  bool _suggesting = false;

  /// Open from the + sheet without touching text, attachments or selection.
  void browse() {
    if (!widget.enabled || choosing) return;
    _browsing = widget.controller.text;
    widget.focus.requestFocus();
    if (widget.focus.hasFocus) _sync();
  }

  @override
  void initState() {
    super.initState();
    animation.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && mounted) setState(() {});
    });
    widget.controller.addListener(_sync);
    widget.focus.addListener(_sync);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync();
    });
  }

  @override
  void didUpdateWidget(PluginPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.focus != widget.focus ||
        oldWidget.enabled != widget.enabled) {
      oldWidget.controller.removeListener(_sync);
      oldWidget.focus.removeListener(_sync);
      widget.controller.addListener(_sync);
      widget.focus.addListener(_sync);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sync();
      });
    }
  }

  void _sync() {
    if (choosing || !mounted) return;
    final value = widget.controller.value;
    if (!widget.enabled || !widget.focus.hasFocus || value.text != _browsing) {
      _browsing = null;
    }
    var next = _browsing != null
        ? PluginMention(value.text.length, value.text.length, '')
        : widget.enabled && widget.focus.hasFocus
        ? PluginMention.at(value)
        : null;
    widget.draft.retain(value.text);
    // Backspacing the auto-space to add a suffix is not a new search.
    if (_browsing == null && next != null && widget.draft.displayNames.isNotEmpty) {
      final at = next.start;
      if (pluginPattern(widget.draft.displayNames).allMatches(value.text)
          .any((m) => m.end - m[1]!.length == at)) next = null;
    }
    _suggesting = false;
    if (next == null && widget.enabled && widget.focus.hasFocus &&
        widget.draft.displayNames.isEmpty && !value.text.contains('@') &&
        value.text.length >= 4) {
      final uid = widget.api?.uid ?? PluginClient.signedIn;
      if (uid != null) {
        final language = Localizations.localeOf(context).languageCode;
        final installed = PluginClient.freshPage(uid, language)?['installed'];
        final slugs = <String>{
          'gmail',
          if (installed is List)
            for (final row in installed.whereType<Json>())
              if (row['permission'] != 'off' && row['slug'] is String)
                row['slug'] as String,
        };
        next = suggestedPlugin(value, slugs);
        _suggesting = next != null;
      }
    }
    if (next == null && mention == null) {
      return;
    }
    if (next != null &&
        mention != null &&
        next.query == query &&
        next.start == mention!.start &&
        next.end == mention!.end &&
        catalog?.api.current == true) {
      return;
    }
    debounce?.cancel();
    final opening = mention == null;
    mention = next;
    animation.duration = _duration(context);
    if (next == null) {
      animation.reverse();
      return;
    }
    query = next.query;
    final uid = widget.api?.uid ?? PluginClient.signedIn;
    final language = Localizations.localeOf(context).languageCode;
    if (catalog?.api.uid != uid || catalog?.language != language) {
      session?.cancel();
      catalog?.dispose();
      catalog = uid == null
          ? null
          : PluginCatalog(
              widget.api ?? PluginClient(uid),
              language,
              prepare: _Logo.prepare,
            );
      session = catalog?.api.session.listen((current) {
        if (!current && mounted && catalog?.api.uid == uid) {
          setState(widget.draft.clear);
          choosing = false;
          _sync();
        }
      });
    }
    final model = catalog;
    if (model != null &&
        (opening ||
            model.search != query ||
            model.displayedQuery != query ||
            model.items.isEmpty)) {
      if (model.search != query) model.invalidateSearch();
      debounce = Timer(
        query.isEmpty ? Duration.zero : const Duration(milliseconds: 200),
        () => model.load(query: query),
      );
    }
    animation.forward();
    setState(() {});
  }

  Future<void> _select(Plugin plugin) async {
    final browsing = _browsing != null;
    final composer = widget.controller;
    final originalDraft = widget.draft;
    final draft = composer.value;
    final token = mention;
    final model = catalog;
    if (token == null || model == null || model.accountsUnavailable || choosing || !model.api.current) {
      return;
    }
    choosing = true;
    debounce?.cancel();
    try {
      Plugin? selected = plugin;
      if (!model.installed.containsKey(plugin.slug) ||
          plugin.permission == 'off') {
        widget.focus.unfocus();
        selected = await _showConnection(context, model, plugin, pick: true);
      }
      if (!mounted ||
          !widget.enabled ||
          !model.api.current ||
          composer != widget.controller ||
          originalDraft != widget.draft ||
          draft.text != widget.controller.text) {
        return;
      }
      if (selected != null &&
          selected.connected &&
          selected.permission != 'off') {
        widget.draft.select(model.api.uid, selected);
        if (browsing) {
          final prefix =
              draft.text.isEmpty || RegExp(r'\s$').hasMatch(draft.text)
              ? draft.text
              : '${draft.text} ';
          _browsing = null;
          widget.controller.value = PluginMention(
            prefix.length,
            prefix.length,
            '',
          ).insert(prefix, selected.name);
        } else if (_suggesting) {
          final rest = draft.text.substring(token.end);
          final suffix = RegExp(r'^[a-zA-Zıİ]').hasMatch(rest) ? '’' : '';
          final updated = draft.text.replaceRange(
            token.start, token.end, '@${selected.name}$suffix',
          );
          widget.controller.value = TextEditingValue(
            text: updated,
            selection: TextSelection.collapsed(offset: updated.length),
          );
        } else {
          widget.controller.value = token.insert(draft.text, selected.name);
        }
        setState(() {});
      }
      widget.focus.requestFocus();
    } finally {
      choosing = false;
      if (mounted) _sync();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    widget.focus.removeListener(_sync);
    session?.cancel();
    debounce?.cancel();
    catalog?.dispose();
    curve.dispose();
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = catalog;
    // Keep the portal attached across opens. A controller shown before its
    // first attachment loses that pending show when the portal is disposed.
    if (mention == null && animation.isDismissed) {
      return OverlayPortal.overlayChildLayoutBuilder(
        controller: _portal,
        overlayChildBuilder: (_, _) => const SizedBox.shrink(),
        child: const SizedBox(width: double.infinity, height: 0),
      );
    }
    final l = _l(context);
    final available =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    final panel = TextFieldTapRegion(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mention != null || !animation.isDismissed)
            Flexible(child: SizeTransition(
              sizeFactor: curve,
              alignment: Alignment.bottomCenter,
              child: FadeTransition(
                opacity: curve,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _Glass(
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: (available * .32).clamp(68, 248),
                      ),
                      child: model == null
                          ? ListTile(
                              title: Text(l.loginToYourAccount),
                              onTap: () async {
                                widget.focus.unfocus();
                                await _login(context);
                                if (mounted) widget.focus.requestFocus();
                              },
                            )
                          : ListenableBuilder(
                              listenable: model,
                              builder: (context, _) {
                                final pending =
                                    debounce?.isActive == true ||
                                    model.loading ||
                                    model.search != query;
                                final results =
                                    {
                                      ...model.installed,
                                      for (final entry in model.items.entries)
                                        if (!model.installed.containsKey(entry.key))
                                          entry.key: entry.value,
                                    }.values.where(
                                      (p) =>
                                          _suggesting ? p.slug == query :
                                          p.matches(model.displayedQuery) ||
                                          model.items.containsKey(p.slug),
                                    );
                                if (pending &&
                                    model.items.isEmpty &&
                                    model.installed.isEmpty) {
                                  return const CortexSwap(
                                    child: CortexSkeleton(LoadingLayout.picker),
                                  );
                                }
                                return CortexSwap(
                                  child: SearchResults(
                                    (
                                      model.displayedQuery,
                                      model.items.length,
                                      model.failed,
                                    ),
                                    child: ListView(
                                      shrinkWrap: true,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      children: [
                                        if (model.accountsUnavailable && !pending)
                                          TextButton(
                                            onPressed: () => model.load(),
                                            child: Text(l.retry),
                                          ),
                                        for (final p in results)
                                          ListTile(
                                            leading: PluginIcon(p, size: 32),
                                            minTileHeight: 50,
                                            title: OverflowText(
                                              text: p.name,
                                              maxLines: 1,
                                              style: TextStyle(color: _ink),
                                            ),
                                            trailing:
                                                !model.installed.containsKey(
                                                  p.slug,
                                                )
                                                ? VertexIcon(
                                                    Icons.add_rounded,
                                                    color: _muted,
                                                  )
                                                : p.permission == 'off'
                                                ? VertexIcon(
                                                    Icons.pause_circle_outline,
                                                    color: _muted,
                                                  )
                                                : null,
                                            onTap: pending || model.accountsUnavailable
                                                ? null
                                                : () => _select(
                                                    model.installed[p.slug] ??
                                                        p,
                                                  ),
                                          ),
                                        if (model.failed && !model.accountsUnavailable)
                                          TextButton(
                                            onPressed: () =>
                                                model.load(query: query),
                                            child: Text(l.retry),
                                          )
                                        else if (!_suggesting && model.cursor != null)
                                          TextButton(
                                            onPressed: () =>
                                                model.load(more: true),
                                            child: Text(l.pluginsMore),
                                          )
                                        else if (!_suggesting && results.isEmpty)
                                          Center(
                                            child: VertexIcon(
                                              Icons.extension_outlined,
                                              size: 52,
                                              color: _ink.withValues(
                                                alpha: .18,
                                              ),
                                              semanticLabel: l.pluginsEmpty,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ),
              ),
            )),
        ],
      ),
    );
    // Reserve no vertical space in the composer. Recompute the anchor in
    // overlay coordinates as the keyboard and the multiline field move.
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: (context, info) {
        final origin = MatrixUtils.transformPoint(info.childPaintTransform, Offset.zero);
        final top = MediaQuery.viewPaddingOf(context).top;
        final above = origin.dy - top;
        final below = above < 68;
        return Stack(
          children: [
            Positioned(
              left: origin.dx,
              width: info.childSize.width,
              bottom: below ? null : info.overlaySize.height - origin.dy,
              top: below ? origin.dy + 56 : null,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: math.max(0.0, below ? available - origin.dy - 56 : above),
                ),
                child: Material(type: MaterialType.transparency, child: panel),
              ),
            ),
          ],
        );
      },
      child: const SizedBox(width: double.infinity, height: 0),
    );
  }
}
