import 'package:cortex/plugins/catalog.dart';
// lib/axon/widgets/menu.dart

import 'package:flutter/material.dart';
import 'package:cortex/l10n/app_localizations.dart';

// Components
import 'item.dart';
import 'package:cortex/space/view.dart';

class AxonMenu extends StatelessWidget {
  final double referenceWidth;
  final double screenHeight;
  final int activeTab;
  final VoidCallback onLibraryTap;
  final VoidCallback onTasksTap;
  final VoidCallback onDocumentsTap;
  final VoidCallback onCreateAITap;
  final VoidCallback onArtsTap;
  final VoidCallback onRoleplayTap;
  final VoidCallback onNewsTap;

  const AxonMenu({
    super.key,
    required this.referenceWidth,
    required this.screenHeight,
    required this.activeTab,
    required this.onLibraryTap,
    required this.onTasksTap,
    required this.onDocumentsTap,
    required this.onCreateAITap,
    required this.onArtsTap,
    required this.onRoleplayTap,
    required this.onNewsTap,
  });

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;

    String iconFor(String name, int tab) {
      final state = activeTab == tab ? 'on' : 'off';
      return 'assets/icons/$state/$name.svg';
    }

    // --- Layout Constants ---
    final double horizontalPadding = referenceWidth * 0.05;
    final double verticalSpacing = screenHeight * 0.002;

    // Match footer padding for consistent horizontal alignment
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding * 0.8),
      child: Column(
        children: [
          // --- 1. LIBRARY ---
          AxonItem(
            label: localizations.library,
            iconPath: iconFor('library', 1),
            onTap: onLibraryTap,
            screenHeight: screenHeight,
            referenceWidth: referenceWidth,
            reduceIconSize: true,
            isActive: activeTab == 1,
          ),
          SizedBox(height: verticalSpacing),

          AxonItem(
            label: Localizations.localeOf(context).languageCode == 'tr'
                ? 'Görevler'
                : 'Tasks',
            iconPath: iconFor('tasks', 7),
            onTap: onTasksTap,
            screenHeight: screenHeight,
            referenceWidth: referenceWidth,
            reduceIconSize: true,
            isActive: activeTab == 7,
          ),
          SizedBox(height: verticalSpacing),

          AxonItem(
            label: localizations.pluginsTitle,
            iconPath: 'assets/icons/off/plugins.svg',
            onTap: () => PluginPage.open(context),
            screenHeight: screenHeight,
            referenceWidth: referenceWidth,
            reduceIconSize: true,
            isActive: false,
          ),
          SizedBox(height: verticalSpacing),

          AxonItem(
            label: localizations.spaceTitle,
            iconPath: 'assets/icons/off/space.svg',
            onTap: () => SpacePage.open(context),
            screenHeight: screenHeight,
            referenceWidth: referenceWidth,
            reduceIconSize: true,
            isActive: false,
          ),
          SizedBox(height: verticalSpacing),

          // --- 1.5 DOCUMENT CHAT (RAG) ---
          AxonItem(
            label: localizations.ragFeatureTitle,
            iconPath: iconFor('attachment', 6),
            onTap: onDocumentsTap,
            screenHeight: screenHeight,
            referenceWidth: referenceWidth,
            reduceIconSize: true,
            isActive: activeTab == 6,
          ),
          SizedBox(height: verticalSpacing),

          // --- 2. ARTS ---
          AxonItem(
            label: localizations.arts,
            iconPath: iconFor('art', 4),
            onTap: onArtsTap,
            screenHeight: screenHeight,
            referenceWidth: referenceWidth,
            reduceIconSize: true,
            isActive: activeTab == 4,
          ),
          SizedBox(height: verticalSpacing),

          // --- 3. CREATE AI ---
          AxonItem(
            label: localizations.createAI,
            iconPath: iconFor('intelligence', 3),
            onTap: onCreateAITap,
            screenHeight: screenHeight,
            referenceWidth: referenceWidth,
            reduceIconSize: true,
            isActive: activeTab == 3,
          ),
          SizedBox(height: verticalSpacing),

          // --- 4. NEWS ---
          AxonItem(
            label: localizations.news,
            iconPath: iconFor('news', 2),
            onTap: onNewsTap,
            screenHeight: screenHeight,
            referenceWidth: referenceWidth,
            reduceIconSize: true,
            isActive: activeTab == 2,
          ),

          // Bottom Spacing before the list starts
          SizedBox(height: screenHeight * 0.02),
        ],
      ),
    );
  }
}
