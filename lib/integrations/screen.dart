import 'dart:async';

import 'package:cortex/app.dart';
import 'package:cortex/login/upgrade.dart';
import 'package:cortex/navigation.dart';
import 'package:cortex/theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import 'catalog.dart';

void openIntegrations() {
  navigateToScreen(
    StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      initialData: FirebaseAuth.instance.currentUser,
      builder: (_, snapshot) {
        final user = snapshot.data;
        final uid = user == null || user.isAnonymous ? null : user.uid;
        return IntegrationsScreen(key: ValueKey(uid), uid: uid);
      },
    ),
    direction: const Offset(1, 0),
  );
}

class IntegrationsScreen extends StatefulWidget {
  const IntegrationsScreen({super.key, this.uid, this.catalog});
  final String? uid;
  final Catalog? catalog;
  @override
  State<IntegrationsScreen> createState() => _IntegrationsState();
}

class _IntegrationsState extends State<IntegrationsScreen>
    with WidgetsBindingObserver {
  late final Catalog? api =
      widget.catalog ??
      (widget.uid == null ? null : FulcrumCatalog(widget.uid!));
  final search = TextEditingController();
  final entries = <String, Toolkit>{};
  final cursors = <String>{};
  String? lang, next;
  bool busy = false,
      failed = false,
      connectedOnly = false,
      acting = false,
      returning = false;
  int generation = 0;
  Timer? debounce;
  String t(String tr, String en) => lang == 'tr' ? tr : en;
  Color get ink => AppColors.primaryColor.inverted;
  bool get sample => api == null || failed && entries.isEmpty;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final code = Localizations.localeOf(context).languageCode;
    if (lang != code) {
      lang = code;
      reload();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    debounce?.cancel();
    search.dispose();
    if (widget.catalog == null) (api as FulcrumCatalog?)?.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (returning && state == AppLifecycleState.resumed) {
      returning = false;
      reload();
    }
  }

  Future<void> reload({bool more = false}) async {
    debounce?.cancel();
    final ticket = ++generation;
    final cursor = more ? next : null;
    setState(() {
      if (!more) {
        entries.clear();
        cursors.clear();
        next = null;
      }
      failed = false;
      busy = api != null;
    });
    if (api == null) return;
    try {
      final page = await api!.list(lang!, search.text.trim(), cursor);
      if (!mounted || ticket != generation) return;
      setState(() {
        for (final item in page.items) {
          entries[item.slug] = item;
        }
        final token = page.next;
        next = token != null && cursors.add(token) ? token : null;
        busy = false;
      });
    } catch (_) {
      if (mounted && ticket == generation)
        setState(() {
          failed = true;
          busy = false;
        });
    }
  }

  void changed(String value) {
    debounce?.cancel();
    generation++;
    if (sample) {
      setState(() {});
      return;
    }
    setState(() {
      busy = true;
      entries.clear();
      next = null;
    });
    debounce = Timer(const Duration(milliseconds: 350), reload);
  }

  Map<String, String> get modes => {
    'ask': t('Her seferinde sor', 'Always ask'),
    'read_only': t('Yalnızca oku', 'Read only'),
    'off': t('Erişimi durdur', 'Disable access'),
    'allow': t('Sormadan izin ver', 'Allow without asking'),
  };
  Future<void> details(Toolkit item) async {
    final previewing = sample;
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      backgroundColor: AppColors.background,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  logo(item),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      item.name,
                      style: TextStyle(
                        color: ink,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (item.description.isNotEmpty)
                Text(
                  item.description,
                  style: TextStyle(color: ink, height: 1.45),
                ),
              if (item.count > 0)
                Text(t('${item.count} araç', '${item.count} tools')),
              const SizedBox(height: 16),
              if (previewing) ...[
                Text(
                  api == null
                      ? t(
                          'Hesap bağlamak için Cortex’e giriş yap.',
                          'Sign in to Cortex to connect an account.',
                        )
                      : t(
                          'Önizleme · Bağlantı hizmetine ulaşılamıyor.',
                          'Preview · Connection service unavailable.',
                        ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(ctx, 'docs'),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(t('Composio’da incele', 'View on Composio')),
                ),
                if (api == null)
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, 'login'),
                    child: Text(t('Giriş yap', 'Sign in')),
                  ),
              ] else if (!item.connected) ...[
                Text(
                  t(
                    'İzinleri tarayıcıda kontrol edip onayladıktan sonra Cortex’e dön.',
                    'Review permissions in your browser, then return to Cortex.',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(ctx, 'connect'),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(t('Hesap bağla', 'Connect account')),
                ),
              ] else ...[
                Text(
                  t('Cortex erişimi', 'Cortex permissions'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                for (final mode in modes.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(mode.value),
                    trailing: item.permission == mode.key
                        ? Icon(Icons.check_rounded, color: ink)
                        : null,
                    onTap: () => Navigator.pop(ctx, mode.key),
                  ),
                if (item.account?.isNotEmpty == true)
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, 'disconnect'),
                    child: Text(
                      t('Bağlantıyı kes', 'Disconnect'),
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null || acting) return;
    if (action == 'login') {
      navigateToScreen(
        const UpgradeAccountScreen(showLoginFirst: true),
        direction: const Offset(0, 1),
      );
      return;
    }
    if (action == 'allow' || action == 'disconnect') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(item.name),
          content: Text(
            action == 'allow'
                ? t(
                    'Cortex bu hesapta değişiklik yapan işlemleri de sormadan çalıştırabilir.',
                    'Cortex may also make changes without asking.',
                  )
                : t(
                    'Bu hesabın Cortex bağlantısı kesilsin mi?',
                    'Disconnect this account from Cortex?',
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Vazgeç', 'Cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                action == 'allow'
                    ? modes['allow']!
                    : t('Bağlantıyı kes', 'Disconnect'),
              ),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
    }
    setState(() => acting = true);
    try {
      if (action == 'docs' || action == 'connect') {
        final url = action == 'docs'
            ? Uri.https('docs.composio.dev', '/toolkits/${item.slug}')
            : await api!.connect(item.slug);
        if (!mounted) return;
        returning = action == 'connect';
        if (!await launchUrl(url, mode: LaunchMode.externalApplication))
          throw StateError('Browser unavailable');
      } else {
        if (action == 'disconnect') {
          await api!.disconnect(item.account!);
        } else {
          await api!.permission(item.slug, action);
        }
        if (mounted) await reload();
      }
    } catch (_) {
      returning = false;
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'İşlem tamamlanamadı. Tekrar dene.',
                'Could not complete the action. Try again.',
              ),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => acting = false);
    }
  }

  Widget logo(Toolkit item) {
    final url = item.logo;
    final fallback = Center(
      child: Text(
        item.name.isEmpty ? '•' : item.name.characters.first.toUpperCase(),
        style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
    return Container(
      width: 42,
      height: 42,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(13),
      ),
      child: url == null
          ? fallback
          : Uri.parse(url).path.endsWith('.svg')
          ? SvgPicture.network(url, errorBuilder: (_, __, ___) => fallback)
          : Image.network(
              url,
              cacheWidth: 96,
              errorBuilder: (_, __, ___) => fallback,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = search.text.trim().toLowerCase();
    final items =
        (sample
                ? preview.where(
                    (i) =>
                        i.name.toLowerCase().contains(q) || i.slug.contains(q),
                  )
                : entries.values)
            .where((i) => sample || !connectedOnly || i.connected)
            .toList();
    final muted = ink.withValues(alpha: .68);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: ink,
        centerTitle: true,
        title: Text(
          t('Eklentiler', 'Extensions'),
          style: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
            fontSize: 18,
          ),
        ),
        actions: [
          if (api != null)
            IconButton(
              tooltip: t('Yenile', 'Refresh'),
              onPressed: busy || acting ? null : reload,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: RefreshIndicator(
              onRefresh: reload,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                itemCount: items.length + 2,
                itemBuilder: (context, index) {
                  if (index == 0)
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: search,
                          onChanged: changed,
                          onSubmitted: (_) => reload(),
                          textInputAction: TextInputAction.search,
                          style: TextStyle(color: ink),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: ink.withValues(alpha: .055),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide.none,
                            ),
                            hintText: t('Uygulama ara', 'Search apps'),
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: muted,
                            ),
                            suffixIcon: search.text.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.close),
                                    onPressed: () {
                                      search.clear();
                                      changed('');
                                    },
                                  ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (!sample)
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final only in [false, true])
                                ChoiceChip(
                                  showCheckmark: false,
                                  label: Text(
                                    only
                                        ? t('Bağlı', 'Connected')
                                        : t('Tümü', 'All'),
                                  ),
                                  selected: connectedOnly == only,
                                  onSelected: (_) =>
                                      setState(() => connectedOnly = only),
                                ),
                            ],
                          ),
                        if (sample)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t('Composio önizlemesi', 'Composio preview'),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  api == null
                                      ? t(
                                          'Bağlantılarını yönetmek için giriş yap.',
                                          'Sign in to manage your connections.',
                                        )
                                      : t(
                                          'Canlı katalog yüklenemedi. Şimdilik örnek uygulamaları inceleyebilirsin.',
                                          'Live catalog unavailable. Browse a selection of apps for now.',
                                        ),
                                  style: TextStyle(color: muted),
                                ),
                                TextButton(
                                  onPressed: api == null
                                      ? () {
                                          navigateToScreen(
                                            const UpgradeAccountScreen(
                                              showLoginFirst: true,
                                            ),
                                            direction: const Offset(0, 1),
                                          );
                                        }
                                      : reload,
                                  child: Text(
                                    api == null
                                        ? t('Giriş yap', 'Sign in')
                                        : t('Tekrar dene', 'Retry'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 16),
                        if (acting) const LinearProgressIndicator(),
                        Text(
                          sample ? t('Uygulamalar', 'Apps') : 'Composio',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                    );
                  if (index > items.length) {
                    if (busy)
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(28),
                          child: CircularProgressIndicator.adaptive(),
                        ),
                      );
                    if (next != null)
                      return TextButton(
                        onPressed: () => reload(more: true),
                        child: Text(
                          failed
                              ? t('Tekrar dene', 'Retry')
                              : t('Daha fazla göster', 'Show more'),
                        ),
                      );
                    if (items.isEmpty)
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Text(
                          connectedOnly && !sample
                              ? t(
                                  'Bağlı uygulama bulunamadı.',
                                  'No connected apps found.',
                                )
                              : t('Sonuç bulunamadı.', 'No results.'),
                          textAlign: TextAlign.center,
                        ),
                      );
                    return const SizedBox.shrink();
                  }
                  final item = items[index - 1];
                  final detail = item.connected
                      ? [
                          t('Bağlı', 'Connected'),
                          modes[item.permission],
                        ].whereType<String>().join(' · ')
                      : item.description;
                  return ListTile(
                    key: ValueKey(item.slug),
                    contentPadding: const EdgeInsets.symmetric(vertical: 4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: logo(item),
                    title: Text(
                      item.name,
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    subtitle: detail.isEmpty
                        ? null
                        : Text(
                            detail,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: muted, fontSize: 13),
                          ),
                    trailing: Icon(
                      item.connected
                          ? Icons.check_circle_outline_rounded
                          : Icons.chevron_right_rounded,
                      color: muted,
                    ),
                    onTap: acting ? null : () => details(item),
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
