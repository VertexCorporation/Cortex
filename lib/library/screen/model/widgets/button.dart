import 'package:cortex/brand/icon.dart';
import 'package:cortex/settings/preferences.dart';
// lib/screens/models/screen/model/widgets/button.dart

import 'package:cortex/app.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../internet.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../../theme.dart';
import '../../../backend/utils.dart';
import '../../../providers/details.dart';
import '../../../providers/local.dart';

import 'package:cortex/design.dart';

import '../../../backend/security.dart';
import '../../../../../server/user.dart';
import '../../models/widgets/sheet.dart';

/// The bottom navigation bar for the Model Detail screen, handling all user actions.
///
/// This widget adapts its appearance and functionality based on the model's
/// state: whether it's a server-side model, a downloadable offline model,
/// a user-created model, or currently in the process of being downloaded or deleted.
class BottomActionButtons extends StatelessWidget {
  const BottomActionButtons({super.key});

  /// A unified method to handle starting a chat and navigating away.
  void _startChat(BuildContext context, ModelDetailProvider provider) {
    final userProvider = context.read<UserProvider>();
    final bool isSubscribed = userProvider.subscription.isActive;

    // Route the selected model, including mixed-media online families.
    final String chatModelId = provider.selectedVariantId;

    // Enforce Premium Restriction
    final isOnlineOrRP =
        provider.mainModel!.isServerSide ||
        provider.mainModel!.category == 'roleplay';
    if ((provider.mainModel!.isPremium || isOnlineOrRP) && !isSubscribed) {
      showPremiumBottomSheet(context);
      return;
    }

    // filePath is only relevant for downloaded offline models.
    final filePath = !provider.mainModel!.isServerSide && provider.isDownloaded
        ? context.read<ModelLocalStateProvider>().getFilePathById(chatModelId)
        : null;

    // Pop the screen and return a map containing the action and the necessary data.
    Navigator.of(context).pop({
      'action': 'start_chat',
      'modelId': chatModelId,
      'filePath': filePath,
      'model_updated':
          provider.didBaseModelChange, // Pass along the update status
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width.clamp(320.0, 460.0);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final localizations = AppLocalizations.of(context)!;
    final provider = context.watch<ModelDetailProvider>();
    final mainModel = provider.mainModel;

    if (mainModel == null) {
      return const SizedBox.shrink();
    }

    // --- UNIFIED HEIGHT CONSTANT ---
    // All button widgets will be constrained to this height.
    final buttonHeight =
        MediaQuery.textScalerOf(context).scale(16).clamp(16.0, 32.0) + 36;

    Widget buildContainer(Widget child) {
      return SafeArea(
        top: false,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: CortexDesign.readingInset(
              MediaQuery.sizeOf(context).width,
            ),
            vertical: screenHeight * 0.01,
          ),
          decoration: BoxDecoration(
            color: AppColors.background,
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 6,
                offset: Offset(0, -2),
              ),
            ],
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(screenWidth * 0.05),
              topRight: Radius.circular(screenWidth * 0.05),
            ),
          ),
          // Constrain the height of the child for consistency.
          child: SizedBox(height: buttonHeight, child: child),
        ),
      );
    }

    // --- DECISION LOGIC ---

    // CASE 1: The model is a user-created custom model.
    if (provider.isUserCreatedModel) {
      return buildContainer(
        _buildRemoveOrChatButtons(context, provider, localizations),
      );
    }
    // CASE 2: The model is a downloadable (offline) model.
    else if (!mainModel.isServerSide) {
      return buildContainer(
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (child, animation) =>
              FadeTransition(opacity: animation, child: child),
          child: provider.isDownloaded
              ? _buildRemoveOrChatButtons(context, provider, localizations)
              // Pass the buttonHeight to ensure consistent sizing.
              : _buildDownloadOrCancelButtons(
                  context,
                  provider,
                  localizations,
                  buttonHeight,
                ),
        ),
      );
    }
    // CASE 3: It's a non-removable, server-side model.
    else {
      return buildContainer(
        _buildChatOnlyButton(context, provider, localizations),
      );
    }
  }

  /// Builds the "Remove / Chat" button row for downloaded or user-created models.
  Widget _buildRemoveOrChatButtons(
    BuildContext context,
    ModelDetailProvider provider,
    AppLocalizations localizations,
  ) {
    final screenWidth = MediaQuery.sizeOf(context).width.clamp(320.0, 460.0);
    return Container(
      key: const ValueKey('removeAndChat'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(screenWidth * 0.03),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: provider.isDeleting
                  ? null
                  : () async {
                      CortexHaptics.lightImpact();
                      final success = await provider.removeModel(context);
                      if (success &&
                          provider.isUserCreatedModel &&
                          context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(screenWidth * 0.03),
                bottomLeft: Radius.circular(screenWidth * 0.03),
              ),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.septenaryColor,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(screenWidth * 0.03),
                    bottomLeft: Radius.circular(screenWidth * 0.03),
                  ),
                ),
                child: Text(
                  localizations.remove,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: screenWidth * 0.04,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
          Container(width: 1.0, color: AppColors.border),
          Expanded(
            child: InkWell(
              onTap: provider.isDeleting
                  ? null
                  : () {
                      CortexHaptics.lightImpact();
                      _startChat(context, provider);
                    },
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(screenWidth * 0.03),
                bottomRight: Radius.circular(screenWidth * 0.03),
              ),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E88E5),
                  borderRadius: BorderRadius.only(
                    topRight: Radius.circular(screenWidth * 0.03),
                    bottomRight: Radius.circular(screenWidth * 0.03),
                  ),
                ),
                child: Text(
                  localizations.chat,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: screenWidth * 0.04,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the "Download" or "Cancel" button for models that are not yet downloaded.
  Widget _buildDownloadOrCancelButtons(
    BuildContext context,
    ModelDetailProvider provider,
    AppLocalizations localizations,
    // Accept buttonHeight as a parameter for consistent sizing.
    double buttonHeight,
  ) {
    final screenWidth = MediaQuery.sizeOf(context).width.clamp(320.0, 460.0);
    final localProvider = context.read<ModelLocalStateProvider>();

    // For offline series, target the selected variant ID.
    final String targetId = provider.isOfflineSeries
        ? provider.selectedVariantId
        : provider.mainModel!.id;
    final String? targetUrl = provider.isOfflineSeries
        ? provider.selectedVariantUrl
        : provider.mainModel!.url;
    final int? targetSize = provider.isOfflineSeries
        ? provider.selectedVariantSize
        : provider.mainModel!.size;

    if (provider.isDownloading || provider.isPaused) {
      final manager = localProvider.downloadManagers[targetId];
      if (manager == null) return const SizedBox.shrink();
      return ListenableBuilder(
        listenable: manager,
        builder: (context, _) {
          final paused = manager.isPaused;
          final percent = manager.progress.clamp(0.0, 100.0);
          return Row(
            children: [
              IconButton(
                tooltip: paused
                    ? localizations.resume
                    : localizations.pauseSpeech,
                icon: VertexIcon(
                  paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                ),
                onPressed: () => paused
                    ? localProvider.resumeDownload(targetId)
                    : localProvider.pauseDownload(targetId),
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(localizations.downloaded(percent.round())),
                      ),
                    ),
                    const SizedBox(height: 5),
                    LinearProgressIndicator(
                      value: percent / 100,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: localizations.cancel,
                onPressed: () => localProvider.cancelDownload(targetId),
                icon: const VertexIcon(Icons.close_rounded),
              ),
            ],
          );
        },
      );
    }

    // Use Provider to listen to the centralized InternetProvider, which supports forceOffline.
    final internetProvider = Provider.of<InternetProvider>(context);
    final bool hasInternet = internetProvider.isConnected;

    final compatibility = localProvider.getCompatibilityStatus(
      targetSize,
      ram: provider.currentCapabilitiesSource?.ram,
    );
    final isCompatible = compatibility == CompatibilityStatus.compatible;

    bool valid = true;
    try {
      ModelSecurity.requireTrustedDownloadUri(targetUrl ?? '');
    } on FormatException {
      valid = false;
    }
    String buttonText;
    if (!valid) {
      buttonText = localizations.notAvailable;
    } else if (!hasInternet) {
      buttonText = localizations.noInternetConnection;
    } else if (!isCompatible) {
      buttonText = compatibility == CompatibilityStatus.insufficientRAM
          ? localizations.insufficientRAM
          : localizations.insufficientStorage;
    } else {
      buttonText = localProvider.downloadManagers[targetId]?.failed == true
          ? localizations.retry
          : localizations.download;
    }

    final isButtonEnabled = valid && hasInternet && isCompatible;

    return SizedBox(
      width: double.infinity,
      height: buttonHeight,
      child: ElevatedButton(
        onPressed: isButtonEnabled && !provider.isButtonLocked
            ? () {
                CortexHaptics.lightImpact();
                localProvider.requestPermissionAndStartDownload(
                  context: context,
                  id: targetId,
                  url: targetUrl,
                );
              }
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.primaryColor.inverted,
          side: BorderSide(color: AppColors.border),
          // Updated disabled color to match the new background color.
          disabledBackgroundColor: AppColors.background,
          disabledForegroundColor: AppColors.tertiaryColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(screenWidth * 0.03),
          ),
        ),
        child: Text(
          buttonText,
          style: TextStyle(
            fontSize: screenWidth * 0.04,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  /// Builds a simple, full-width "Chat" button.
  Widget _buildChatOnlyButton(
    BuildContext context,
    ModelDetailProvider provider,
    AppLocalizations localizations,
  ) {
    final screenWidth = MediaQuery.sizeOf(context).width.clamp(320.0, 460.0);

    return Container(
      key: const ValueKey('chatOnly'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(screenWidth * 0.03),
      ),
      child: InkWell(
        onTap: provider.isDeleting
            ? null
            : () {
                CortexHaptics.lightImpact();
                _startChat(context, provider);
              },
        borderRadius: BorderRadius.circular(screenWidth * 0.03),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF1E88E5),
            borderRadius: BorderRadius.circular(screenWidth * 0.03),
          ),
          child: Text(
            localizations.chat,
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.04,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
