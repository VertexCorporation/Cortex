import 'ai/search_media.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/chat/messages/activity.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
import 'package:cortex/brand/mascot.dart';

import 'package:flutter/scheduler.dart';
import 'package:shimmer/shimmer.dart';

import 'ai/reveal_timeline.dart';
import 'ai/reveal_text.dart';

import 'package:cortex/app.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/local_media.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:provider/provider.dart';

import '../../../library/utils.dart';
import '../../../theme.dart';
import '../messages.dart';

import 'package:cortex/chat/messages/markdown/parser.dart';
import 'package:cortex/chat/screen/widgets/thinking.dart';
import 'package:cortex/chat/screen/widgets/bottom/sources.dart';
import 'package:cortex/chat/screen/widgets/sources.dart' show Source;
import 'package:cortex/l10n/app_localizations.dart';

import 'package:flutter/services.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/services/chat_failure.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/server/credits.dart';

import '../../../notifications/introvert.dart';
import '../options/change.dart';
import '../options/panel.dart';

import 'package:cortex/chat/services/tts.dart';
import 'package:cortex/chat/services/flow.dart';
import 'package:cortex/arts/provider.dart';
import 'package:gallery_saver_plus/gallery_saver.dart';
import 'package:pasteboard/pasteboard.dart';

part 'ai/error.dart';

part 'ai/header.dart';

part 'ai/content.dart';

part 'ai/options.dart';

part 'ai/reveal.dart';
part 'ai/rendering.dart';

class AiStreamFinishedNotification extends Notification {
  const AiStreamFinishedNotification();
}

/// Sent while the visual reveal grows so the message list can keep the latest
/// revealed line visible without taking control away from a user scrolling up.
class AiMessageRevealNotification extends Notification {
  const AiMessageRevealNotification();
}

class AIMessageTile extends StatefulWidget {
  final Message message;
  final String avatarPath;
  final Widget? embeddedMedia;
  final bool mediaAboveText;
  final VoidCallback? onFadeOutComplete;
  final VoidCallback? onReport;
  final void Function({String? newModelId})? onRegenerate;
  final VoidCallback? onStop;
  final List<InlineSpan>? parsedSpans;
  // "Continue generating" affordance for server-reported truncated responses
  // (`isIncomplete`). Rendered inside the truncation notice when provided.
  final VoidCallback? onContinue;

  const AIMessageTile({
    super.key,
    required this.message,
    required this.avatarPath,
    this.embeddedMedia,
    this.mediaAboveText = true,
    this.onFadeOutComplete,
    this.onReport,
    this.onRegenerate,
    this.onStop,
    this.parsedSpans,
    this.onContinue,
  });

  @override
  State<AIMessageTile> createState() => _AIMessageTileState();
}

