import 'package:cortex/chat/messages/activity.dart';
import 'package:cortex/chat/messages/markdown/utils.dart' show openLink;
import 'package:cortex/plugins/catalog.dart' show pluginActivityIcon;
import 'package:cortex/design.dart';

import 'dart:async';

import 'package:cortex/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shimmer/shimmer.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/chat/messages/markdown/parser.dart';
import 'package:cortex/chat/messages/tiles/ai/reveal_text.dart';
import 'package:cortex/chat/messages/tiles/ai/reveal_timeline.dart';

class ThinkingWidget extends StatefulWidget {
  final String content;
  final bool isFinished;
  final String? label;
  final bool autoFadeOut;

  /// Typography/layout multiplier for hosts that scale their message tiles
  /// (the AI message tile). Defaults to 1.0, which is what the in-markdown
  /// usage (`processBlockMatch`) has always used.
  final double scale;

  /// The host message's shared reveal timeline. When provided, the reasoning
  /// text is painted through the SAME [RevealText] glyph pipeline (same fade,
  /// stagger, clock and generation state) as the assistant's main answer, so
  /// a streamed reasoning block animates identically to streamed answer text
  /// instead of appearing as plain typing. Static hosts (message viewer,
  /// markdown blocks) omit it and keep the plain [RichText].
  final RevealTimeline? reveal;

  const ThinkingWidget({
    super.key,
    required this.content,
    this.isFinished = false,
    this.label,
    this.autoFadeOut = false,
    this.scale = 1.0,
    this.reveal,
  });

  @override
  State<ThinkingWidget> createState() => _ThinkingWidgetState();
}

