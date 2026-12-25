part of '../variants.dart';

Widget _panelBuildVariantPanelWidget({
  required BuildContext context,
  required List<Map<String, dynamic>> options,
  required String selectedVariant,
  required String modelTitle,
  required VoidCallback onDismiss,
  required Function(Map<String, dynamic>) onSelect,
}) {
  final screenWidth = MediaQuery.sizeOf(context).width;
  final bool isTablet = screenWidth >= CortexDesign.medium;

  // --- 1. DEFINE CONSTANTS (Scaled for Tablet/Phone) ---
  final double iconSize = isTablet ? screenWidth * 0.035 : screenWidth * 0.04;
  final double fontSize = isTablet ? screenWidth * 0.025 : screenWidth * 0.04;
  final double horizontalPadding = isTablet
      ? screenWidth * 0.03
      : screenWidth * 0.04;
  final double verticalPadding = isTablet
      ? screenWidth * 0.02
      : screenWidth * 0.02;
  const double panelBorderRadius = 24;
  final double optionMinHeight = isTablet
      ? screenWidth * 0.095
      : screenWidth * 0.145;

  // --- 2. CALCULATE DYNAMIC WIDTH ---
  // Constraints: Tablet Max 50%, Phone Max 90%.
  final double maxAllowedWidth = isTablet
      ? screenWidth * 0.6
      : screenWidth * 0.9;
  final double minAllowedWidth = isTablet
      ? screenWidth * 0.25
      : screenWidth * 0.5;

  final TextStyle textStyle = TextStyle(
    color: AppColors.primaryColor.inverted,
    fontSize: fontSize,
  );

  // Measure longest text
  double maxTextWidth = 0;
  final TextStyle measureStyle = textStyle.copyWith(
    fontWeight: FontWeight.w500,
  );

  for (var option in options.take(15)) {
    final text = _cleanVariantTitle(
      option['displayTitle']?.toString() ??
          option['title']?.toString() ??
          option['id']?.toString() ??
          '',
    );
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: measureStyle),
      maxLines: 2,
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: maxAllowedWidth * 0.72);

    if (tp.width > maxTextWidth) maxTextWidth = tp.width;
  }

  // Calculate content width
  double contentWidth =
      (horizontalPadding * 2) +
      iconSize +
      (horizontalPadding * 0.5) +
      maxTextWidth +
      (horizontalPadding * 0.5);
  contentWidth += (iconSize * 1.5); // Space for sparkle icon

  // Final Width
  final double finalPanelWidth = contentWidth.clamp(
    minAllowedWidth,
    maxAllowedWidth,
  );

  const int maxVisibleItems = 5;
  final double totalHeight = options.length * optionMinHeight;
  final double constrainedHeight = (maxVisibleItems * optionMinHeight).clamp(
    0,
    totalHeight,
  );

  Widget panelContent = SizedBox(
    height: constrainedHeight,
    child: ListView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      itemCount: options.length,
      itemBuilder: (BuildContext context, int index) {
        final optionData = options[index];
        return _buildVariantButtonRow(
          context: context,
          option: optionData,
          isSelected: optionData['id'] == selectedVariant,
          iconSize: iconSize,
          horizontalPadding: horizontalPadding,
          verticalPadding: verticalPadding,
          minHeight: optionMinHeight,
          borderRadius: BorderRadius.zero,
          textStyle: textStyle,
          onTap: () => onSelect(optionData),
          showBottomBorder: index < options.length - 1,
        );
      },
    ),
  );

  return LiquidGlassPanel(
    borderRadius: BorderRadius.circular(panelBorderRadius),
    child: SizedBox(width: finalPanelWidth, child: panelContent),
  );
}

