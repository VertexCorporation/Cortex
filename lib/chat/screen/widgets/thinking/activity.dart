part of '../thinking.dart';

class ActivityFade extends StatelessWidget {
  const ActivityFade({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: child,
      ),
    );
  }
}

class _ActivityLine extends StatelessWidget {
  const _ActivityLine(
    this.icon,
    this.label,
    this.scale, {
    this.live = false,
    this.awaitingApproval = false,
    this.trailing,
  });
  final Widget icon;
  final String label;
  final double scale;
  final bool live;
  final bool awaitingApproval;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final color = _activityInk;
    final shimmer = live && !reduced;
    final text = Text(
      label,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 15 * scale,
        height: 1.44,
        fontWeight: FontWeight.w400,
        color: color,
      ),
    );
    return Semantics(
      liveRegion: live || awaitingApproval,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8 * scale),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              dimension: 21 * scale,
              child: Center(
                child: IconTheme(
                  data: IconThemeData(size: 18 * scale, color: color),
                  child: icon,
                ),
              ),
            ),
            SizedBox(width: 9 * scale),
            Flexible(
              child: AnimatedSize(
                alignment: AlignmentDirectional.topStart,
                duration: reduced ? Duration.zero : const Duration(milliseconds: 170),
                curve: Curves.easeOutCubic,
                child: AnimatedSwitcher(
                  duration: reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 185),
                  // The incoming message can wrap onto a second line.
                  // Keep the outgoing baseline fixed as the box grows.
                  switchInCurve: Curves.easeInQuad,
                  switchOutCurve: Curves.easeInQuad,
                  layoutBuilder: (child, previous) => Stack(
                    alignment: AlignmentDirectional.topStart,
                    children: [...previous, ?child],
                  ),
                  child: KeyedSubtree(
                    key: ValueKey((label, shimmer)),
                    child: shimmer
                        ? RepaintBoundary(
                            child: Shimmer.fromColors(
                              baseColor: color.withValues(alpha: .48),
                              highlightColor: color.withValues(alpha: 1),
                              period: const Duration(milliseconds: 1100),
                              child: text,
                            ),
                          )
                        : text,
                  ),
                ),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 5), trailing!],
          ],
        ),
      ),
    );
  }
}

class ToolActivityWidget extends StatelessWidget {
  const ToolActivityWidget({
    super.key,
    this.activity,
    this.activeTool = '',
    this.steps = const [],
    this.scale = 1,
  });
  final ChatActivity? activity;
  final String activeTool;
  final List<String> steps;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final language = Localizations.localeOf(context).languageCode;
    final rows = [
      ?activity,
      for (final step in steps) ChatActivity.decode(step),
      if (activeTool.isNotEmpty) ChatActivity.decode(activeTool, active: true),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, step) in rows.indexed)
          ActivityFade(
            key: ValueKey(step.id.isEmpty ? 'legacy-$index' : step.id),
            child: _line(step, language),
          ),
      ],
    );
  }

  Widget _line(ChatActivity step, String language) {
    final tr = language == 'tr';
    final name = step.name;
    final active = step.state == ActivityState.running;
    final plugin = name.startsWith('plugin:');
    final discover = name.startsWith('discover:');
    final (icon, turkish, english) = switch (name) {
      'read_document' => (
        Icons.description_outlined,
        ['Belge okunuyor', 'Belge okundu'],
        ['Reading document', 'Read document'],
      ),
      'create_document' => (
        Icons.note_add_outlined,
        ['Belge oluşturuluyor', 'Belge oluşturuldu'],
        ['Creating document', 'Created document'],
      ),
      'edit_document' => (
        Icons.edit_note,
        ['Belge düzenleniyor', 'Belge düzenlendi'],
        ['Editing document', 'Edited document'],
      ),
      'run_python_code' => (
        Icons.terminal,
        ['Kod çalıştırılıyor', 'Kod çalıştırıldı'],
        ['Running code', 'Ran code'],
      ),
      'get_weather' => (
        Icons.cloud_outlined,
        ['Hava durumu kontrol ediliyor', 'Hava durumu kontrol edildi'],
        ['Checking weather', 'Checked weather'],
      ),
      'get_stock_price' => (
        Icons.show_chart,
        ['Piyasalar inceleniyor', 'Piyasalar incelendi'],
        ['Checking prices', 'Checked prices'],
      ),
      'render_chart' => (
        Icons.bar_chart,
        ['Grafik hazırlanıyor', 'Grafik hazırlandı'],
        ['Preparing chart', 'Prepared chart'],
      ),
      'calculate' => (
        Icons.calculate_outlined,
        ['Hesaplanıyor', 'Hesaplandı'],
        ['Calculating', 'Calculated'],
      ),
      'web_search' || 'need_web_search' => (
        Icons.public,
        ['Web’de aranıyor', 'Web araması'],
        ['Searching the web', 'Web search'],
      ),
      'cortex_plugin_discover' => (
        Icons.apps,
        ['Eklentiler inceleniyor', 'Eklentiler incelendi'],
        ['Checking plugins', 'Checked plugins'],
      ),
      _ => (
        Icons.build_outlined,
        ['Araç kullanılıyor', 'Araç kullanıldı'],
        ['Using a tool', 'Used a tool'],
      ),
    };
    // Names in older databases may use a pipe, middle dot or bullet.
    final parts = (plugin ? name.substring(7) : discover ? name.substring(9) : '')
        .split(RegExp(r' *[|·•] *'));
    final app = parts.first.trim();
    final action = parts.skip(1).join(', ').trim();
    final label = plugin || discover
        ? pluginActivityLabel(language, app, action, step.state, discovery: discover)
        : switch (step.state) {
            ActivityState.approval => tr ? 'Onay bekliyor' : 'Awaiting approval',
            ActivityState.failed => tr ? 'Tamamlanamadı' : 'Failed',
            ActivityState.denied => tr ? 'İzin verilmedi' : 'Declined',
            ActivityState.uncertain => tr ? 'Sonuç doğrulanamadı' : 'Outcome unknown',
            _ => (tr ? turkish : english)[active ? 0 : 1],
          };
    return _ActivityLine(
      plugin || discover
          ? pluginActivityIcon('plugin:$app')
          : VertexIcon(icon),
      label,
      scale,
      live: active,
      awaitingApproval: step.state == ActivityState.approval,
    );
  }
}

