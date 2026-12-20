import 'dart:ui' show ImageFilter;

import 'package:cortex/glass.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';

/// One route for all bottom sheets. Keep Material's native dismissal, safe
/// areas, scroll handoff, focus traversal and accessibility announcements.
Future<T?> showCortexSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useSafeArea = false,
  bool showDragHandle = false,
  BoxConstraints? constraints,
}) {
  final reduced = MediaQuery.disableAnimationsOf(context);
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: .33),
    elevation: 0,
    enableDrag: enableDrag,
    isDismissible: isDismissible,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    constraints: constraints,
    sheetAnimationStyle: reduced
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: Duration(milliseconds: 280),
            reverseDuration: Duration(milliseconds: 205),
          ),
    builder: (ctx) {
      final body = builder(ctx);
      if (body is ScaledBottomSheet) return body;
      return ScaledBottomSheet(
        child: !showDragHandle
            ? body
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PanelGrip(),
                  Flexible(child: body),
                ],
              ),
      );
    },
  );
}

class PanelGrip extends StatelessWidget {
  const PanelGrip({super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      width: 38,
      height: 4,
      decoration: BoxDecoration(
        color: CortexGlass.ink.withValues(alpha: .32),
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );
}

class LiquidGlassPanel extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  const LiquidGlassPanel({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.vertical(top: Radius.circular(30)),
  });

  @override
  Widget build(BuildContext context) {
    final fill = Color.alphaBlend(CortexGlass.fill, AppColors.background);
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: CortexGlass.blur,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill.withValues(
              alpha: MediaQuery.highContrastOf(context) ? 1 : .84,
            ),
            border: Border.all(color: CortexGlass.line),
            borderRadius: borderRadius,
          ),
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    );
  }
}

class ScaledBottomSheet extends StatelessWidget {
  final Widget child;
  const ScaledBottomSheet({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final animation = ModalRoute.of(context)?.animation;
    final panel = LiquidGlassPanel(child: child);
    if (animation == null || MediaQuery.disableAnimationsOf(context)) {
      return panel;
    }
    return AnimatedBuilder(
      animation: animation,
      builder: (context, content) {
        final t = Curves.easeOutCubic.transform(animation.value);
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5 * t, sigmaY: 5 * t),
          child: Opacity(opacity: t, child: content),
        );
      },
      child: panel,
    );
  }
}

/// A scrollable settings panel that stays above the IME, including when a
/// multiline editor is open. Capture dependencies outside the modal route.
Future<T?> showPreferencePanel<T>(
  BuildContext context,
  String title,
  WidgetBuilder builder,
) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showCortexSheet<T>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PanelGrip(),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 14, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.55,
                        color: CortexGlass.ink,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: MaterialLocalizations.of(ctx).closeButtonTooltip,
                    style: IconButton.styleFrom(
                      backgroundColor: CortexGlass.line,
                      foregroundColor: CortexGlass.ink,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, size: 19),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Builder(builder: builder),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Centered prompts share the sheet surface and blur without changing their
/// result types, keyboard dismissal or the caller's transition choreography.
Future<T?> showCortexDialog<T>({
  required BuildContext context,
  WidgetBuilder? builder,
  RoutePageBuilder? pageBuilder,
  RouteTransitionsBuilder? transitionBuilder,
  Duration transitionDuration = const Duration(milliseconds: 220),
  String? barrierLabel,
  bool barrierDismissible = true,
  Color? barrierColor,
}) {
  assert((builder == null) != (pageBuilder == null));
  final reduce = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel:
        barrierLabel ??
        MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: barrierColor ?? Colors.black.withValues(alpha: .33),
    transitionDuration: reduce ? Duration.zero : transitionDuration,
    pageBuilder: (ctx, animation, secondary) => builder != null
        ? SafeArea(child: Builder(builder: builder))
        : pageBuilder!(ctx, animation, secondary),
    transitionBuilder: (ctx, animation, secondary, child) {
      final sigma = 5.0 * animation.value;
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: reduce
            ? child
            : transitionBuilder?.call(ctx, animation, secondary, child) ??
                  FadeTransition(opacity: animation, child: child),
      );
    },
  );
}
