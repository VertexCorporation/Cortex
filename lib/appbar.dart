import 'package:cortex/settings/preferences.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/design.dart';
// lib/appbar.dart

import 'dart:math' as math;
import 'package:cortex/app.dart';
import 'package:cortex/screen.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

part 'appbar/controls.dart';

/// Defines the behavior of the leading (left) button.
enum CortexLeadingMode {
  auto,
  axon,
  back,
  none,
}

// --- 1. THE UNIVERSAL APP BAR ---
class CortexAppBar extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback? onLeadingPressed;
  final Widget? actionButton;
  final List<Widget>? actions;
  final List<Widget>? leadingActions;
  final Widget? title;
  final String? titleText;
  final bool showGradient;
  final bool includeTrailingActionsPadding;
  final bool ignoreActionsForCentering;
  final ScrollController? scrollController;
  final CortexLeadingMode leadingMode;

  const CortexAppBar({
    super.key,
    this.onLeadingPressed,
    this.actionButton,
    this.actions,
    this.leadingActions,
    this.title,
    this.titleText,
    this.showGradient = true,
    this.includeTrailingActionsPadding = true,
    this.ignoreActionsForCentering = false,
    this.scrollController,
    this.leadingMode = CortexLeadingMode.auto,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 10);

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.sizeOf(context).width;

    final double buttonSize = CortexDesign.control;
    final double iconSize = 22;
    final double horizontalPadding = CortexDesign.gutter(screenWidth);
    final double gapSize = 10.0;

    // --- LEADING LOGIC ---
    final ModalRoute<dynamic>? parentRoute = ModalRoute.of(context);
    final bool canPopThisRoute = parentRoute?.canPop ?? false;

    final bool showBackButton = leadingMode == CortexLeadingMode.back ||
        (leadingMode == CortexLeadingMode.auto && canPopThisRoute);
    final bool hideLeading = leadingMode == CortexLeadingMode.none;

    final List<Widget> leftWidgets = [];
    double calculatedLeadingWidth = 0;

    if (!hideLeading) {
      if (showBackButton) {
        leftWidgets.add(
          _BackButton(
            buttonSize: buttonSize,
            iconSize: iconSize,
            onPressed: onLeadingPressed ?? () => Navigator.of(context).pop(),
          ),
        );
        calculatedLeadingWidth += buttonSize;
      } else {
        leftWidgets.add(
          _AxonToggleButton(
            buttonSize: buttonSize,
            iconSize: iconSize,
            onPressed: onLeadingPressed ??
                () {
                  context
                      .findAncestorStateOfType<MainScreenState>()
                      ?.toggleAxon();
                },
          ),
        );
        calculatedLeadingWidth += buttonSize;
      }
    }

    if (leadingActions != null && leadingActions!.isNotEmpty) {
      if (leftWidgets.isNotEmpty) {
        leftWidgets.add(SizedBox(width: gapSize));
        calculatedLeadingWidth += gapSize;
      }
      for (int i = 0; i < leadingActions!.length; i++) {
        leftWidgets.add(leadingActions![i]);
        // Increased from buttonSize * 2 to buttonSize * 4.5 to prevent hit-testing clip on ModelSelectButton
        calculatedLeadingWidth += buttonSize * 4.5;
        if (i < leadingActions!.length - 1) {
          leftWidgets.add(SizedBox(width: gapSize));
          calculatedLeadingWidth += gapSize;
        }
      }
    }

    if (leftWidgets.isNotEmpty) {
      calculatedLeadingWidth += horizontalPadding;
    }

    // --- RIGHT WIDGETS LOGIC (UPDATED FOR DYNAMIC WIDTH) ---
    final List<Widget> rightWidgets = [];
    double calculatedActionsWidth = 0;
    final List<Widget> sourceActions =
        actions ?? (actionButton != null ? [actionButton!] : []);

    for (int i = 0; i < sourceActions.length; i++) {
      final Widget sourceAction = sourceActions[i];
      double estimatedActionWidth = buttonSize;
      if (sourceAction is SizedBox && sourceAction.width != null) {
        estimatedActionWidth = sourceAction.width! <= 0
            ? 0
            : math.max(buttonSize, sourceAction.width!);
      }

      // [FIX] Removed fixed SizedBox constraint to allow pills to expand
      rightWidgets.add(
        Container(
          height: buttonSize,
          constraints: BoxConstraints(minWidth: estimatedActionWidth),
          alignment: Alignment.center,
          child: sourceAction,
        ),
      );

      // Estimate width for centering logic.
      calculatedActionsWidth += estimatedActionWidth;

      if (i < sourceActions.length - 1) {
        rightWidgets.add(SizedBox(width: gapSize));
        calculatedActionsWidth += gapSize;
      }
    }

    if (rightWidgets.isNotEmpty && includeTrailingActionsPadding) {
      rightWidgets.add(SizedBox(width: horizontalPadding));
      calculatedActionsWidth += horizontalPadding;
    }

    // --- CENTER CALCULATION ---
    final double effectiveActionsWidth =
        ignoreActionsForCentering ? 0 : calculatedActionsWidth;
    final double maxSideWidth =
        math.max(calculatedLeadingWidth, effectiveActionsWidth);
    final double availableCenteredSpace = screenWidth - (maxSideWidth * 2);
    final double targetWidth = screenWidth * 0.70;
    final double finalTitleMaxWidth =
        math.max(0.0, math.min(targetWidth, availableCenteredSpace));

    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      centerTitle: true,
      toolbarHeight: kToolbarHeight,
      flexibleSpace: showGradient
          ? Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.background.withValues(alpha: 1),
                    AppColors.background.withValues(alpha: 0),
                  ],
                  stops: const [0.0, 0.7],
                ),
              ),
            )
          : null,
      leading: leftWidgets.isNotEmpty
          ? OverflowBox(
              alignment: Alignment.centerLeft,
              minWidth: 0,
              maxWidth: double.infinity,
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: horizontalPadding),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: leftWidgets,
                ),
              ),
            )
          : null,
      leadingWidth: leftWidgets.isNotEmpty ? calculatedLeadingWidth : null,
      actions: rightWidgets,
      title: finalTitleMaxWidth > 0
          ? ConstrainedBox(
              constraints: BoxConstraints(maxWidth: finalTitleMaxWidth),
              child: _AnimatedTitleWrapper(
                controller: scrollController,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.center,
                  child: title ??
                      (titleText != null
                          ? Text(
                              titleText!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w500,
                                fontSize: 18,
                                color: AppColors.primaryColor.inverted,
                              ),
                              maxLines: 1,
                            )
                          : const SizedBox.shrink()),
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}
