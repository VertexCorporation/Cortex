import 'package:cortex/design.dart';
// lib/settings/sections/anonymous.dart

import 'package:cortex/navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../app.dart';
import '../../login/upgrade.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';

class AnonymousUpgradePanel extends StatelessWidget {
  const AnonymousUpgradePanel({super.key});

  void _openUpgradeScreen(BuildContext context) {
    navigateToScreen(UpgradeAccountScreen(), direction: Offset(0, 1));
  }

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeProvider>();

    final l10n = AppLocalizations.of(context)!;
    final screenWidth = MediaQuery.of(context).size.width;

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(CortexDesign.visualWidth(screenWidth) * 0.05),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.border,
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              // Icon and Title
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.verified,
                      color: AppColors.primaryColor.inverted,
                      size: CortexDesign.icon),
                  SizedBox(width: CortexDesign.visualWidth(screenWidth) * 0.02),
                  Text(
                    l10n.upgradeAccountTitle,
                    style: TextStyle(
                      fontSize: CortexDesign.visualWidth(screenWidth) * 0.045,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryColor.inverted,
                    ),
                  ),
                ],
              ),
              SizedBox(height: CortexDesign.visualWidth(screenWidth) * 0.03),

              // Description
              Text(
                l10n.upgradeAccountDescription,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: CortexDesign.visualWidth(screenWidth) * 0.035,
                  color: AppColors.quinaryColor,
                  height: 1.4,
                ),
              ),
              SizedBox(height: CortexDesign.visualWidth(screenWidth) * 0.05),

              // Action Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    _openUpgradeScreen(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.background,
                    foregroundColor: AppColors.primaryColor.inverted,
                    side: BorderSide(color: AppColors.border),
                    padding:
                        EdgeInsets.symmetric(vertical: CortexDesign.visualWidth(screenWidth) * 0.035),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                  child: Text(
                    l10n.createAccount,
                    style: TextStyle(
                      fontSize: CortexDesign.visualWidth(screenWidth) * 0.04,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: CortexDesign.visualWidth(screenWidth) * 0.04),
      ],
    );
  }
}