class _ThinkingWidgetState extends State<ThinkingWidget>
    with TickerProviderStateMixin {
  bool _isExpanded = false;
  bool _isVisible = true;
  bool _wasFinished = false;
  List<InlineSpan>? _cachedParsedContent;
  String? _cachedContentText;

  late AnimationController _arrowController;
  late Animation<double> _arrowTurns;

  late AnimationController _contentController;
  late Animation<double> _contentFade;
  late Animation<Offset> _contentSlide;

  // Animation for the "Thinking" -> "Thought" text transition
  late AnimationController _labelTransitionController;
  late Animation<double> _labelFadeOut;
  late Animation<double> _labelFadeIn;

  @override
  void initState() {
    super.initState();
    // Arrow rotation controller
    _arrowController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _arrowTurns = Tween<double>(begin: 0.0, end: 0.5).animate(
      CurvedAnimation(parent: _arrowController, curve: Curves.easeInOut),
    );

    // Content expand animation (Fade + Slide)
    _contentController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _contentFade = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(_contentController);
    _contentSlide =
        Tween<Offset>(begin: const Offset(0.0, -0.1), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _contentController,
            curve: Curves.easeOutQuad,
          ),
        );

    // Label transition animation (Thinking -> Thought)
    _labelTransitionController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _labelFadeOut = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _labelTransitionController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );
    _labelFadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _labelTransitionController,
        curve: const Interval(0.5, 1.0, curve: Curves.easeIn),
      ),
    );

    // Initialize finished state
    _wasFinished = widget.isFinished;
    if (_wasFinished) {
      _labelTransitionController.value = 1.0;
    }

    // Auto fade out logic
    if (widget.autoFadeOut && widget.content.isEmpty) {
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _isVisible = false;
          });
        }
      });
    }
  }

  List<InlineSpan> _getParsedContent(BuildContext context) {
    if (_cachedContentText == widget.content && _cachedParsedContent != null) {
      return _cachedParsedContent!;
    }
    _cachedContentText = widget.content;
    _cachedParsedContent = parseText(
      context,
      widget.content,
      fontSize: 12 * widget.scale,
      isFinished: widget.isFinished,
    );
    return _cachedParsedContent!;
  }

  @override
  void didUpdateWidget(ThinkingWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.content != oldWidget.content) {
      _cachedParsedContent = null;
    }

    // The finished flag changes how the content is parsed (final markdown
    // polish): a completed reasoning block must be re-parsed, not served
    // from the streaming-phase cache.
    if (widget.isFinished != oldWidget.isFinished) {
      _cachedParsedContent = null;
    }

    // A NEW reasoning stream landed on this slot — a regeneration, or a
    // different message recycled into the same list position. The label
    // lifecycle must restart with it: a fresh, still-open stream shimmers
    // "Thinking" again instead of inheriting the previous response's
    // settled "Thought" state. (The finished flag flipping true→false and
    // the content resetting to empty are the two observable stream
    // restarts; neither is tied to expand/collapse.)
    if ((!widget.isFinished && oldWidget.isFinished) ||
        (widget.content.isEmpty && oldWidget.content.isNotEmpty)) {
      _wasFinished = widget.isFinished;
      _labelTransitionController.stop();
      _labelTransitionController.value = widget.isFinished ? 1.0 : 0.0;
    }

    if (widget.isFinished && !_wasFinished) {
      _wasFinished = true;
      _labelTransitionController.forward();
    }
  }

  @override
  void dispose() {
    _arrowController.dispose();
    _contentController.dispose();
    _labelTransitionController.dispose();
    super.dispose();
  }

  void _toggleExpand() {
    if (widget.content.isEmpty) return;
    setState(() {
      _isExpanded = !_isExpanded;
      if (MediaQuery.disableAnimationsOf(context)) {
        _arrowController.value = _contentController.value = _isExpanded ? 1 : 0;
      } else if (_isExpanded) {
        _arrowController.forward();
        _contentController.forward();
      } else {
        _arrowController.reverse();
        _contentController.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_isVisible) {
      return AnimatedSize(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        child: const SizedBox.shrink(),
      );
    }

    final localizations = AppLocalizations.of(context);
    final hasContent = widget.content.isNotEmpty;
    final reduced = MediaQuery.disableAnimationsOf(context);

    // Label texts for both states
    final thinkingLabel =
        widget.label ?? (localizations?.thinking ?? 'Thinking');
    final thoughtLabel = localizations?.thought ?? 'Thought';

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: _isVisible ? 1.0 : 0.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              onTap: hasContent ? _toggleExpand : null,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: 8.0 * widget.scale,
                  horizontal: 0,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.psychology_outlined,
                      size: 19 * widget.scale,
                      color: AppColors.tertiaryColor,
                    ),
                    SizedBox(width: 10 * widget.scale),
                    // Animated text transition from "Thinking" -> "Thought"
                    Flexible(
                      child: AnimatedBuilder(
                        animation: _labelTransitionController,
                        builder: (context, child) {
                          // Show "Thinking" with shimmer when fading out, "Thought" when fading in
                          final showThinking =
                              _labelTransitionController.value < 0.5;
                          final opacity = showThinking
                              ? _labelFadeOut.value
                              : _labelFadeIn.value;

                          final labelText = showThinking
                              ? thinkingLabel
                              : thoughtLabel;

                          // Shimmer while the reasoning stream is open — and
                          // keep it mounted while the label fades out so the
                          // shimmer melts away with the fade instead of
                          // snapping to a flat label. The settled "Thought"
                          // state never shimmers.
                          final showShimmer =
                              showThinking &&
                              (!widget.isFinished ||
                                  _labelTransitionController.isAnimating);

                          return Opacity(
                            opacity: opacity.clamp(0.0, 1.0),
                            child: showShimmer && !reduced
                                ? Shimmer.fromColors(
                                    baseColor: AppColors.tertiaryColor,
                                    highlightColor: AppColors.primaryColor
                                        .withValues(alpha: 0.5),
                                    period: const Duration(milliseconds: 2000),
                                    child: Text(
                                      labelText,
                                      style: TextStyle(
                                        fontSize: 15 * widget.scale,
                                        fontFamily: 'Inter',
                                        fontWeight: FontWeight.w400,
                                        color: AppColors.tertiaryColor,
                                      ),
                                    ),
                                  )
                                : Text(
                                    labelText,
                                    style: TextStyle(
                                      fontSize: 15 * widget.scale,
                                      fontFamily: 'Inter',
                                      fontWeight: FontWeight.w400,
                                      color: AppColors.tertiaryColor,
                                    ),
                                  ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Arrow Icon
                    if (hasContent)
                      RotationTransition(
                        turns: _arrowTurns,
                        child: SvgPicture.asset(
                          'assets/icons/arrov.svg',
                          width: CortexDesign.icon,
                          height: CortexDesign.icon,
                          colorFilter: ColorFilter.mode(
                            AppColors.tertiaryColor,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),

          // Collapsible content with Slide + Fade
          SizeTransition(
            sizeFactor: CurvedAnimation(
              parent: _contentController,
              curve: Curves.easeInOut,
            ),
            alignment: Alignment.topCenter,
            child: FadeTransition(
              opacity: _contentFade,
              child: SlideTransition(
                position: _contentSlide,
                child: Container(
                  margin: EdgeInsets.only(
                    left: 4 * widget.scale,
                    bottom: 8 * widget.scale,
                  ),
                  padding: EdgeInsets.only(
                    left: 12 * widget.scale,
                    top: 4 * widget.scale,
                    bottom: 4 * widget.scale,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: AppColors.tertiaryColor.withValues(alpha: 0.3),
                        width: 2 * widget.scale,
                      ),
                    ),
                  ),
                  child: SelectionArea(child: _buildContentText(context)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The reasoning text. Without a [ThinkingWidget.reveal] timeline this is
  /// the historical plain [RichText] (message viewer, markdown blocks). With
  /// one — the AI message tile — the SAME [RevealText] component paints the
  /// reasoning glyphs on the host message's shared reveal clock, so streamed
  /// reasoning animates exactly like streamed main-answer text: identical
  /// fade duration, stagger, catch-up pacing and generation resets.
  Widget _buildContentText(BuildContext context) {
    final style = TextStyle(
      color: AppColors.primaryColor.inverted.withValues(alpha: 0.8),
      fontSize: 12 * widget.scale,
      height: 1.4,
    );
    final spans = _getParsedContent(context);
    final reveal = widget.reveal;
    if (reveal == null) {
      return RichText(
        text: TextSpan(children: spans, style: style),
      );
    }
    return RevealText(
      timeline: reveal,
      text: TextSpan(style: style, children: spans),
    );
  }
}

class ActivityFade extends StatelessWidget {
  const ActivityFade({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 190),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 4 * (1 - value)),
          child: child,
        ),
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
    this.trailing,
  });
  final Widget icon;
  final String label;
  final double scale;
  final bool live;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final color = AppColors.primaryColor.inverted.withValues(alpha: .69);
    return Semantics(
      liveRegion: live,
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
              child: AnimatedSwitcher(
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 165),
                layoutBuilder: (child, previous) => Stack(
                  alignment: AlignmentDirectional.centerStart,
                  children: [...previous, ?child],
                ),
                child: Text(
                  label,
                  key: ValueKey(label),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15 * scale,
                    height: 1.44,
                    fontWeight: FontWeight.w400,
                    color: color,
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
    final tr = Localizations.localeOf(context).languageCode == 'tr';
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
            child: _line(step, tr),
          ),
      ],
    );
  }

  Widget _line(ChatActivity step, bool tr) {
    // Older conversations store a middle dot or bullet in the display label.
    final name = step.name.startsWith('plugin:')
        ? step.name.replaceFirst(RegExp(r' [·•] '), ' | ')
        : step.name;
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
    final app = discover ? name.substring(9) : '';
    final base = plugin
        ? name.substring(7)
        : discover
        ? (tr ? '$app | Araçlar' : '$app | Tools')
        : (tr ? turkish : english)[active ? 0 : 1];
    final status = switch (step.state) {
      ActivityState.approval => tr ? 'Onay bekliyor' : 'Awaiting approval',
      ActivityState.failed => tr ? 'Tamamlanamadı' : 'Failed',
      ActivityState.denied => tr ? 'İzin verilmedi' : 'Declined',
      ActivityState.uncertain => tr ? 'Sonuç doğrulanamadı' : 'Outcome unknown',
      ActivityState.running when discover => tr ? 'İnceleniyor' : 'Checking',
      ActivityState.running when plugin => tr ? 'Çalışıyor' : 'Running',
      _ => '',
    };
    final label = status.isEmpty
        ? base
        : (plugin || discover ? '$base | $status' : status);
    return _ActivityLine(
      plugin || discover
          ? pluginActivityIcon(discover ? 'plugin:$app' : name)
          : Icon(icon),
      label,
      scale,
      live: active || step.state == ActivityState.approval,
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

class _WebActivityWidgetState extends State<WebActivityWidget> {
  bool expanded = false;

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
        links[url] = '${title.trim()} | ${uri.host}';
      } else {
        links[url] ??= uri.host;
      }
    }
    if (!widget.active && links.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context)!;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 190);
    final details = !expanded
        ? const SizedBox.shrink()
        : ActivityFade(
            child: Padding(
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
            expanded: links.isEmpty ? null : expanded,
            child: InkWell(
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              onTap: links.isEmpty
                  ? null
                  : () => setState(() => expanded = !expanded),
              child: _ActivityLine(
                const Icon(Icons.public),
                widget.active
                    ? l.searching
                    : '${l.featureWebSearchTitle} | ${l.webSearchSources} (${links.length})',
                widget.scale,
                live: widget.active,
                trailing: links.isEmpty
                    ? null
                    : AnimatedRotation(
                        turns: expanded ? .5 : 0,
                        duration: duration,
                        child: Icon(
                          Icons.keyboard_arrow_down,
                          size: 19 * widget.scale,
                          color: AppColors.tertiaryColor,
                        ),
                      ),
              ),
            ),
          ),
          if (duration == Duration.zero)
            details
          else
            AnimatedSize(
              duration: duration,
              alignment: AlignmentDirectional.topStart,
              curve: Curves.easeOutCubic,
              child: details,
            ),
        ],
      ),
    );
  }
}
