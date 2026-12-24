part of 'catalog.dart';

Future<Plugin?> _showConnection(
  BuildContext context,
  PluginCatalog catalog,
  Plugin plugin, {
  bool pick = false,
}) => showCortexSheet<Plugin>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _Connection(catalog, plugin, pick),
);

class _Connection extends StatefulWidget {
  const _Connection(this.catalog, this.plugin, this.pick);
  final PluginCatalog catalog;
  final Plugin plugin;
  final bool pick;
  @override
  State<_Connection> createState() => _ConnectionState();
}

enum _Phase { idle, busy, waiting, connected, failed, timeout }

class _ConnectionState extends State<_Connection> with WidgetsBindingObserver {
  _Phase phase = _Phase.idle;
  PluginApi get api => widget.catalog.api;
  Plugin get plugin =>
      widget.catalog.installed[widget.plugin.slug] ?? widget.plugin;
  bool get installed =>
      widget.catalog.installed.containsKey(widget.plugin.slug);
  Timer? poll, deadline;
  int generation = 0;
  String? expected;
  bool checking = false;
  late final StreamSubscription<bool> session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    session = api.session.listen((current) {
      if (!current && mounted) {
        _stop();
        final route = ModalRoute.of(context);
        if (route != null && route.isActive) {
          Navigator.of(context).removeRoute(route);
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _verify(generation);
  }

  void _stop() {
    generation++;
    checking = false;
    poll?.cancel();
    deadline?.cancel();
  }

  @override
  void dispose() {
    _stop();
    session.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _live(int id) =>
      mounted &&
      generation == id &&
      api.current &&
      ModalRoute.of(context)?.isActive == true;

  void _finish(_Phase next) {
    _stop();
    setState(() => phase = next);
  }

  Future<void> _connect() async {
    if (phase == _Phase.busy || phase == _Phase.waiting) return;
    final id = ++generation;
    setState(() => phase = _Phase.busy);
    try {
      final data = await api.request(
        'startIntegrationConnection',
        body: {'toolkitSlug': plugin.slug},
        active: () => _live(id),
      );
      if (!mounted || !_live(id)) return;
      expected = data['connectedAccountId'];
      if (expected == null || expected!.isEmpty) {
        throw const PluginFailure('account');
      }
      final expires = DateTime.tryParse(data['expiresAt']?.toString() ?? '');
      final seconds = math.min(
        180,
        expires?.difference(DateTime.now()).inSeconds ?? 180,
      );
      if (seconds <= 0) return _finish(_Phase.timeout);
      setState(() => phase = _Phase.waiting);
      deadline = Timer(Duration(seconds: seconds), () {
        if (_live(id)) _finish(_Phase.timeout);
      });
      await api.open(Uri.parse(data['redirectUrl']));
      if (!mounted || !_live(id)) return;
      poll = Timer.periodic(const Duration(seconds: 4), (_) => _verify(id));
      await _verify(id);
    } catch (_) {
      if (_live(id)) _finish(_Phase.failed);
    }
  }

  Future<void> _verify(int id) async {
    if (phase != _Phase.waiting ||
        checking ||
        !_live(id) ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    checking = true;
    try {
      // One fresh account snapshot is enough. Never accept a different link.
      await widget.catalog.refreshAccounts();
      if (!_live(id) ||
          widget.catalog.installed[widget.plugin.slug]?.account != expected) {
        return;
      }
      _finish(_Phase.connected);
      final completed = generation;
      if (widget.pick && plugin.permission != 'off') {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        if (mounted &&
            _live(completed) &&
            ModalRoute.of(context)?.isCurrent == true &&
            installed &&
            plugin.account == expected &&
            plugin.permission != 'off') {
          Navigator.pop(context, plugin);
        }
      }
    } catch (_) {
      // The browser may return before Composio has activated the account.
      // Keep checking until the original deadline; no second link is created.
    } finally {
      if (id == generation) checking = false;
    }
  }

  Future<void> _change(String? mode) async {
    if (phase == _Phase.busy || !installed) return;
    final target = plugin;
    if (mode == null) {
      final l = _l(context);
      final ok = await showCortexDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: CortexGlass.dialog,
          shape: CortexGlass.shape,
          title: Text('${l.pluginsDisconnect} · ${plugin.name}'),
          content: Text(l.pluginsDisconnectHint),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.pluginsDisconnect),
            ),
          ],
        ),
      );
      if (ok != true || !mounted || !api.current) return;
    }
    if (plugin.account != target.account || !installed || phase == _Phase.busy) return;
    final id = ++generation;
    setState(() => phase = _Phase.busy);
    bool matches() => mode == null
        ? !installed
        : installed && plugin.account == target.account && plugin.permission == mode;
    bool confirmed = false;
    try {
      await PluginGrants(api.uid, target, () => _live(id)).clear();
      if (!_live(id)) return;
      if (installed && plugin.account == target.account) {
        final result = await api.request(
          mode == null ? 'disconnectIntegration' : 'setIntegrationPermission',
          body: {
            'connectedAccountId': target.account,
            if (mode != null) ...{'toolkitSlug': target.slug, 'permission': mode},
          },
          active: () => _live(id),
        );
        if (!_live(id)) return;
        final accepted = mode == null
            ? result['success'] == true
            : result['toolkitSlug'] == target.slug && result['permission'] == mode;
        if (accepted) confirmed = widget.catalog.applyAccountChange(target, mode);
      }
    } catch (_) {
      // A lost response is ambiguous. Reconcile with a read, never replay a write.
    }
    if (!_live(id)) return;
    if (!confirmed) {
      try {
        await widget.catalog.refreshAccounts();
        confirmed = matches();
      } catch (_) {
        confirmed = false;
      }
    }
    if (!mounted || !_live(id)) return;
    if (!confirmed || !matches()) return _finish(_Phase.failed);
    if (mode == null) {
      Navigator.pop(context);
    } else if (widget.pick && mode != 'off') {
      Navigator.pop(context, plugin);
    } else {
      _finish(_Phase.idle);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final waiting = phase == _Phase.waiting;
    final busy = phase == _Phase.busy;
    final success = phase == _Phase.connected;
    final failed = phase == _Phase.failed || phase == _Phase.timeout;
    return _Panel([
      AnimatedSwitcher(
        duration: _duration(context),
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: Tween(begin: .78, end: 1.0).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          ),
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: success
            ? VertexIcon(Icons.check_circle_rounded, size: 72, color: _ink)
            : PluginIcon(plugin, size: CortexDesign.iconLarge),
      ),
      const SizedBox(height: 14),
      Text(
        plugin.name,
        textAlign: TextAlign.center,
        style: CortexDesign.typography.headlineSmall?.copyWith(color: _ink),
      ),

      if (plugin.description.isNotEmpty) _hint(plugin.description),
      if (plugin.tools > 0) _hint('${l.pluginsActions} · ${plugin.tools}'),
      const SizedBox(height: 18),
      SizedBox(
        width: double.infinity,
        child: CortexSwap(
          child: Column(
          key: ValueKey((phase, installed)),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (success) Text(l.pluginsConnected, style: TextStyle(color: _ink)),
            if (failed)
              _hint(phase == _Phase.timeout ? l.pluginsTimeout : l.pluginsFailed),
            if (busy || waiting) ...[
              if (busy) const SizedBox(height: 24),
              if (waiting) ...[
                _hint(l.pluginsWait),
                TextButton(
                  onPressed: () => _finish(_Phase.idle),
                  child: Text(l.cancel),
                ),
              ],
            ] else if (!installed) ...[
              Text(
                'Cortex × ${plugin.name}',
                style: TextStyle(color: _ink, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              _hint(l.pluginsAccess),
              const SizedBox(height: 14),
              _button(failed ? l.retry : l.pluginsConnect, _connect),
            ] else ...[
              Text(l.pluginsPermission, style: TextStyle(color: _muted)),
              const SizedBox(height: 10),
              _Glass(
                Column(
                  children: [
                    for (final entry in {
                      'ask': l.pluginsAsk,
                      'read_only': l.pluginsRead,
                      'allow': l.pluginsAllow,
                      'off': l.pluginsOff,
                    }.entries)
                      ListTile(
                        title: Text(entry.value, style: TextStyle(color: _ink)),
                        trailing: plugin.permission == entry.key
                            ? VertexIcon(Icons.check_rounded, color: _ink)
                            : null,
                        onTap: () => _change(entry.key),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (plugin.permission == 'ask')
                TextButton(onPressed: () => _change('ask'), child: Text(l.prefReset)),
              if (widget.pick && plugin.permission != 'off')
                _button(l.pluginsUse, () => Navigator.pop(context, plugin)),
              TextButton(
                onPressed: () => _change(null),
                child: Text(l.pluginsDisconnect, style: TextStyle(color: _ink)),
              ),
            ],
          ],
          ),
        ),
      ),
    ], busy: busy || waiting);
  }
}

Widget _hint(String value) => Padding(
  padding: const EdgeInsets.only(top: 8),
  child: Text(
    value,
    textAlign: TextAlign.center,
    style: TextStyle(fontSize: 14, height: 1.4, color: _muted),
  ),
);

Widget _button(String title, VoidCallback tap) => SizedBox(
  width: double.infinity,
  child: FilledButton(
    onPressed: tap,
    style: FilledButton.styleFrom(
      foregroundColor: AppColors.background,
      backgroundColor: _ink,
      minimumSize: const Size(0, CortexDesign.control),
    ),
    child: Text(title),
  ),
);

class _Panel extends StatelessWidget {
  const _Panel(this.children, {this.busy = false});
  final bool busy;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        22,
        0,
        22,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PanelGrip(busy: busy),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}

Future<bool> confirmPluginAction(
  BuildContext context,
  Plugin plugin,
  Json tool,
  Json args,
  bool Function() active, {
  String? uid,
}) async {
  if (!context.mounted || !active()) return false;
  final l = _l(context);
  final grants = uid == null ? null : PluginGrants(uid, plugin, active);
  if (grants != null && await grants.allows(tool)) return active();
  if (!context.mounted || !active()) return false;
  var remember = false;
  final answer = await showCortexSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _Panel([
      PluginIcon(plugin, size: 56),
      _hint('${plugin.name} · ${l.pluginsReview}'),
      const SizedBox(height: 8),
      Text(
        tool['name'],
        textAlign: TextAlign.center,
        style: CortexDesign.typography.titleLarge?.copyWith(color: _ink),
      ),
      _hint(tool['slug']),
      _hint(l.pluginsNotice),
      const SizedBox(height: 18),
      if (args.isNotEmpty)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: CortexGlass.decoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final entry in args.entries) ...[
                if (entry.key != args.keys.first)
                  Divider(color: CortexGlass.line),
                const SizedBox(height: 6),
                Text(
                  entry.key.replaceAll('_', ' '),
                  style: TextStyle(
                    color: _muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  entry.value is String
                      ? entry.value
                      : const JsonEncoder.withIndent('  ').convert(entry.value),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(color: _ink, fontSize: 15, height: 1.4),
                ),
                const SizedBox(height: 6),
              ],
            ],
          ),
        ),
      const SizedBox(height: 16),
      if (grants != null && tool['version'] != null)
        StatefulBuilder(
          builder: (_, update) => CheckboxListTile(
            value: remember,
            title: Text(l.pluginsAllow),
            subtitle: Text('${plugin.name} · ${tool['slug']}'),
            onChanged: (value) => update(() => remember = value == true),
          ),
        ),
      _button(l.pluginsRun, () => Navigator.pop(ctx, active())),
      TextButton(
        onPressed: () => Navigator.pop(ctx, false),
        child: Text(l.cancel),
      ),
    ]),
  );
  if (answer != true || !active()) return false;
  if (remember) await grants?.remember(tool);
  return active();
}