Widget _buildVariantButtonRow({
  required BuildContext context,
  required Map<String, dynamic> option,
  required bool isSelected,
  required double iconSize,
  required double horizontalPadding,
  required double verticalPadding,
  required double minHeight,
  required BorderRadius borderRadius,
  required TextStyle textStyle,
  required VoidCallback onTap,
  required bool showBottomBorder,
}) {
  final String tier = option['tier'] as String? ?? 'free';
  final bool isPremium = tier == 'premium';

  final String variantTitle = _cleanVariantTitle(
    option['displayTitle']?.toString() ??
        option['title']?.toString() ??
        option['id']?.toString() ??
        '',
  );

  Widget rowContent = Row(
    children: [
      Transform.scale(
        scale: isSelected ? 1.2 : 1.0,
        child: SvgPicture.asset(
          'assets/icons/variant.svg',
          width: CortexDesign.icon,
          height: CortexDesign.icon,
          colorFilter: ColorFilter.mode(
            AppColors.primaryColor.inverted,
            BlendMode.srcIn,
          ),
        ),
      ),
      SizedBox(width: horizontalPadding * 0.5),
      Expanded(
        child: _buildScrollableText(
          text: variantTitle,
          textStyle: textStyle.copyWith(
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
            color: AppColors.primaryColor.inverted,
          ),
        ),
      ),
      if (isPremium) ...[
        SizedBox(width: horizontalPadding * 0.25),
        SvgPicture.asset(
          'assets/icons/sparkle.svg',
          width: CortexDesign.icon,
          height: CortexDesign.icon,
          colorFilter: ColorFilter.mode(
            AppColors.primaryColor.inverted.withValues(alpha: 0.8),
            BlendMode.srcIn,
          ),
        ),
      ],
    ],
  );

  Widget clickableContainer = Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: borderRadius,
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        alignment: Alignment.centerLeft,
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: verticalPadding,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.quaternaryColor.withValues(alpha: 0.5)
              : Colors.transparent,
          border: showBottomBorder
              ? Border(
                  bottom: BorderSide(
                    color: AppColors.primaryColor.withValues(alpha: 0.1),
                    width: 1.0,
                  ),
                )
              : null,
        ),
        child: rowContent,
      ),
    ),
  );

  final finalWidget = ClipRRect(
    borderRadius: borderRadius,
    child: isPremium
        // No arguments needed! _ShineAnimationWrapper will calculate width itself using LayoutBuilder.
        ? _ShineAnimationWrapper(child: clickableContainer)
        : clickableContainer,
  );

  return finalWidget;
}

String _cleanVariantTitle(String value) {
  var result = value.trim();
  while (result.startsWith('-') || result.startsWith(' ')) {
    result = result.substring(1).trim();
  }
  return result;
}

String _normalizeVariantTitleForCompare(String value) {
  return _cleanVariantTitle(value)
      .replaceAll(RegExp(r'[\s_\-/]+'), '')
      .toLowerCase();
}

String _composeVariantDisplayTitle({
  required String seriesTitle,
  required String variantTitle,
}) {
  final cleanSeries = _cleanVariantTitle(seriesTitle);
  final cleanVariant = _cleanVariantTitle(variantTitle);
  if (cleanSeries.isEmpty) return cleanVariant;
  if (cleanVariant.isEmpty) return cleanSeries;

  final normalizedSeries = _normalizeVariantTitleForCompare(cleanSeries);
  final normalizedVariant = _normalizeVariantTitleForCompare(cleanVariant);
  if (normalizedVariant.startsWith(normalizedSeries)) {
    return cleanVariant;
  }
  return '$cleanSeries $cleanVariant';
}

Widget _buildScrollableText({
  required String text,
  required TextStyle textStyle,
}) {
  return LayoutBuilder(
    builder: (context, constraints) {
      final TextPainter oneLinePainter = TextPainter(
        text: TextSpan(text: text, style: textStyle),
        maxLines: 1,
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();

      if (oneLinePainter.width <= constraints.maxWidth) {
        return Text(
          text,
          style: textStyle,
          softWrap: false,
          overflow: TextOverflow.visible,
          maxLines: 1,
        );
      }

      final TextPainter twoLinePainter = TextPainter(
        text: TextSpan(text: text, style: textStyle),
        maxLines: 2,
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: constraints.maxWidth);

      if (!twoLinePainter.didExceedMaxLines) {
        return Text(
          text,
          style: textStyle,
          softWrap: true,
          overflow: TextOverflow.visible,
          maxLines: 2,
        );
      }

      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: constraints.maxWidth,
          child: Text(
            text,
            style: textStyle,
            softWrap: true,
            overflow: TextOverflow.clip,
            maxLines: 2,
          ),
        ),
      );
    },
  );
}
