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
  State<PluginPicker> createState() => _PluginPickerState();
}

class _PluginPickerState extends State<PluginPicker>
    with SingleTickerProviderStateMixin {
  late final animation = AnimationController(
    vsync: this,
    duration: CortexDesign.motion,
  );
  late final curve = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
  );
  PluginCatalog? catalog;
  StreamSubscription<bool>? session;
  Timer? debounce;
  PluginMention? mention;
  String query = '';
  bool choosing = false;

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
  void didUpdateWidget(PluginPicker old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller ||
        old.focus != widget.focus ||
        old.enabled != widget.enabled) {
      old.controller.removeListener(_sync);
      old.focus.removeListener(_sync);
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
    final next = widget.enabled && widget.focus.hasFocus
        ? PluginMention.at(value)
        : null;
    if (next == null && mention == null) return;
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
    if (catalog?.api.uid != uid) {
      session?.cancel();
      catalog?.dispose();
      catalog = uid == null
          ? null
          : PluginCatalog(
              widget.api ?? PluginClient(uid),
              Localizations.localeOf(context).languageCode,
              prepare: _Logo.prepare,
            );
      session = catalog?.api.session.listen((current) {
        if (!current && mounted) {
          widget.draft.clear();
          choosing = false;
          _sync();
        }
      });
    }
    final model = catalog;
    if (model != null &&
        (opening || model.search != query || model.items.isEmpty)) {
      debounce = Timer(
        query.isEmpty ? Duration.zero : const Duration(milliseconds: 200),
        () => model.load(query: query),
      );
    }
    animation.forward();
    setState(() {});
  }

  Future<void> _select(Plugin plugin) async {
    final draft = widget.controller.value;
    final token = mention;
    final model = catalog;
    if (token == null || model == null || choosing || !model.api.current) {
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
          draft.text != widget.controller.text) {
        return;
      }
      if (selected != null &&
          selected.connected &&
          selected.permission != 'off') {
        widget.controller.value = token.insert(draft.text, selected.slug);
        widget.draft.select(model.api.uid, selected);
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
    if (mention == null && animation.isDismissed) {
      return const SizedBox.shrink();
    }
    final model = catalog;
    final l = _l(context);
    final available =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    return TextFieldTapRegion(
      child: SizeTransition(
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
                          final results = {...model.installed, ...model.items}
                              .values
                              .where(
                                (p) =>
                                    p.matches(query) ||
                                    (model.search == query &&
                                        model.items.containsKey(p.slug)),
                              )
                              .toList();
                          if (debounce?.isActive == true ||
                              model.loading ||
                              model.search != query) {
                            return const CortexSkeleton(LoadingLayout.picker);
                          }
                          return ListView(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            children: [
                              for (final p in results)
                                ListTile(
                                  leading: PluginIcon(p, size: 32),
                                  minTileHeight: 50,
                                  title: Text(
                                    p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: _ink),
                                  ),
                                  trailing: !model.installed.containsKey(p.slug)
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
                                  onTap: () =>
                                      _select(model.installed[p.slug] ?? p),
                                ),
                              if (model.failed)
                                TextButton(
                                  onPressed: () => model.load(query: query),
                                  child: Text(l.retry),
                                )
                              else if (model.cursor != null)
                                TextButton(
                                  onPressed: () => model.load(more: true),
                                  child: Text(l.pluginsMore),
                                )
                              else if (results.isEmpty)
                                ListTile(title: Text(l.pluginsEmpty)),
                            ],
                          );
                        },
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
