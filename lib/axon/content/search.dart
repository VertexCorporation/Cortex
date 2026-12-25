part of '../content.dart';

class AxonSearchTransition extends StatelessWidget {
  const AxonSearchTransition({
    super.key,
    required this.animation,
    required this.child,
    this.footer = false,
  });
  final Animation<double> animation;
  final Widget child;
  final bool footer;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final reduced = MediaQuery.disableAnimationsOf(context);
      final t = reduced
          ? (animation.status == AnimationStatus.forward ||
                    animation.isCompleted
                ? 1.0
                : 0.0)
          : Curves.easeInOutCubic.transform(animation.value);
      final fade = IgnorePointer(
        ignoring: t > 0,
        child: Opacity(opacity: 1 - t, child: child),
      );
      if (footer) {
        return ImageFiltered(
          enabled: t > 0 && t < 1,
          imageFilter: ImageFilter.blur(sigmaX: t * 6, sigmaY: t * 6),
          child: fade,
        );
      }
      return ClipRect(
        child: Align(
          heightFactor: 1 - t,
          alignment: Alignment.topCenter,
          child: Transform.translate(offset: Offset(0, -48 * t), child: fade),
        ),
      );
    },
  );
}


/// A single surface expands from the trailing action. Only the foreground
/// fades, so no backdrop read or offscreen blend crosses the moving clip.
class AxonSearchControl extends StatelessWidget {
  const AxonSearchControl({
    super.key,
    required this.animation,
    required this.active,
    required this.selecting,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.onChanged,
    required this.onClose,
    required this.onCancelSelection,
  });

  final Animation<double> animation;
  final bool active;
  final bool selecting;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;
  final VoidCallback onCancelSelection;

  static const _side = 48.0;

  @override
  Widget build(BuildContext context) {
    final ink = CortexGlass.ink;
    final close = MaterialLocalizations.of(context).closeButtonTooltip;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth.clamp(_side, 560.0).toDouble();
        return Align(
          alignment: Alignment.centerRight,
          heightFactor: 1,
          child: AnimatedBuilder(
            animation: animation,
            // Keep the full-size editor mounted even with a closed clip.
            // Requesting focus on it is what starts the opening animation.
            child: CortexSearchBar(
              embedded: true,
              controller: controller,
              focusNode: focusNode,
              hintText: hint,
              onChanged: onChanged,
            ),
            builder: (context, editor) {
              final t = Curves.easeInOutCubic.transform(animation.value);
              final reveal = const Interval(.22, .95).transform(t);
              final x = selecting ? 1.0 : animation.value;
              return SizedBox(
                height: _side,
                width: _side + (width - _side) * t,
                child: Material(
                  color: CortexGlass.panel,
                  animationDuration: Duration.zero,
                  shape: StadiumBorder(side: BorderSide(color: CortexGlass.line)),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      Positioned(
                        right: _side,
                        width: width - _side,
                        top: 0,
                        bottom: 0,
                        child: ExcludeSemantics(
                          excluding: !active,
                          child: IgnorePointer(
                            ignoring: !active,
                            child: Opacity(opacity: reveal, child: editor),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        width: _side,
                        height: _side,
                        child: IconButton(
                          tooltip: active || selecting ? close : hint,
                          onPressed: active
                              ? onClose
                              : selecting
                              ? onCancelSelection
                              : () => focusNode.requestFocus(),
                          icon: Stack(
                            alignment: Alignment.center,
                            children: [
                              Opacity(
                                opacity: (1.4 * (1 - x)).clamp(0.0, 1.0),
                                child: VertexIcon(
                                  Icons.search_rounded,
                                  size: 22,
                                  color: ink,
                                ),
                              ),
                              Transform.rotate(
                                angle: (x - 1) * .785398,
                                child: Opacity(
                                  opacity: (1.4 * x).clamp(0.0, 1.0),
                                  child: VertexIcon(
                                    Icons.close,
                                    size: 20,
                                    color: ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
