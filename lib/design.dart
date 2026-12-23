import 'package:flutter/material.dart';

/// Shared visual rhythm. Geometry scales independently of accessible text size.
abstract final class CortexDesign {
  static const double control = 48;
  static const double icon = 22;
  static const double iconSmall = 16;
  static const double iconLarge = 72;
  static double iconSize(double width, {int tier = 2}) {
    final base = tier == 1
        ? 16.0
        : tier == 3
        ? 72.0
        : 22.0;
    return (width / 375 * base).clamp(
      tier == 1
          ? 13.0
          : tier == 3
          ? 56.0
          : 18.0,
      tier == 1
          ? 19.0
          : tier == 3
          ? 96.0
          : 24.0,
    );
  }

  static const double radius = 18;
  static const double cardRadius = 24;
  static bool compactMenu(Size size) =>
      size.width < expanded || size.height < 720;
  static const double medium = 600;
  static const double expanded = 840;
  static const double formWidth = 480;
  static const double sheetWidth = 640;
  static const double dialogWidth = 560;
  static const double readingWidth = 800;
  static const double pageWidth = 1120;
  static const Duration motion = Duration(milliseconds: 200);

  static double gutter(double width) => (width * .04).clamp(16.0, 32.0);
  static double drawerWidth(double width) =>
      width < expanded ? width : (width * .36).clamp(320.0, 380.0);
  static double readingInset(double width) =>
      width > readingWidth + 32 ? (width - readingWidth) / 2 : 16;
  static int columns(double width, {double target = 200, int minimum = 2}) =>
      ((width - gutter(width) * 2) / target).floor().clamp(minimum, 6);

  static TextTheme get typography => const TextTheme(
    headlineLarge: TextStyle(
      fontSize: 32,
      height: 1.18,
      fontWeight: FontWeight.w700,
      letterSpacing: -1,
    ),
    headlineMedium: TextStyle(
      fontSize: 28,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: -.7,
    ),
    headlineSmall: TextStyle(
      fontSize: 24,
      height: 1.25,
      fontWeight: FontWeight.w600,
      letterSpacing: -.5,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      height: 1.3,
      fontWeight: FontWeight.w600,
      letterSpacing: -.3,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      height: 1.4,
      fontWeight: FontWeight.w600,
    ),
    titleSmall: TextStyle(
      fontSize: 14,
      height: 1.4,
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: TextStyle(fontSize: 16, height: 1.5),
    bodyMedium: TextStyle(fontSize: 14, height: 1.5),
    bodySmall: TextStyle(fontSize: 12, height: 1.45),
    labelLarge: TextStyle(
      fontSize: 14,
      height: 1.3,
      fontWeight: FontWeight.w600,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      height: 1.3,
      fontWeight: FontWeight.w600,
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      height: 1.3,
      fontWeight: FontWeight.w500,
    ),
  );
}

class CortexSwap extends StatelessWidget {
  const CortexSwap({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : CortexDesign.motion;
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: duration,
        child: child,
        layoutBuilder: (current, previous) => LayoutBuilder(
          builder: (_, constraints) => Stack(
            alignment: Alignment.topCenter,
            children: [
              for (final old in previous)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight,
                    ),
                    child: IgnorePointer(child: old),
                  ),
                ),
              ?current,
            ],
          ),
        ),
      ),
    );
  }
}

abstract final class CortexMotion {
  static Widget viewer(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondary,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: animation.drive(
          Tween(begin: .9, end: 1.0).chain(CurveTween(curve: travel)),
        ),
        child: child,
      ),
    );
  }

  static const fade = Duration(milliseconds: 165);
  static const crossFade = CortexDesign.motion;
  static const rotation = CortexDesign.motion;
  static const expansion = CortexDesign.motion;
  static const slide = Duration(milliseconds: 250);
  static const travel = Curves.easeOutCubic;
  static const dissolve = Curves.easeInOut;
  static Duration of(BuildContext context, Duration value) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : value;
}

/// Consume the native IME inset exactly once while retaining its visibility
/// for the welcome animation and compact auth headings.
class KeyboardInset extends StatefulWidget {
  const KeyboardInset({
    super.key,
    required this.child,
    this.smoothJumps = false,
  });
  final bool smoothJumps;
  final Widget child;
  static double heightOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ConsumedInset>()?.height ??
      MediaQuery.viewInsetsOf(context).bottom;
  @override
  State<KeyboardInset> createState() => _KeyboardInsetState();
}

class _KeyboardInsetState extends State<KeyboardInset> {
  double? _last;
  Duration _duration = Duration.zero;
  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final previous = _last;
    if (inset != previous) {
      // Keep OS animation frames exact. Only bridge single-step IME changes.
      _duration =
          widget.smoothJumps &&
              previous != null &&
              (inset - previous).abs() > 160 &&
              (previous == 0 || inset == 0) &&
              !MediaQuery.disableAnimationsOf(context)
          ? const Duration(milliseconds: 220)
          : Duration.zero;
      _last = inset;
    }
    final inherited = context
        .dependOnInheritedWidgetOfExactType<_ConsumedInset>();
    final child = MediaQuery.removeViewInsets(
      context: context,
      removeBottom: true,
      child: widget.child,
    );
    Widget padded(double bottom, Widget? body) => Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: _ConsumedInset(height: inherited?.height ?? bottom, child: body!),
    );
    if (!widget.smoothJumps) return padded(inset, child);
    return TweenAnimationBuilder<double>(
      duration: _duration,
      tween: Tween(end: inset),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, v, c) => padded(v, c),
    );
  }
}

class _ConsumedInset extends InheritedWidget {
  const _ConsumedInset({required this.height, required super.child});
  final double height;
  @override
  bool updateShouldNotify(_ConsumedInset oldWidget) =>
      height != oldWidget.height;
}

class StartupVisibility extends InheritedWidget {
  const StartupVisibility({
    super.key,
    required this.covered,
    required super.child,
  });
  final bool covered;
  static bool coveredOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<StartupVisibility>()
          ?.covered ??
      false;
  @override
  bool updateShouldNotify(StartupVisibility oldWidget) =>
      covered != oldWidget.covered;
}

/// The content pane receives its own effective viewport. Controls can query
/// whether the menu is already on screen without consulting device size.
class SidebarPane extends InheritedWidget {
  const SidebarPane({super.key, required super.child});
  static bool fits(Size size) => size.width >= 1200 && size.height >= 760;
  static bool present(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SidebarPane>() != null;
  @override
  bool updateShouldNotify(SidebarPane oldWidget) => false;
}
