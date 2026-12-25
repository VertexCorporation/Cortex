import 'package:cortex/brand/refresh.dart';
import 'package:cortex/design.dart';
import 'package:cortex/overflow.dart';
import 'package:cortex/search_results.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/search_bar.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/screen.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/appbar.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/settings/preferences.dart';

import 'dart:async';

import 'package:flutter_svg/flutter_svg.dart';

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart' show PdfViewer;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chat/messages/viewer.dart';
import '../arts/video_preview.dart';
import '../chat/services/database.dart';
import '../chat/services/document_artifacts.dart';
import '../glass.dart';
import '../l10n/app_localizations.dart';
import '../rag/extractors.dart';
import '../theme.dart';
import 'store.dart';
import 'source.dart';

class SpacePage extends StatefulWidget {
  const SpacePage({super.key});

  static void open(BuildContext context) {
    FocusManager.instance.primaryFocus?.unfocus();
    context.findAncestorStateOfType<MainScreenState>()?.openSpace();
  }

  @override
  State<SpacePage> createState() => _SpacePageState();
}

class _SpacePageState extends State<SpacePage> with WidgetsBindingObserver {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  late final StreamSubscription<User?> _auth;
  Timer? _timer;
  SpaceStore? _store;
  List<SpaceFile> _items = [];
  Set<String> _stars = {};
  final _leaving = <String>{};

  Future<void> _fadeOut(Iterable<SpaceFile> files) async {
    final keys = files.map((f) => f.key).toSet();
    if (keys.isEmpty || MediaQuery.disableAnimationsOf(context)) return;
    setState(() => _leaving.addAll(keys));
    await Future<void>.delayed(CortexMotion.fade);
    if (mounted) setState(() => _leaving.removeAll(keys));
  }
  int _tab = 0, _version = 0;
  bool _byName = false, _failed = false, _checking = false;
  String? get _uid => FirebaseAuth.instance.currentUser?.uid;
  AppLocalizations get l => AppLocalizations.of(context)!;

