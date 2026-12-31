part of '../introvert.dart';

class _AnimatedNotification extends StatefulWidget {
  final String message;
  final String? label;
  final Color iconColor;
  final Color backgroundColor;
  final IconData? icon;
  final Color textColor;
  final Duration duration;
  final double fontSize;
  final bool oneLine;
  final void Function(VoidCallback dismiss) registerDismiss;
  final VoidCallback onRemove;
  final VoidCallback onTap;

  final double? composerHeight;
  final bool fromTop;
  final bool aboveSheet;
  const _AnimatedNotification({
    required this.composerHeight,
    required this.fromTop,
    required this.aboveSheet,
    required this.message,
    required this.label,
    required this.iconColor,
    required this.backgroundColor,
    this.icon,
    required this.textColor,
    required this.duration,
    required this.fontSize,
    required this.oneLine,
    required this.registerDismiss,
    required this.onRemove,
    required this.onTap,
  });

  @override
  _AnimatedNotificationState createState() => _AnimatedNotificationState();
}

class _AnimatedNotificationState extends State<_AnimatedNotification>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  Timer? _dismissTimer;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: widget.composerHeight == null
          ? CortexMotion.crossFade : const Duration(milliseconds: 280),
      reverseDuration: widget.composerHeight == null
          ? null : const Duration(milliseconds: 200),
      vsync: this,
    );

    // Slide in from the selected screen edge.
    _slideAnimation = Tween<Offset>(
      begin: Offset(
        0,
        widget.fromTop
            ? -.5
            : widget.aboveSheet
            ? 1.0
            : .5,
      ),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );

    widget.registerDismiss(dismiss);
    _controller.forward();
    if (widget.label == null ||
        !WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .accessibleNavigation) {
      _dismissTimer = Timer(widget.duration, dismiss);
    }
  }

  void dismiss() {
    if (!mounted || _isDismissing) return;
    _isDismissing = true;
    _dismissTimer?.cancel();

    _controller.reverse().then((_) {
      widget.onRemove();
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // --- STYLING CONSTANTS (From Code 2) ---
    const double borderRadius = 24.0;
    const double gapSize = 10.0;

    final panel = GestureDetector(
          onTap: widget.label == null ? widget.onTap : dismiss,
          onPanUpdate: (details) {
            if (details.delta.distance > 10) {
              dismiss();
            }
          },
          child: GlassClip(
            radius: BorderRadius.circular(borderRadius),
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 12.0,
                  horizontal: 16.0,
                ),
                decoration: BoxDecoration(
                  color: widget.backgroundColor.withValues(
                    alpha: MediaQuery.highContrastOf(context) ? 1 : .82,
                  ),
                  borderRadius: BorderRadius.circular(borderRadius),
                  border: Border.all(color: CortexGlass.line, width: 0.5),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min, // Wrap content width
                  children: [
                    if (widget.icon != null) ...[
                      VertexIcon(
                        widget.icon,
                        color: widget.iconColor,
                        size: CortexDesign.icon,
                      ),
                      const SizedBox(width: gapSize),
                    ],
                    Flexible(
                      flex: widget.composerHeight == null ? 1 : 3,
                      child: SingleChildScrollView(
                        primary: false,
                        child: Text(
                          widget.message,
                          style: TextStyle(
                            color: widget.textColor,
                            fontSize: 13.5, // Fixed Style
                            fontWeight: FontWeight.w500, // Fixed Style
                            height: 1.2,
                          ),
                          maxLines: widget.oneLine ? 1 : null,
                          overflow: widget.oneLine ? TextOverflow.fade : null,
                        ),
                      ),
                    ),
                    if (widget.label != null)
                      Flexible(
                        child: TextButton(
                          onPressed: () {
                            if (!_isDismissing) widget.onTap();
                          },
                          child: Text(widget.label!),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
    final height = widget.composerHeight;
    if (height != null) {
      return ReviewNoticeMotion(progress: _controller, composerHeight: height, child: panel);
    }
    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(opacity: _fadeAnimation, child: panel),
    );
  }
}

/// Overlay-only paint transforms. At zero progress the top edge of the
/// panel is just below the composer, regardless of line count or font scale.
class ReviewNoticeMotion extends StatelessWidget {
  const ReviewNoticeMotion({
    super.key,
    required this.progress,
    required this.composerHeight,
    required this.child,
  });

  final Animation<double> progress;
  final double composerHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: progress,
      child: child,
      builder: (context, panel) {
        final t = progress.value;
        final remaining = reduced ? 0.0 : 1 - Curves.easeOutCubic.transform(t);
        return IgnorePointer(
          ignoring: progress.status != AnimationStatus.completed,
          child: Opacity(
            opacity: Curves.easeInOut.transform(t),
            child: Transform.translate(
              offset: Offset(0, (composerHeight + 12) * remaining),
              child: FractionalTranslation(
                translation: Offset(0, remaining),
                child: panel,
              ),
            ),
          ),
        );
      },
    );
  }
}
