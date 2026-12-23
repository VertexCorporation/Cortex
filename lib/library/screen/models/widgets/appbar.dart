import 'package:cortex/design.dart';
// lib/library/screen/models/widgets/appbar.dart

import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import '../../../../app.dart';
import '../../../../appbar.dart';

import '../../../../theme.dart';

class ModelsAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final VoidCallback onOpenCreateScreen;
  final ScrollController? scrollController;

  const ModelsAppBar({
    super.key,
    required this.title,
    required this.onOpenCreateScreen,
    this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final bool isTablet = screenWidth >= CortexDesign.medium;
    final bool isDesktop = SidebarPane.present(context);

    final double buttonSize = isTablet ? 48.0 : 42.0;

    return CortexAppBar(
      // Hide leading button on desktop since sidebar is fixed
      leadingMode: isDesktop ? CortexLeadingMode.none : CortexLeadingMode.axon,

      // Standard title with scroll listener (passed from controller)
      titleText: title,
      scrollController: scrollController,

      // [IMPROVED] Prominent "Create" pill button with icon + label
      // Previously was just a small icon — now clearly communicates its purpose
      actionButton: AppBarButton(
        size: buttonSize,
        isTitle: false,
        onTap: onOpenCreateScreen,
        child: SvgPicture.asset(
          'assets/icons/plus.svg',
          width: CortexDesign.icon,
          height: CortexDesign.icon,
          colorFilter: ColorFilter.mode(
            AppColors.primaryColor.inverted,
            BlendMode.srcIn,
          ),
        ),
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 10);
}