class _AIMessageTileState extends State<AIMessageTile>
    with TickerProviderStateMixin {
  late final AnimationController _entryCtl;
  late final Animation<double> _entryScaleAnim;
  late final AnimationController _fadeCtl;
  late final Animation<double> _fadeAnim;
  late final AnimationController _thinkPulseCtl;
  late final Animation<double> _thinkPulseAnim;
  late final AnimationController _thinkRotateCtl;
  late final AnimationController _headerEntryCtl;
  late final Animation<double> _headerEntryAnim;
  late final AnimationController _regenerationExitCtl;
  late final Animation<double> _regenerationExitAnim;
  // Provider updates can finish between two frames. Only the first
  // mount of a fresh answer should animate, never scroll-back or history.
  static final _seen = Expando<bool>();
  late final RevealTimeline _reveal;
  late final Ticker _revealTicker;
  Duration _previousFrame = Duration.zero;
  bool _finishNotificationSent = false;
  bool _completionScheduled = false;
  bool _isRegenerating = false;
  String _pendingRegenerationText = '';
  bool _pendingRegenerationComplete = false;
  Message? _regenerationMessage;
  Widget? _regenerationEmbeddedMedia;
  bool get _visualComplete => _reveal.visualComplete;

  final Map<String, List<InlineSpan>> _parseCache = {};

  late bool _isInitialLoad;

  @override
  void initState() {
    super.initState();
    _isInitialLoad = !widget.message.isThinking && !widget.message.isError;
    final animateBurst = !widget.message.fromHistory &&
        !widget.message.isError &&
        !widget.message.isThinking &&
        widget.message.displayableText.isNotEmpty &&
        _seen[widget.message.notifier] != true;
    _seen[widget.message.notifier] = true;
    _reveal = RevealTimeline()
      ..reset(
        widget.message.displayableText,
        complete: !widget.message.isThinking,
        showImmediately: !animateBurst && (!widget.message.isThinking || widget.message.fromHistory),
      );
    _finishNotificationSent = !widget.message.isThinking && !animateBurst;
    _revealTicker = createTicker((elapsed) {
      final delta = elapsed - _previousFrame;
      _previousFrame = elapsed;
      _reveal.advance(delta);
      if (!_reveal.needsFrames) _revealTicker.stop();
    });
    _reveal.addListener(_onRevealChanged);
    widget.message.notifier.addListener(_onStreamToken);
    _entryCtl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _entryScaleAnim = CurvedAnimation(
      parent: _entryCtl,
      curve: Curves.elasticOut,
    );
    _fadeCtl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _fadeAnim = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _fadeCtl, curve: Curves.easeOut));
    _thinkPulseCtl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _thinkPulseAnim = Tween<double>(
      begin: 1.0,
      end: 1.15,
    ).animate(CurvedAnimation(parent: _thinkPulseCtl, curve: Curves.easeInOut));
    _thinkRotateCtl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    );

    if (widget.message.isThinking && !widget.message.isError) {
      _thinkPulseCtl.repeat(reverse: true);
      _thinkRotateCtl.repeat();
      _entryCtl.forward();
    }

    _headerEntryCtl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _headerEntryAnim = CurvedAnimation(
      parent: _headerEntryCtl,
      curve: Curves.easeOut,
    );
    _regenerationExitCtl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _regenerationExitAnim = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(parent: _regenerationExitCtl, curve: Curves.easeOutCubic),
    );
    _regenerationExitCtl.addStatusListener(_onRegenerationExitStatus);

    // Activity and approval can precede the first text token by seconds.
    if (widget.message.isThinking && !widget.message.isError) {
      _headerEntryCtl.forward();
    }

    if (widget.message.isError) {
      _fadeCtl.value = 0.0;
    } else {
      if (widget.message.opacity == 1 && !widget.message.fromHistory) {
        _fadeCtl.forward(from: 0);
      } else {
        _fadeCtl.value = widget.message.opacity;
      }
    }

    if (!widget.message.isThinking &&
        (widget.message.displayableText.isNotEmpty ||
            widget.message.toolSteps.isNotEmpty ||
            widget.message.webSearchSources?.isNotEmpty == true ||
            widget.message.hasAttachments ||
            widget.embeddedMedia != null)) {
      _headerEntryCtl.value = 1.0;
      _entryCtl.value = 1.0;
    }
    if (_reveal.needsFrames) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startRevealClock();
      });
    }
  }

  @override
  void dispose() {
    widget.message.notifier.removeListener(_onStreamToken);
    _entryCtl.dispose();
    _fadeCtl.dispose();
    _thinkPulseCtl.dispose();
    _thinkRotateCtl.dispose();
    _headerEntryCtl.dispose();
    _regenerationExitCtl.dispose();
    _revealTicker.dispose();
    _reveal.removeListener(_onRevealChanged);
    _reveal.dispose();
    super.dispose();
  }

  void _startRevealClock() {
    if (!_isRegenerating && !_revealTicker.isActive && _reveal.needsFrames) {
      _previousFrame = Duration.zero;
      _revealTicker.start();
    }
  }

  void _onRegenerationExitStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _completeRegenerationExit();
    }
  }

  @override
  void didUpdateWidget(covariant AIMessageTile old) {
    super.didUpdateWidget(old);
    if (old.message.notifier != widget.message.notifier) {
      _seen[widget.message.notifier] = true;
      old.message.notifier.removeListener(_onStreamToken);
      widget.message.notifier.addListener(_onStreamToken);
    }
    final String logPrefix = "[AIMessageTile.didUpdateWidget]";

    // 1. Stream Starting Logic
    final bool isStreamStarting =
        (old.message.displayableText.isEmpty && old.embeddedMedia == null) &&
        (widget.message.displayableText.isNotEmpty ||
            widget.embeddedMedia != null) &&
        widget.message.isThinking;

    if (isStreamStarting && !_isRegenerating && !widget.message.isError) {
      debugPrint("$logPrefix Stream starting. Revealing header.");
      if (_thinkPulseCtl.isAnimating) _thinkPulseCtl.stop();
      if (_thinkRotateCtl.isAnimating) _thinkRotateCtl.stop();

      _thinkPulseCtl.animateTo(
        1.0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutBack,
      );
      _thinkRotateCtl.animateTo(
        _thinkRotateCtl.value.roundToDouble(),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOut,
      );
      _headerEntryCtl.forward();
    }

    // 2. ERROR STATE HANDLING
    if (old.message.isError != widget.message.isError) {
      if (widget.message.isError) {
        debugPrint("$logPrefix Error detected. Halting thinking animations.");

        final bool hasContent = widget.message.displayableText.isNotEmpty;

        if (_thinkPulseCtl.isAnimating) _thinkPulseCtl.stop();
        if (_thinkRotateCtl.isAnimating) _thinkRotateCtl.stop();

        if (_isRegenerating) {
          _regenerationExitCtl.stop();
          _isRegenerating = false;
          _regenerationMessage = null;
          _regenerationEmbeddedMedia = null;
          _pendingRegenerationText = '';
          _pendingRegenerationComplete = false;
        }

        _revealTicker.stop();
        _reveal.flush();

        if (!hasContent) {
          _fadeCtl.reverse();
        }
      } else {
        _fadeCtl.forward();
      }
    }

    // 3. Stream Finished Logic
    if (!widget.message.isError &&
        old.message.isThinking &&
        !widget.message.isThinking) {
      if (_isRegenerating) {
        _captureRegenerationUpdate();
      } else {
        debugPrint("$logPrefix Stream finished successfully.");

        if (_thinkPulseCtl.isAnimating) _thinkPulseCtl.stop();
        if (_thinkRotateCtl.isAnimating) _thinkRotateCtl.stop();

        final double current = _thinkRotateCtl.value;
        double target = current.ceilToDouble();
        if ((target - current).abs() < 0.001) target += 1.0;

        _thinkRotateCtl.animateTo(
          target,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutQuad,
        );

        if (!_headerEntryCtl.isCompleted) _headerEntryCtl.forward();

        _acceptStreamText();
      }
    }

    // 4. Regeneration Logic
    if (!old.message.isThinking &&
        widget.message.isThinking &&
        !widget.message.isError) {
      debugPrint("$logPrefix Regeneration started.");
      _beginRegenerationExit(old.message, old.embeddedMedia, widget.message);
    }

    // 5. Text Update Logic
    if (!widget.message.isError &&
        widget.message.displayableText != old.message.displayableText &&
        widget.message.isThinking) {
      if (_isRegenerating) {
        _captureRegenerationUpdate();
      } else {
        _acceptStreamText();
      }
    }
    // 6. Static Text Change
    else if (!widget.message.isError &&
        widget.message.displayableText != old.message.displayableText &&
        !widget.message.isThinking &&
        !old.message.isThinking) {
      _acceptStreamText();
    }

    // Opacity Updates
    if (old.message.opacity != widget.message.opacity &&
        !widget.message.isError) {
      if (widget.message.opacity == 1.0) {
        _fadeCtl.forward();
      } else if (widget.message.opacity == 0.0) {
        _fadeCtl.reverse().whenComplete(() {
          widget.onFadeOutComplete?.call();
        });
      } else {
        _fadeCtl.value = widget.message.opacity;
      }
    }
  }

  void _flushAnimation() {
    _reveal.flush();
    _revealTicker.stop();
  }

  @override
  Widget build(BuildContext context) {
    PreferenceScope.watch(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final scale = screenWidth / 400;

    return LayoutBuilder(
      builder: (context, constraints) {
        final body = AnimatedCrossFade(
          duration: const Duration(milliseconds: 300),
          crossFadeState: widget.message.isError
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          firstChild: widget.message.isError
              ? _buildErrorOnlyTile()
              : const SizedBox.shrink(),
          secondChild: _buildStandardTile(context, scale),
        );
        final tile = widget.message.opacity == 0 && widget.message.text.trim().isEmpty &&
                !widget.message.hasAttachments
            ? SizeTransition(sizeFactor: _fadeCtl, axisAlignment: -1, child: body)
            : body;
        // ListView gives this tile a finite cross-axis width. Locking it here
        // prevents each newly revealed prefix from changing the tile's
        // intrinsic width and shifting the whole message horizontally.
        return constraints.hasBoundedWidth
            ? SizedBox(width: constraints.maxWidth, child: tile)
            : tile;
      },
    );
  }


  void _updateView(void Function() change) => setState(change);
}
