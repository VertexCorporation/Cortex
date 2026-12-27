import 'package:cortex/design.dart';
import 'sheet_motion.dart';
import 'package:cortex/app.dart' show InvertedColor;
import 'package:cortex/theme.dart';
import 'package:shimmer/shimmer.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/fog.dart';

import 'dart:ui' show ImageFilter;

import 'package:cortex/glass.dart';
import 'package:flutter/material.dart';

abstract interface class PanelSizing {
  double get panelHeight;
}

/// Bounded host for secondary views with their own toolbar and scrolling.
/// Keep Navigator results, back handling and provider scopes intact.
ModalBottomSheetRoute<T> cortexPanelRoute<T>({
  required WidgetBuilder builder,
  RouteSettings? settings,
}) => ModalBottomSheetRoute<T>(
  settings: settings,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  modalBarrierColor: Colors.black.withValues(alpha: .33),
  elevation: 0,
  constraints: const BoxConstraints(maxWidth: CortexDesign.sheetWidth),
  sheetAnimationStyle: const AnimationStyle(
    duration: CortexMotion.crossFade,
    reverseDuration: CortexMotion.fade,
  ),
  builder: (context) => CortexPanelBody(child: builder(context)),
);

class CortexPanelBody extends StatelessWidget {
  const CortexPanelBody({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    heightFactor: child is PanelSizing &&
            MediaQuery.sizeOf(context).height >= 740 &&
            MediaQuery.textScalerOf(context).scale(16) <= 18
        ? (child as PanelSizing).panelHeight
        : .94,
    child: ScaledBottomSheet(
      child: Column(
        children: [
          const PanelGrip(),
          Expanded(child: child),
        ],
      ),
    ),
  );
}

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
    constraints:
        constraints ?? const BoxConstraints(maxWidth: CortexDesign.sheetWidth),
    sheetAnimationStyle: reduced
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: CortexMotion.crossFade,
            reverseDuration: CortexMotion.fade,
          ),
    builder: (ctx) {
      Theme.of(ctx);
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

/// State shared by one sheet only. Multiple pending operations cannot
/// accidentally clear another operation's progress.
class _SheetProgress extends StatefulWidget {
  const _SheetProgress({required this.child});
  final Widget child;
  @override
  State<_SheetProgress> createState() => _SheetProgressState();
}

class _SheetProgressState extends State<_SheetProgress> {
  final sources = Set<Object>.identity();
  final active = ValueNotifier(false);
  void report(Object key, bool busy) {
    if (busy) {
      sources.add(key);
    } else {
      sources.remove(key);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) active.value = sources.isNotEmpty;
    });
  }

  @override
  void dispose() {
    active.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class SheetBusy extends StatefulWidget {
  const SheetBusy(this.busy, {super.key});
  final bool busy;
  @override
  State<SheetBusy> createState() => _SheetBusyState();
}

class _SheetBusyState extends State<SheetBusy> {
  _SheetProgressState? scope;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    scope = context.findAncestorStateOfType<_SheetProgressState>();
    scope?.report(this, widget.busy);
  }

  @override
  void didUpdateWidget(SheetBusy oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.busy != widget.busy) scope?.report(this, widget.busy);
  }

  @override
  void dispose() {
    scope?.report(this, false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class PanelGrip extends StatelessWidget {
  const PanelGrip({super.key, this.busy = false, this.ink});
  final bool busy;
  final Color? ink;
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final state = context.findAncestorStateOfType<_SheetProgressState>();
    if (state == null) return _GripTrack(busy, ink);
    return ValueListenableBuilder<bool>(
      valueListenable: state.active,
      builder: (_, active, _) => _GripTrack(busy || active, ink),
    );
  }
}

class _GripTrack extends StatelessWidget {
  const _GripTrack(this.active, this.ink);
  final bool active;
  final Color? ink;
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final color = ink ?? CortexGlass.ink;
    return Center(
      child: AnimatedContainer(
        duration: reduced ? Duration.zero : const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.symmetric(vertical: 12),
        width: active ? 76 : 38,
        height: 4,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .30),
          borderRadius: BorderRadius.circular(8),
        ),
        child: active
            ? Semantics(
                label: AppLocalizations.of(context)?.surfaceLoading,
                liveRegion: true,
                child: reduced
                    ? ColoredBox(color: color)
                    : Shimmer.fromColors(
                        baseColor: color.withValues(alpha: 0),
                        highlightColor: color,
                        period: const Duration(milliseconds: 950),
                        child: const ColoredBox(color: Colors.white),
                      ),
              )
            : null,
      ),
    );
  }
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
    AppColors.watch(context);
    final fill = CortexGlass.panel;
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: CortexGlass.blur,
        child: FogSurface.framed(
          color: fill.withValues(
            alpha: MediaQuery.highContrastOf(context) ? 1 : .84,
          ),
          shape: RoundedRectangleBorder(
            side: BorderSide(color: CortexGlass.line),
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
    AppColors.watch(context);
    final animation = ModalRoute.of(context)?.animation;
    final panel = EdgeBack(child: _SheetProgress(child: LiquidGlassPanel(child: child)));
    if (animation == null || MediaQuery.disableAnimationsOf(context)) {
      return panel;
    }
    return AnimatedBuilder(
      animation: animation,
      builder: (context, content) {
        final t = Curves.easeOutCubic.transform(animation.value);
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5 * t, sigmaY: 5 * t),
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - t)),
            child: Opacity(opacity: t, child: content),
          ),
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
    builder: (ctx) => KeyboardInset(
      smoothJumps: true,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PanelGrip(),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 18),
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
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: FilledButtonTheme(
                  data: FilledButtonThemeData(
                    style: FilledButton.styleFrom(
                      foregroundColor: AppColors.action.inverted,
                      backgroundColor: AppColors.action,
                      minimumSize: const Size(48, 49),
                      shape: const StadiumBorder(),
                      side: BorderSide.none,
                    ),
                  ),
                  child: Builder(builder: builder),
                ),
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
  Duration transitionDuration = CortexMotion.crossFade,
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
    pageBuilder: (ctx, animation, secondary) => EdgeBack(child: Builder(
      builder: (context) {
        AppColors.watch(context);
        return builder != null
            ? SafeArea(
                child: Builder(
                  builder: (inner) {
                    AppColors.watch(inner);
                    return builder(inner);
                  },
                ),
              )
            : pageBuilder!(context, animation, secondary);
      },
    )),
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
