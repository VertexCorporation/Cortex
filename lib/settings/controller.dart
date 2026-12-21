import 'package:cortex/search_bar.dart';
import 'package:cortex/search_results.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// lib/settings/controller.dart

import 'dart:async';
import 'package:cortex/analytics/service.dart';
import 'package:cortex/settings/providers/general.dart';
import 'widgets/panel.dart';
import '../sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app.dart';
import '../appbar.dart';
import '../cache.dart';
import '../fog.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import 'sections/data_sync.dart';
import 'sections/delete.dart';
import 'sections/header.dart';
import 'sections/language.dart';
import 'sections/settings.dart';
import 'sections/theme.dart';
import 'sections/voice.dart';
import 'sections/personalization.dart';
import 'sections/user.dart';
import 'skeleton.dart';

/// The main screen for displaying user settings.
class SettingsScreen extends StatefulWidget {
  final bool isFromActiveChat;

  const SettingsScreen({
    super.key,
    this.isFromActiveChat = false,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  late final ScrollController _scrollController;
  final _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addObserver(this);
    AnalyticsService().logSettingsScreen();
    debugPrint("[SettingsScreen] Initialized and observing app lifecycle.");
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    _scrollController.dispose();
    debugPrint(
        "[SettingsScreen] Disposed and stopped observing app lifecycle.");
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && mounted) {
      debugPrint(
          "[SettingsScreen] App resumed. Forcing a refresh of user data.");
      CacheService.invalidate(CacheKey.settingsUserData);
      context.read<SettingsGeneralProvider>().refreshData();
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    context.watch<ThemeProvider>();

    return LayoutBuilder(
      builder: (context, constraints) {
        // Enforce a maximum reference width so dialogs don't scale fonts infinitely.
        final double containerWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        // Clamp the mathematical width used for fonts/padding to 500px to maintain
        // reasonable proportions when presented in a 680px desktop dialog.
        final double scaleReferenceWidth =
            containerWidth > 500 ? 500 : containerWidth;
        final bool isTablet = containerWidth >= CortexDesign.medium;

        // Override MediaQuery so child widgets don't calculate based on the massive 1920px screen
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            size: Size(scaleReferenceWidth, MediaQuery.sizeOf(context).height),
          ),
          child: GestureDetector(
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: Scaffold(
              backgroundColor: AppColors.background,
              extendBodyBehindAppBar: true,
              appBar: CortexAppBar(
                titleText: AppLocalizations.of(context)!.settings,
                scrollController: _scrollController,
                leadingMode: CortexLeadingMode.back,
              ),
              body: Consumer<SettingsGeneralProvider>(
                builder: (context, generalProvider, child) {
                  final bool showSkeleton = generalProvider.userData == null;

                  return AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : CortexDesign.motion,
                    transitionBuilder: (child, animation) =>
                        FadeTransition(opacity: animation, child: child),
                    child: showSkeleton
                        ? const SkeletonLoader(key: ValueKey('skeleton'))
                        : _buildContent(context, widget.isFromActiveChat,
                            isTablet, AppLocalizations.of(context)!),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildContent(BuildContext context, bool isFromActiveChat,
      bool isTablet, AppLocalizations l10n) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final generalProvider = context.watch<SettingsGeneralProvider>();
    final bool isAnonymous = generalProvider.isAnonymous;

    final double topPadding = MediaQuery.paddingOf(context).top;

    bool matches(List<String> labels) =>
        labels.any((label) => label.toLowerCase().contains(_query));
    final List<Widget> settingsItems = [
      if (matches([
        l10n.profile,
        l10n.email,
        l10n.logout,
        l10n.security,
        l10n.password
      ])) ...[
        const ProfileHeaderSection(),
        if (!isAnonymous &&
            !generalProvider.isVerified &&
            generalProvider.hasInternet)
          const _UnverifiedAccountPanel(),
        if (!isAnonymous && generalProvider.hasInternet)
          const Padding(
              padding: EdgeInsets.only(top: 16), child: UserSection()),
        if (!isAnonymous && generalProvider.hasInternet)
          const Padding(
              padding: EdgeInsets.only(top: 16), child: SecuritySection()),
      ],
      if (matches([
        l10n.prefGeneral,
        l10n.language,
        l10n.theme,
        l10n.prefVoice,
        l10n.prefAppearance
      ])) ...[
        SettingLabel(l10n.prefGeneral),
        const SettingGroup(
            [AppLanguageSection(), AppThemeSection(), VoiceSection()]),
      ],
      if (matches([
        l10n.personalization,
        l10n.prefStyle,
        l10n.prefCustom,
        l10n.prefTone
      ])) ...[
        SettingLabel(l10n.personalization),
        const PersonalizationSection(),
        const SizedBox(height: 16),
      ],
      if (matches([
        l10n.dataSyncTitle,
        l10n.dataSyncCloudSyncSubtitle,
        l10n.dataSyncMediaSubtitle
      ]))
        const DataSyncSection(),
      if (matches([
        l10n.prefOther,
        l10n.prefChat,
        l10n.prefKeyboard,
        l10n.prefDevice,
        l10n.prefSupport,
        l10n.prefWifi,
        l10n.prefFont,
        l10n.prefPrivacy,
        l10n.storage
      ])) ...[
        SettingLabel(l10n.prefOther),
        SettingGroup([
          SettingRow(
              l10n.prefChat,
              () =>
                  openPreferences(context, PreferencePage.chat, l10n.prefChat),
              icon: Icons.chat_bubble_outline_rounded),
          SettingRow(
              l10n.prefDevice,
              () => openPreferences(
                  context, PreferencePage.device, l10n.prefDevice),
              icon: Icons.storage_rounded),
          SettingRow(
              l10n.prefSupport,
              () => showPreferencePanel<void>(
                  context, l10n.prefSupport, (_) => const SettingsSection()),
              icon: Icons.help_outline_rounded),
        ]),
        const SizedBox(height: 16),
      ],
      if (matches([l10n.deleteAccount, l10n.logout]))
        DeleteSection(isFromActiveChat: isFromActiveChat),
    ];

    return ScrollFog(
      scrollController: _scrollController,
      showTop: false,
      bottomFogHeight: 20,
      showBottom: true,
      child: Container(
        alignment: Alignment.topCenter,
        child: Container(
          constraints:
              BoxConstraints(maxWidth: isTablet ? CortexDesign.readingWidth : double.infinity),
          child: ScrollConfiguration(
            behavior:
                ScrollConfiguration.of(context).copyWith(overscroll: false),
            child: CustomScrollView(
              controller: _scrollController,
              key: const PageStorageKey('settingsContent'),
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                        CortexDesign.gutter(screenWidth),
                        topPadding,
                        CortexDesign.gutter(screenWidth),
                        12),
                    sliver: SliverToBoxAdapter(
                        child: CortexSearchBar(
                            controller: _search,
                            hintText: l10n.searchHint,
                            onChanged: (value) {
                              final next = value.trim().toLowerCase();
                              if (_query != next) setState(() => _query = next);
                            }))),
                SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                        CortexDesign.gutter(screenWidth),
                        0,
                        CortexDesign.gutter(screenWidth),
                        40),
                    sliver: SearchResults.sliver(_query,
                        child: settingsItems.isEmpty
                            ? SliverToBoxAdapter(
                                child: Center(child: Text(l10n.noFoundTitle)))
                            : SliverList.list(children: settingsItems))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UnverifiedAccountPanel extends StatefulWidget {
  const _UnverifiedAccountPanel();

  @override
  State<_UnverifiedAccountPanel> createState() =>
      __UnverifiedAccountPanelState();
}

class __UnverifiedAccountPanelState extends State<_UnverifiedAccountPanel> {
  Timer? _timer;
  int _remainingSeconds = 0;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resetTimer();
  }

  void _resetTimer() {
    _timer?.cancel();

    final generalProvider = context.read<SettingsGeneralProvider>();
    final createdAt = generalProvider.createdAt;
    final verifyAttempts = generalProvider.verificationAttempts;

    if (createdAt != null) {
      final deadline =
          createdAt.toDate().add(Duration(hours: 24 * (verifyAttempts + 1)));
      final difference = deadline.difference(DateTime.now());

      setState(() {
        _remainingSeconds = difference.isNegative ? 0 : difference.inSeconds;
      });

      if (_remainingSeconds > 0) {
        _startTimer();
      }
    }
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        if (mounted) {
          setState(() {
            _remainingSeconds--;
          });
        }
      } else {
        timer.cancel();
        if (mounted) {
          context.read<SettingsGeneralProvider>().refreshData();
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatRemainingTime(int totalSeconds) {
    if (totalSeconds < 0) totalSeconds = 0;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    return "${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    context.watch<ThemeProvider>();

    final appLocalizations = AppLocalizations.of(context)!;
    final generalProvider = context.watch<SettingsGeneralProvider>();
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bool isTablet = screenWidth >= CortexDesign.medium;

    final timeStr = _formatRemainingTime(_remainingSeconds);

    final double headerSize = 20;
    final double bodySize = 14;
    final double buttonHeight = isTablet ? 60.0 : screenHeight * 0.06;
    final double padding = CortexDesign.gutter(screenWidth);

    return Column(
      children: [
        Container(
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12.0),
            border: Border.all(color: AppColors.septenaryColor, width: 2),
          ),
          child: Column(
            children: [
              Text(
                appLocalizations.unverifiedAccountHeader,
                style: TextStyle(
                    fontSize: headerSize,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryColor.inverted),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: screenHeight * 0.01),
              Text(
                appLocalizations.unverifiedAccountWarning(timeStr),
                style: TextStyle(
                    fontSize: bodySize, color: AppColors.quinaryColor),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: screenHeight * 0.015),
              Text(
                timeStr,
                style: TextStyle(
                    fontSize: bodySize,
                    fontWeight: FontWeight.bold,
                    color: AppColors.septenaryColor),
              ),
              SizedBox(height: screenHeight * 0.015),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      minimumSize: Size.fromHeight(buttonHeight),
                      backgroundColor: AppColors.senaryColor,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10))),
                  onPressed: () {
                    CortexHaptics.lightImpact();
                    context.read<SettingsGeneralProvider>().refreshData();
                  },
                  child: Text(appLocalizations.verifyNow,
                      style: TextStyle(
                          color: AppColors.primaryColor,
                          fontSize: isTablet ? 18 : screenWidth * 0.04)),
                ),
              ),
              SizedBox(height: screenHeight * 0.015),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      minimumSize: Size.fromHeight(buttonHeight),
                      backgroundColor: AppColors.senaryColor,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10))),
                  onPressed: (generalProvider.isResendingEmail ||
                          generalProvider.verificationAttempts >= 2)
                      ? null
                      : () {
                          CortexHaptics.lightImpact();
                          context
                              .read<SettingsGeneralProvider>()
                              .resendVerificationEmail(appLocalizations);
                        },
                  child: generalProvider.isResendingEmail
                      ? SizedBox(
                          height: 24,
                          width: 24,
                          child: ActionShimmer(color: AppColors.primaryColor))
                      : Text(
                          appLocalizations.resendCode,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: (generalProvider.verificationAttempts >= 2)
                                  ? AppColors.quinaryColor
                                  : AppColors.primaryColor,
                              fontSize: isTablet ? 18 : screenWidth * 0.04),
                        ),
                ),
              ),
              if (generalProvider.verificationAttempts >= 2)
                Padding(
                  padding: EdgeInsets.only(top: screenHeight * 0.01),
                  child: Center(
                    child: Text(
                      appLocalizations.maxResendLimitReached,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.septenaryColor,
                          fontSize: bodySize,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: isTablet ? 24.0 : screenWidth * 0.04),
      ],
    );
  }
}