class WebActivityWidget extends StatefulWidget {
  const WebActivityWidget({
    super.key,
    required this.active,
    required this.sources,
    this.scale = 1,
  });
  final bool active;
  final List<dynamic> sources;
  final double scale;

  @override
  State<WebActivityWidget> createState() => _WebActivityWidgetState();
}

class _WebActivityWidgetState extends State<WebActivityWidget>
    with SingleTickerProviderStateMixin, _Disclosure<WebActivityWidget> {

  @override
  Widget build(BuildContext context) {
    final links = <String, String>{};
    for (final source in widget.sources) {
      final raw = source is Map ? (source['url'] ?? source['link']) : source;
      final uri = raw is String ? Uri.tryParse(raw) : null;
      if (uri == null ||
          !['http', 'https'].contains(uri.scheme) ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        continue;
      }
      final title = source is Map ? source['title'] : null;
      final url = uri.toString();
      if (title is String && title.trim().isNotEmpty) {
        links[url] = '${title.trim()} (${uri.host})';
      } else {
        links[url] ??= uri.host;
      }
    }
    if (!widget.active && links.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context)!;
    final details = _motion.isDismissed && !_isExpanded
        ? const SizedBox.shrink()
        : _details(
            Padding(
              padding: EdgeInsetsDirectional.only(start: 30 * widget.scale),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final entry in links.entries)
                    InkWell(
                      splashFactory: NoSplash.splashFactory,
                      highlightColor: Colors.transparent,
                      onTap: () => openLink(context, entry.key),
                      child: _ActivityLine(
                        const Icon(Icons.open_in_new),
                        entry.value,
                        widget.scale * .92,
                      ),
                    ),
                ],
              ),
            ),
          );
    return ActivityFade(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: links.isNotEmpty,
            expanded: links.isEmpty ? null : _isExpanded,
            child: InkWell(
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              onTap: links.isEmpty
                  ? null
                  : _toggleExpand,
              child: _ActivityLine(
                const VertexIcon(Icons.public),
                widget.active
                    ? l.searching
                    : '${l.webSearchSources} (${links.length})',
                widget.scale,
                live: widget.active,
                trailing: links.isEmpty ? null : _chevron(widget.scale),
              ),
            ),
          ),
          details,
        ],
      ),
    );
  }
}
