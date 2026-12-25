import 'package:cortex/chat/messages/plugin_activity_label.dart';
import 'package:cortex/chat/messages/activity.dart';
import 'package:cortex/chat/messages/markdown/utils.dart' show openLink;
import 'package:cortex/plugins/catalog.dart' show pluginActivityIcon;
import 'package:cortex/brand/icon.dart';

import 'dart:async';

import 'package:cortex/app.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/chat/messages/markdown/parser.dart';
import 'package:cortex/chat/messages/tiles/ai/reveal_text.dart';
import 'package:cortex/chat/messages/tiles/ai/reveal_timeline.dart';

part 'thinking/activity.dart';

Color get _activityInk => AppColors.primaryColor.inverted.withValues(alpha: .69);

// Height, rotation and opacity use the same reversible clock. Clip the
// details at the top edge so already visible rows never slide into place.
mixin _Disclosure<T extends StatefulWidget> on State<T>, TickerProvider {
  bool _isExpanded = false;
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  )..addStatusListener(_onStatus);
  late final _progress = _motion.drive(CurveTween(curve: Curves.easeInOutCubic));
  late final _turns = _progress.drive(Tween<double>(begin: 0, end: .5));
  late final _opacity = _motion.drive(
    CurveTween(curve: const Interval(.12, .94, curve: Curves.easeOut)),
  );

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted) setState(() {});
  }

  void _toggleExpand() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    setState(() => _isExpanded = !_isExpanded);
    if (reduced) {
      _motion.value = _isExpanded ? 1 : 0;
    } else if (_isExpanded) {
      _motion.forward();
    } else {
      _motion.reverse();
    }
  }

  Widget _chevron(double scale) => RotationTransition(
    turns: _turns,
    child: Icon(Icons.keyboard_arrow_down, size: 19 * scale, color: AppColors.tertiaryColor),
  );

  Widget _details(Widget child) => IgnorePointer(
    ignoring: !_isExpanded,
    child: ExcludeSemantics(
      excluding: !_isExpanded,
      child: SizeTransition(
        sizeFactor: _progress,
        alignment: Alignment.topCenter,
        child: FadeTransition(opacity: _opacity, child: child),
      ),
    ),
  );

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }
}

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
    with TickerProviderStateMixin, _Disclosure<ThinkingWidget> {
  bool _isVisible = true;
  bool _wasFinished = false;
  List<InlineSpan>? _cachedParsedContent;
  String? _cachedContentText;

  // Animation for the "Thinking" -> "Thought" text transition
  late AnimationController _labelTransitionController;
  late Animation<double> _labelFadeOut;
  late Animation<double> _labelFadeIn;

  @override
  void initState() {
    super.initState();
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
    _labelTransitionController.dispose();
    super.dispose();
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
          Semantics(
            expanded: hasContent ? _isExpanded : null,
            button: hasContent,
            child: Material(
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
                      VertexIcon(
                        Icons.lightbulb_outline,
                        size: 21 * widget.scale,
                        color: _activityInk,
                      ),
                      SizedBox(width: 9 * widget.scale),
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
                                      baseColor: _activityInk,
                                      highlightColor: AppColors.primaryColor
                                          .withValues(alpha: 0.5),
                                      period: const Duration(milliseconds: 2000),
                                      child: Text(
                                        labelText,
                                        style: TextStyle(
                                          fontSize: 15 * widget.scale,
                                          fontFamily: 'Inter',
                                          fontWeight: FontWeight.w400,
                                          color: _activityInk,
                                        ),
                                      ),
                                    )
                                  : Text(
                                      labelText,
                                      style: TextStyle(
                                        fontSize: 15 * widget.scale,
                                        fontFamily: 'Inter',
                                        fontWeight: FontWeight.w400,
                                        color: _activityInk,
                                      ),
                                    ),
                            );
                          },
                        ),
                      ),

                      if (hasContent) ...[
                        const SizedBox(width: 5),
                        _chevron(widget.scale),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),

          _details(
            Container(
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
      fontFamily: DefaultTextStyle.of(context).style.fontFamily,
      color: AppColors.primaryColor.inverted.withValues(alpha: 0.8),
      fontSize: 12 * widget.scale,
      height: 1.4,
    );
    final spans = _getParsedContent(context);
    final reveal = widget.reveal;
    if (reveal == null) {
      return RichText(
        textScaler: MediaQuery.textScalerOf(context),
        text: TextSpan(children: spans, style: style),
      );
    }
    return RevealText(
      timeline: reveal,
      text: TextSpan(style: style, children: spans),
    );
  }
}
