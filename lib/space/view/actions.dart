part of '../view.dart';

extension _SpacePageStateActions on _SpacePageState {
  Future<void> _prune() async {
    final store = _store;
    if (store == null ||
        _checking ||
        !mounted ||
        ModalRoute.of(context)?.isCurrent != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _checking = true;
    final version = _version;
    final missing = <SpaceFile>{};
    try {
      for (final item in _items) {
        if (!mounted || version != _version) return;
        if (!await store.isVisible(item)) missing.add(item);
      }
      if (mounted && version == _version && missing.isNotEmpty) {
        await _fadeOut(missing);
        if (!mounted || version != _version) return;
        _updateView(
          () => _items = _items.where((e) => !missing.contains(e)).toList(),
        );
      }
    } finally {
      _checking = false;
    }
  }

  Future<void> _reload() async {
    final version = ++_version;
    final uid = _uid;
    try {
      final store = SpaceStore(
        await DbHelper().db,
        await SharedPreferences.getInstance(),
        uid,
        DocumentArtifactService.resolveShareableArtifact,
      );
      final files = await store.load();
      if (!mounted || version != _version || uid != _uid) return;
      final next = files.map((f) => f.key).toSet();
      await _fadeOut(_items.where((f) => !next.contains(f.key)));
      if (!mounted || version != _version || uid != _uid) return;
      _updateView(() {
        _failed = false;
        _items = files;
        _store = store;
        _stars = store.favorites;
      });
    } catch (_) {
      if (mounted && version == _version) _updateView(() => _failed = true);
    }
  }

  Future<void> _run(Future<void> Function(SpaceStore) action) async {
    final store = _store;
    if (store == null || store.uid != _uid) return;
    try {
      await action(store);
    } catch (_) {
      if (mounted) _notice(l.requestFailed);
    }
  }

  void _notice(String message, {String? label, VoidCallback? onPressed}) {
    IntrovertNotificationService.show(
      context,
      message,
      label: label,
      onPressed: onPressed,
    );
  }

  Future<void> _pick() => _run((store) async {
    final result = await FilePicker.pickFiles(allowMultiple: true);
    if (!mounted || result == null || store.uid != _uid) return;
    final paths = <String>[];
    for (final picked in result.files) {
      final path = picked.path;
      if (path == null) continue;
      final saved = await store.importDocument(File(path), picked.name);
      await SpaceSource.remember(saved, picked.identifier);
      paths.add(saved);
    }
    if (!mounted || store.uid != _uid) return;
    final added = await store.add(paths);
    if (!mounted || store.uid != _uid) return;
    if (!added) {
      _notice(l.spaceUnavailable);
      return;
    }
    final sync = context.read<SyncController?>();
    if (sync != null && sync.enabled && sync.syncChats && sync.syncMedia) {
      unawaited(sync.syncNow());
    }
    _search.clear();
    _select(2);
    await _reload();
  });

  Future<void> _favorite(SpaceFile file) => _run((store) async {
    final removing = _stars.contains(file.key);
    await store.favorite(file, !removing);
    if (mounted && store.uid == _uid && _tab == 1 && removing) {
      await _fadeOut([file]);
    }
    if (mounted && store.uid == _uid) {
      _updateView(() => _stars = store.favorites);
    }
  });

  Future<void> _hide(SpaceFile file) => _run((store) async {
    await store.hide(file);
    if (!mounted || store.uid != _uid) return;
    await _fadeOut([file]);
    if (!mounted || store.uid != _uid) return;
    _version++;
    _updateView(() => _items = _items.where((e) => e.key != file.key).toList());
    _notice(
      l.spaceHidden,
        label: l.spaceUndo,
        onPressed: () => _run((current) async {
          if (current.uid != store.uid) return;
          await current.restore(file);
          if (mounted) await _reload();
        }),
    );
  });

  Future<void> _open(SpaceFile file, {bool share = false}) =>
      _run((store) async {
        final exists = await store.isVisible(file);
        if (!mounted || store.uid != _uid) return;
        if (!exists) {
          _notice(l.spaceUnavailable);
          await _reload();
          return;
        }
        if (share) {
          final box = context.findRenderObject() as RenderBox;
          await SharePlus.instance.share(
            ShareParams(
              files: [XFile(file.path)],
              sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
            ),
          );
          return;
        }
        final nav = Navigator.of(context);
        if (file.image) {
          await nav.push(PhotoViewer.route(
            File(file.path),
            onSaveCopy: (copy) async {
              if (!mounted || store.uid != _uid) throw StateError('Account changed');
              return store.addEdit(copy);
            },
          ));
        } else if (file.video) {
          await nav.push(VideoViewer.route(file.path));
        } else if (file.audio) {
          await nav.push(AudioViewer.route(file.path));
        } else {
          await nav.push(
            cortexPanelRoute<void>(
              builder: (_) =>
                  _Document(file: file, share: () => _open(file, share: true)),
            ),
          );
        }
        if (mounted) await _reload();
      });

  void _options(SpaceFile file) {
    final starred = _stars.contains(file.key);
    showCortexSheet<void>(
      context: context,
      builder: (ctx) => _Surface(
        outlined: false,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final action in <(IconData, String, VoidCallback)>[
                (Icons.visibility_outlined, l.spaceOpen, () => _open(file)),
                (
                  starred ? Icons.star_rounded : Icons.star_outline_rounded,
                  starred ? l.spaceUnfavorite : l.spaceFavorite,
                  () => _favorite(file),
                ),
                (
                  Icons.ios_share_rounded,
                  l.share,
                  () => _open(file, share: true),
                ),
                (Icons.remove_circle_outline, l.spaceHide, () => _hide(file)),
              ])
                ListTile(
                  leading: VertexIcon(action.$1, color: CortexGlass.ink),
                  title: Text(
                    action.$2,
                    style: TextStyle(color: CortexGlass.ink),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    action.$3();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _select(int tab) {
    _updateView(() => _tab = tab);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }
}
