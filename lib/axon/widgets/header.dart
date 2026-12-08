import 'package:cortex/design.dart';
// lib/axon/widgets/header.dart

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

// Logic & Theme
import 'package:cortex/theme.dart';
import 'package:cortex/l10n/app_localizations.dart';

import '../../app.dart';

class AxonHeader extends StatelessWidget {
  final double referenceWidth;
  final double screenHeight;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final Animation<double> searchModeAnimation;
  final bool isSearchActive;
  final VoidCallback onExitSearchTap;
  final VoidCallback onCloseAxon;
  final ValueChanged<String> onSearchChanged;

  const AxonHeader({
    super.key,
    required this.referenceWidth,
    required this.screenHeight,
    required this.searchController,
    required this.searchFocusNode,
    required this.searchModeAnimation,
    required this.isSearchActive,
    required this.onExitSearchTap,
    required this.onCloseAxon,
    required this.onSearchChanged,
  });

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final bool isRtl = Directionality.of(context) == TextDirection.rtl;

    // --- Layout Constants ---
    final double horizontalPadding = referenceWidth * 0.05;
    final double iconHeight = screenHeight * 0.032;

    final double bubbleHeight = screenHeight * 0.054;
    final double fontSizeSearch = referenceWidth * 0.04;

    // Pill corner radius
    final double radius = bubbleHeight / 2;

    // Colors
    final invertedColor = AppColors.primaryColor.inverted;
    final borderColor = invertedColor.withValues(alpha: 0.12);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        screenHeight * 0.02,
        horizontalPadding,
        screenHeight * 0.012,
      ),
      child: SizedBox(
        height: bubbleHeight,
        child: AnimatedBuilder(
          animation: searchModeAnimation,
          builder: (context, child) {
            final double searchProgress = Curves.easeInOutCubic.transform(
              searchModeAnimation.value,
            );

            return Stack(
              children: [
                // --- NORMAL MODE: Logo (Left) + Search (Right) ---
                Positioned.fill(
                  child: Opacity(
                    opacity: (1.0 - searchProgress * 2.0).clamp(0.0, 1.0),
                    child: IgnorePointer(
                      ignoring: searchProgress > 0.3,
                      child: Stack(
                        children: [
                          // 1. LEFT: CORTEX LOGO
                          Positioned(
                            left: 0,
                            top: 0,
                            bottom: 0,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: GestureDetector(
                                onTap: onCloseAxon,
                                behavior: HitTestBehavior.opaque,
                                child: SvgPicture.asset(
                                  'assets/cortext.svg',
                                  height: iconHeight * 1.1,
                                  colorFilter: ColorFilter.mode(
                                    AppColors.primaryColor.inverted,
                                    BlendMode.srcIn,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // 2. RIGHT: SINGLE SEARCH ACTION
                          Positioned(
                            right: 0,
                            top: 0,
                            bottom: 0,
                            child: Material(
                              color: AppColors.background,
                              shape: CircleBorder(
                                side: BorderSide(
                                  color: borderColor,
                                  width: 0.8,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  searchFocusNode.requestFocus();
                                },
                                child: SizedBox(
                                  width: bubbleHeight,
                                  height: bubbleHeight,
                                  child: Icon(
                                    Icons.search_rounded,
                                    size: CortexDesign.icon,
                                    color: invertedColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // --- SEARCH MODE: Full-width search bar ---
                Positioned.fill(
                  child: Opacity(
                    opacity: searchProgress,
                    child: IgnorePointer(
                      ignoring: searchProgress < 0.3,
                      child: Container(
                        height: bubbleHeight,
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(radius),
                          border: Border.all(
                            color: isSearchActive
                                ? AppColors.primaryColor.inverted.withValues(
                                    alpha: 0.3,
                                  )
                                : AppColors.border.withValues(alpha: 0.2),
                            width: 0.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            // LEFT: Back arrow (arrov.svg)
                            Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: onExitSearchTap,
                                child: Container(
                                  width: bubbleHeight,
                                  height: bubbleHeight,
                                  alignment: Alignment.center,
                                  child: Transform.rotate(
                                    angle: isRtl ? -math.pi / 2 : math.pi / 2,
                                    child: SvgPicture.asset(
                                      'assets/icons/arrov.svg',
                                      width: CortexDesign.icon,
                                      height: CortexDesign.icon,
                                      colorFilter: ColorFilter.mode(
                                        AppColors.primaryColor.inverted,
                                        BlendMode.srcIn,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // CENTER: Search input field
                            Expanded(
                              child: TextField(
                                controller: searchController,
                                focusNode: searchFocusNode,
                                style: TextStyle(
                                  color: AppColors.primaryColor.inverted,
                                  fontSize: fontSizeSearch,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  hintText: localizations.searchHint,
                                  hintStyle: TextStyle(
                                    color: AppColors.tertiaryColor,
                                    fontSize: fontSizeSearch,
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                                textAlignVertical: TextAlignVertical.center,
                                onChanged: onSearchChanged,
                              ),
                            ),

                            // Search glyph remains visible inside the active field.
                            Padding(
                              padding: EdgeInsets.only(
                                right: bubbleHeight * 0.25,
                              ),
                              child: Icon(
                                Icons.search_rounded,
                                size: CortexDesign.icon,
                                color: AppColors.tertiaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
