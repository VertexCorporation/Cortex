import 'package:cortex/settings/widgets/profile_photo.dart';
import 'package:cortex/overflow.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/search_bar.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/axon/transition.dart';
import 'package:cortex/plugins/catalog.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/space/view.dart';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:cortex/design.dart';
// lib/axon/content.dart

import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:cortex/axon/inbox/logic/general.dart';

// Theme & Logic
import 'package:cortex/theme.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/login/upgrade.dart';
import 'package:cortex/funds/funds.dart';
import 'package:cortex/funds/backend/service.dart';

// Modular Widgets
import '../app.dart';
import '../../navigation.dart';
import 'widgets/header.dart';
import 'widgets/menu.dart';
import 'widgets/list.dart';

part 'content/search.dart';
part 'content/mobile.dart';
part 'content/body.dart';

class AxonContent extends StatelessWidget {
  final double referenceWidth;
  final ScrollController scrollController;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final Animation<double> searchModeAnimation;
  final Animation<double> entranceAnimation;
  final bool isSearchActive;
  final VoidCallback onNewChatTap;
  final VoidCallback onLibraryTap;
  final VoidCallback onTasksTap;
  final VoidCallback onDocumentsTap;
  final VoidCallback onCreateAITap;
  final VoidCallback onArtsTap;
  final VoidCallback onRoleplayTap;
  final VoidCallback onNewsTap;
  final VoidCallback onSettingsTap;
  final VoidCallback onExitSearchTap;
  final VoidCallback onCloseAxon;
  final ValueChanged<String> onSearchChanged;
  final int activeTab;

  const AxonContent({
    super.key,
    required this.referenceWidth,
    required this.scrollController,
    required this.searchController,
    required this.searchFocusNode,
    required this.searchModeAnimation,
    required this.entranceAnimation,
    required this.isSearchActive,
    required this.onNewChatTap,
    required this.onLibraryTap,
    required this.onTasksTap,
    required this.onDocumentsTap,
    required this.onCreateAITap,
    required this.onArtsTap,
    required this.onRoleplayTap,
    required this.onNewsTap,
    required this.onSettingsTap,
    required this.onExitSearchTap,
    required this.onCloseAxon,
    required this.onSearchChanged,
    required this.activeTab,
  });

  Widget _revealBottomButton(
    BuildContext context,
    Widget child, {
    required double start,
    required double end,
  }) {
    return AnimatedBuilder(
      animation: entranceAnimation,
      child: AxonSearchTransition(
        animation: searchModeAnimation,
        footer: true,
        child: child,
      ),
      builder: (context, child) {
        final double progress = Curves.easeOutCubic.transform(
          ((entranceAnimation.value - start) / (end - start)).clamp(0.0, 1.0),
        );
        final double direction = Directionality.of(context) == TextDirection.rtl
            ? 1.0
            : -1.0;
        final double remaining = 1.0 - progress;

        return IgnorePointer(
          ignoring: progress < 1.0,
          child: Opacity(
            opacity: progress,
            child: Transform.translate(
              offset: Offset(direction * 18.0 * remaining, 0),
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 7.0 * remaining,
                  sigmaY: 7.0 * remaining,
                ),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }

  (bool, bool, bool, bool, bool) _watchAccount(BuildContext context) {
    // PERFORMANCE: Granular selects instead of full watch to prevent
    // unnecessary rebuilds when unrelated UserProvider fields change.
    final isUserStateReady = context.select<UserProvider, bool>(
      (u) => u.isUserStateReady,
    );
    final isAnonymous = context.select<UserProvider, bool>(
      (u) => u.isAnonymous,
    );
    final isSubscribed = context.select<UserProvider, bool>(
      (u) => u.subscription.isActive,
    );
    final shouldShowSpecialOfferEntryPoint = context.select<FundsBackend, bool>(
      (f) => f.shouldShowSpecialOfferEntryPoint,
    );
    final hasFreeTrial = context.select<FundsBackend, bool>(
      (f) => f.hasFreeTrial,
    );

    return (isUserStateReady, isAnonymous, isSubscribed, shouldShowSpecialOfferEntryPoint, hasFreeTrial);
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final body = _buildBody(context);
    // Only Axon search owns this inset. Ignore a departing chat keyboard.
    return MediaQuery(
      data: isSearchActive ? MediaQuery.of(context)
          : MediaQuery.of(context).removeViewInsets(removeBottom: true),
      child: KeyboardInset(
        smoothJumps: true,
        child: RepaintBoundary(child: body),
      ),
    );
  }

}
