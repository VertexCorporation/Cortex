part of '../catalog.dart';

extension _PluginPageStateTiles on _PluginPageState {
  Widget _loadingCards(int columns, bool compact, double height, {bool more = false}) {
    Widget bar(double width, double height) => FractionallySizedBox(
      widthFactor: width,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    );
    final scale = MediaQuery.textScalerOf(context);
    final line = scale.scale(compact ? 12 : 13) * 1.35;
    final rowHeight = 24 + math.max(20, scale.scale(compact ? 14 : 16) * 1.2)
        + 4 + scale.scale(12) * 1.2 + 3 * line;
    final rows = pluginSkeletonRows(height, rowHeight, more: more);
    return ExcludeSemantics(
      child: Shimmer.fromColors(
        enabled: !MediaQuery.disableAnimationsOf(context),
        baseColor: _ink.withValues(alpha: .085),
        highlightColor: _ink.withValues(alpha: .18),
        child: Column(
          children: [
            for (int r = 0; r < rows; r++)
              Row(
                spacing: 18,
                children: [
                  for (int c = 0; c < columns; c++)
                    Expanded(
                      child: Padding(
                        key: ValueKey('plugin-skeleton-${r * columns + c}'),
                        padding: EdgeInsets.fromLTRB(
                          4, 12, 4, r == rows - 1 ? 0 : 12,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: compact ? 34 : 44,
                              height: compact ? 34 : 44,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            SizedBox(width: compact ? 8 : 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    height: math.max(
                                      20,
                                      scale.scale(compact ? 14 : 16) * 1.2,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: bar(.75, 13),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(Icons.add, size: 20),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  SizedBox(
                                    height: scale.scale(12) * 1.2,
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: bar(.58, 10),
                                    ),
                                  ),
                                  for (final w in [1.0, .93, .66])
                                    SizedBox(
                                      height: line,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: bar(w, 9),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _tile(Plugin plugin, bool compact) {
    final l = _l(context);
    final linked = catalog.installed[plugin.slug];
    final status = catalog.accountsUnavailable
        ? '—'
        : linked == null
        ? catalog.disconnected.contains(plugin.slug)
              ? '↻ ${l.pluginsConnect}'
              : '＋ ${l.pluginsConnect}'
        : switch (linked.permission) {
            'off' => l.pluginsOff,
            'ask' => '✓ ${l.pluginsAsk}',
            'read_only' => '✓ ${l.pluginsRead}',
            _ => l.pluginsConnected,
          };
    final installed = !catalog.accountsUnavailable && catalog.installed.containsKey(plugin.slug);
    return Semantics(
      button: true,
      label: installed ? _l(context).pluginsConnected : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: catalog.accountsUnavailable ? null : () => _details(linked ?? plugin),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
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
                          child: OverflowText(
                            text: plugin.name,
                            maxLines: 1,

                            style: TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w600,
                              fontSize: compact ? 14 : 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        if (!catalog.accountsUnavailable) VertexIcon(
                          installed ? Icons.more_horiz : Icons.add_rounded,
                          color: _ink,
                          size: 20,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    OverflowText(
                      text: status,
                      maxLines: 1,

                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _muted,
                      ),
                    ),
                    OverflowText(
                      text:
                          '${plugin.description.isEmpty ? plugin.categories.values.map((v) => pluginCategoryLabel(_l(context), v)).join(' · ') : plugin.description}\n\n',
                      maxLines: 3,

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
}