  @override
  void initState() {
    super.initState();
    _tab = Pref.space.value;
    WidgetsBinding.instance.addObserver(this);
    _auth = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted) return;
      _version++;
      setState(() {
        _leaving.clear();
        _items = [];
        _stars = {};
        _store = null;
        _failed = false;
      });
      _reload();
    });
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _prune());
  }

  @override
  void dispose() {
    _auth.cancel();
    _timer?.cancel();
    _search.dispose();
    _scroll.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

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
        setState(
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
      setState(() {
        _failed = false;
        _items = files;
        _store = store;
        _stars = store.favorites;
      });
    } catch (_) {
      if (mounted && version == _version) setState(() => _failed = true);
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
      await SpaceSource.remember(path, picked.identifier);
      paths.add(path);
    }
    if (!mounted || store.uid != _uid) return;
    final added = await store.add(paths);
    if (!mounted || store.uid != _uid) return;
    if (!added) {
      _notice(l.spaceUnavailable);
      return;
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
      setState(() => _stars = store.favorites);
    }
  });

  Future<void> _hide(SpaceFile file) => _run((store) async {
    await store.hide(file);
    if (!mounted || store.uid != _uid) return;
    await _fadeOut([file]);
    if (!mounted || store.uid != _uid) return;
    _version++;
    setState(() => _items = _items.where((e) => e.key != file.key).toList());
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
    setState(() => _tab = tab);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  List<SpaceFile> get _results {
    final query = _search.text.trim().toLowerCase();
    final files = _items
        .where(
          (f) =>
              (_tab != 1 || _stars.contains(f.key)) &&
              (f.name.toLowerCase().contains(query) ||
                  f.title.toLowerCase().contains(query)),
        )
        .toList();
    if (_tab == 0) {
      files.sort((a, b) {
        final aStar = _stars.contains(a.key);
        final bStar = _stars.contains(b.key);
        return aStar == bStar
            ? b.timestamp.compareTo(a.timestamp)
            : aStar
            ? -1
            : 1;
      });
      if (query.isEmpty && files.length > 20) {
        files.removeRange(20, files.length);
      }
    }
    if (_byName) {
      files.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    }
    if (!_byName && _tab != 0) {
      files.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }
    return files;
  }

  @override
  Widget build(BuildContext context) {
    final files = _results;
    final ink = CortexGlass.ink;
    final labels = [l.spaceSuggested, l.spaceFavorites, l.categoryAll];
    return Scaffold(
      backgroundColor: AppColors.background,
      extendBodyBehindAppBar: true,
      appBar: CortexAppBar(
        scrollController: _scroll,
        leadingMode: CortexLeadingMode.axon,

        titleText: l.spaceTitle,
        actionButton: _Surface(
          child: IconButton(
            onPressed: _store == null ? null : _pick,
            tooltip: l.add,
            icon: VertexIcon(Icons.add, color: ink),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 940),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: Column(
                children: [
                  Expanded(
                    child: SearchResults(
                      (_search.text,_store==null,_failed),
                      child: _failed
                          ? Center(
                              child: TextButton(
                                onPressed: _reload,
                                child: Text(l.retry),
                              ),
                            )
                          : _store == null
                          ? const CortexSkeleton(LoadingLayout.files)
                          : files.isEmpty
                          ? Center(
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SvgPicture.asset(
                                      'assets/icons/off/space.svg',
                                      width: 62,
                                      height: 62,
                                      colorFilter: ColorFilter.mode(
                                        ink.withValues(alpha: .48),
                                        BlendMode.srcIn,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      _search.text.isNotEmpty
                                          ? l.spaceNoMatches
                                          : _tab == 1
                                          ? l.spaceNoFavorites
                                          : l.spaceEmpty,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: ink.withValues(alpha: .72),
                                        fontSize: 16,
                                      ),
                                    ),
                                    if (_items.isEmpty && _search.text.isEmpty)
                                      TextButton(
                                        onPressed: _pick,
                                        child: Text(l.add),
                                      ),
                                  ],
                                ),
                              ),
                            )
                          : LayoutBuilder(
                              builder: (context, size) => ScrollFog(
                                scrollController: _scroll,
                                topFogHeight:
                                    MediaQuery.sizeOf(context).height * .02,
                                showBottom: false,
                                child: CortexRefresh(
                                  onRefresh: _reload,
                                  child: GridView.builder(
                                    controller: _scroll,
                                    keyboardDismissBehavior:
                                        ScrollViewKeyboardDismissBehavior
                                            .onDrag,
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: EdgeInsets.only(
                                      top:
                                          MediaQuery.paddingOf(context).top +
                                          10,
                                      bottom: 16,
                                    ),
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: size.maxWidth > 700
                                              ? 4
                                              : size.maxWidth > 490
                                              ? 3
                                              : 2,
                                          crossAxisSpacing: 14,
                                          mainAxisSpacing: 14,
                                        ),
                                    itemCount: files.length,
                                    itemBuilder: (_, i) {
                                      final file = files[i];
                                      final leaving = _leaving.contains(file.key);
                                      return TweenAnimationBuilder<double>(
                                        key: ValueKey(file.key),
                                        tween: Tween(begin: 0, end: leaving ? 0 : 1),
                                        duration: CortexMotion.of(context, CortexMotion.fade),
                                        curve: Curves.easeInOut,
                                        builder: (_, opacity, child) => IgnorePointer(
                                          ignoring: leaving,
                                          child: Opacity(opacity: opacity, child: child),
                                        ),
                                        child: _Tile(
                                        file: file,
                                        starred: _stars.contains(file.key),
                                        open: () => _open(file),
                                        options: () => _options(file),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  CortexSearchBar(
                    key: IntrovertNotificationService.spaceSearch,
                    controller: _search,
                    hintText: l.spaceSearch,
                    onChanged: (_) => _select(_tab),
                    trailing: PopupMenuButton<int>(
                      tooltip: l.spaceMore,
                      icon: VertexIcon(Icons.tune_rounded, color: ink),
                      position: PopupMenuPosition.over,
                      offset: const Offset(0, -12),
                      color: CortexGlass.dialog,
                      shape: CortexGlass.shape,
                      onSelected: (i) {
                        if (i == 5) {
                          _reload();
                          return;
                        }
                        if (i < 3) {
                          _select(i);
                          return;
                        }
                        _byName = i == 4;
                        _select(_tab);
                      },
                      itemBuilder: (_) => [
                        for (var i = 0; i < labels.length; i++)
                          CheckedPopupMenuItem(
                            value: i,
                            checked: i == _tab,
                            child: Text(labels[i]),
                          ),
                        const PopupMenuDivider(),
                        CheckedPopupMenuItem(
                          value: 3,
                          checked: !_byName,
                          child: Text(l.spaceRecent),
                        ),
                        CheckedPopupMenuItem(
                          value: 4,
                          checked: _byName,
                          child: Text(l.spaceName),
                        ),
                        PopupMenuItem(value: 5, child: Text(l.spaceRefresh)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Surface extends StatelessWidget {
  const _Surface({required this.child, this.outlined = true});
  final Widget child;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(28);
    return GlassClip(
      radius: radius,
      child: Material(
        color: CortexGlass.fill,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: outlined
              ? BorderSide(color: CortexGlass.line)
              : BorderSide.none,
        ),
        child: child,
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.file,
    required this.starred,
    required this.open,
    required this.options,
  });
  final SpaceFile file;
  final bool starred;
  final VoidCallback open, options;

  @override
  Widget build(BuildContext context) {
    final ink = CortexGlass.ink;
    final icon = file.audio
        ? Icons.music_note_outlined
        : file.video
        ? Icons.play_circle_outline
        : file.extension == '.html'
        ? Icons.language
        : Icons.description_outlined;
    final preview = Center(
      child: VertexIcon(
        icon,
        size: 28,
        color: AppColors.currentTheme == 'light'
            ? const Color(0xFF476290)
            : const Color(0xFFB5C8F2),
      ),
    );
    return Material(
      color: CortexGlass.fill,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: CortexGlass.line),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (file.image)
            Image.file(
              File(file.path),
              fit: BoxFit.cover,
              cacheWidth: 480,
              errorBuilder: (_, _, _) => preview,
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: file.video ? VideoCard(path: file.path) : preview,
                ),
                Divider(height: 1, color: CortexGlass.line),
                Padding(
                  padding: const EdgeInsets.all(11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OverflowText(
                        text: file.name,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 15,
                          color: ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      OverflowText(
                        text: file.extension.isEmpty
                            ? AppLocalizations.of(context)!.actionFile
                            : file.extension.substring(1).toUpperCase(),
                        maxLines: 1,
                        style: TextStyle(
                          color: ink.withValues(alpha: .68),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          Positioned.fill(
            child: Semantics(
              label: file.name,
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: open,
                onLongPress: options,
              ),
            ),
          ),
          if (starred)
            const PositionedDirectional(
              start: 9,
              top: 9,
              child: IgnorePointer(
                child: CircleAvatar(
                  radius: 13,
                  backgroundColor: Colors.black54,
                  child: VertexIcon(
                    Icons.star_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          PositionedDirectional(
            end: 0,
            top: 0,
            child: IconButton(
              tooltip: AppLocalizations.of(context)!.spaceMore,
              onPressed: options,
              icon: CircleAvatar(
                radius: 13,
                backgroundColor: file.image
                    ? Colors.black45
                    : Colors.transparent,
                child: VertexIcon(
                  Icons.more_horiz,
                  color: file.image ? Colors.white : ink,
                  size: 19,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Document extends StatefulWidget {
  const _Document({required this.file, required this.share});
  final SpaceFile file;
  final VoidCallback share;
  @override
  State<_Document> createState() => _DocumentState();
}

class _DocumentState extends State<_Document> {
  late final Future<String?> _text = _read();
  Future<String?> _read() async {
    final file = File(widget.file.path);
    if (await file.length() > 10 * 1024 * 1024) return null;
    final ext = widget.file.extension;
    if (ext == '.patch') return file.readAsString();
    if (ext.isEmpty || !DocTextExtractor.supportsOnDevice(ext.substring(1))) {
      return null;
    }
    return DocTextExtractor().extractText(file.path);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final file = widget.file;
    return Scaffold(
      appBar: AppBar(
        title: Text(file.name),
        actions: [
          IconButton(
            icon: const VertexIcon(Icons.ios_share),
            tooltip: l.share,
            onPressed: widget.share,
          ),
        ],
      ),
      body: file.extension == '.pdf'
          ? PdfViewer.file(file.path)
          : FutureBuilder<String?>(
              future: _text,
              builder: (_, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const CortexSkeleton(LoadingLayout.files);
                }
                if (snapshot.data?.trim().isNotEmpty != true) {
                  return Center(
                    child: TextButton.icon(
                      onPressed: widget.share,
                      icon: const VertexIcon(Icons.ios_share),
                      label: Text(l.share),
                    ),
                  );
                }
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: SelectableText(snapshot.data!),
                );
              },
            ),
    );
  }
}
