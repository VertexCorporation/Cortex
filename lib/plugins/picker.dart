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
  PluginMention? mention;
  Timer? _searchTimer;
  int _limit = 10;
  int _requestId = 0;
  bool _searchInterrupted = false;

  Future<void> _search(PluginCatalog model, String term, int request) async {
    await model.load(query: term);
    await _fill(model, term, request);
  }

  Future<void> _fill(PluginCatalog model, String term, int request) async {
    final seen = <String>{};
    while (mounted && request == _requestId && catalog == model &&
        model.api.current && !model.failed && !model.loading &&
        model.cursor != null && seen.add(model.cursor!) &&
        model.items.values.where((p) => p.matches(term)).length <= _limit) {
      await model.load(more: true);
    }
  }

  String query = '';
  bool choosing = false;

  String? _browsing;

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
    final opening = mention == null;
    _searchTimer?.cancel();
    final request = ++_requestId;
    _limit = 10;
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
    if (model != null) {
      final term = query.trim();
      if (term.isNotEmpty && model.ready && !model.loading && !model.failed &&
          model.search.isEmpty && model.displayedQuery.isEmpty && model.cursor == null &&
          !_searchInterrupted) {
        // The complete unfiltered catalogue is already in memory.
      } else if (term.isNotEmpty) {
        _searchInterrupted = true;
        model.invalidateSearch();
        _searchTimer = Timer(const Duration(milliseconds: 220), () {
          if (mounted && request == _requestId) unawaited(_search(model, term, request));
        });
      } else if (_searchInterrupted || model.search.isNotEmpty ||
          (!model.loading && (!model.ready || opening && model.failed))) {
        _searchInterrupted = false;
        if (model.loading && model.search.isNotEmpty) model.invalidateSearch();
        unawaited(model.load(query: ''));
      }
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
    _searchTimer?.cancel();
    _requestId++;
    widget.controller.removeListener(_sync);
    widget.focus.removeListener(_sync);
    session?.cancel();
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
                                final pending = model.loading && !model.ready;
                                final results =
                                    {
                                      ...model.installed,
                                      for (final entry in model.items.entries)
                                        if (!model.installed.containsKey(entry.key))
                                          entry.key: entry.value,
                                    }.values.where(
                                      (p) =>
                                          p.matches(query.trim()),
                                    ).toList();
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
                                      query,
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
                                        for (final p in results.take(_limit))
                                          ListTile(
                                            key: ValueKey(p.slug),
                                            leading: PluginIcon(
                                              p.logo?.isNotEmpty == true ? p : model.items[p.slug] ?? p,
                                              size: 32,
                                            ),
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
                                                model.load(),
                                            child: Text(l.retry),
                                          )
                                        else if (results.length > _limit ||
                                            (query.trim().isEmpty && model.cursor != null))
                                          TextButton(
                                            onPressed: () {
                                              setState(() => _limit += 10);
                                              if (_limit >= results.length && model.cursor != null) {
                                                if (query.trim().isEmpty) {
                                                  unawaited(model.load(more: true));
                                                } else {
                                                  unawaited(_fill(model, query.trim(), _requestId));
                                                }
                                              }
                                            },
                                            child: Text(l.pluginsMore),
                                          )
                                        else if (results.isEmpty)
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
