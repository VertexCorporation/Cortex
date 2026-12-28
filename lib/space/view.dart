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
import 'package:cortex/sync/controller.dart';
import 'package:provider/provider.dart';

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
import '../chat/services/storage.dart';
import '../chat/services/document_artifacts.dart';
import '../glass.dart';
import '../l10n/app_localizations.dart';
import '../rag/extractors.dart';
import '../theme.dart';
import 'store.dart';
import 'source.dart';

part 'view/cards.dart';
part 'view/actions.dart';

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
  late final StreamSubscription<Set<String>> _changes;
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
    _changes = ChatStorageService.externalChangeStream.listen((_) {
      if (mounted) unawaited(_reload());
    });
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
    _changes.cancel();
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
      extendBodyBehindAppBar: false,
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
        bottom: false, top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 940),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned.fill(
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
                          ? Padding(
                              padding: EdgeInsets.zero,
                              child: LayoutBuilder(
                                builder: (_, size) => CortexSkeleton(
                                  LoadingLayout.files,
                                  showHeader: false,
                                  columns: size.maxWidth > 700 ? 4 : size.maxWidth > 490 ? 3 : 2,
                                ),
                              ),
                            )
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
                                bottomFogHeight: MediaQuery.paddingOf(context).bottom + 16,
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
                                      top: 10,
                                      bottom: MediaQuery.paddingOf(context).bottom + 100,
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
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: MediaQuery.paddingOf(context).bottom + 16,
                    child: CortexSearchBar(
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
                  )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _updateView(void Function() change) => setState(change);
}
