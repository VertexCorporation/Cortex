import 'package:cloud_functions/cloud_functions.dart';
import 'package:cortex/app.dart';
import 'package:cortex/initialization.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Checks whether the server is currently in maintenance mode.
///
/// Returns `true` if maintenance is active, otherwise `false`.
Future<bool> checkMaintenanceMode() async {
  try {
    final callable = FirebaseFunctions.instanceFor(region: 'europe-west1')
        .httpsCallable('getServerStatus');

    final result = await callable.call();
    return result.data['isUnderMaintenance'] ?? false;
  } catch (e) {
    debugPrint(
      "Could not check maintenance mode, assuming it's off. Error: $e",
    );
    return false;
  }
}

class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key});

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 700),
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: Curves.easeOutCubic,
          ),
        );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _animationController.forward();
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final l10n = AppLocalizations.of(context)!;
            // Keep the original full-width, bottom-anchored phone artwork.
            // Give it its own space so long translations can scroll above it.
            if (constraints.maxWidth < 600 &&
                constraints.maxHeight > constraints.maxWidth) {
              return SingleChildScrollView(
                child: Column(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight:
                            (constraints.maxHeight - constraints.maxWidth * .9)
                                .clamp(0.0, double.infinity),
                      ),
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            constraints.maxWidth * .1,
                            24 + (constraints.maxHeight * .10).clamp(0.0, 80.0),
                            constraints.maxWidth * .1,
                            24,
                          ),
                          child: FadeTransition(
                            opacity: _fadeAnimation,
                            child: SlideTransition(
                              position: _slideAnimation,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildHeader(context, l10n, constraints),
                                  SizedBox(height: constraints.maxHeight * .04),
                                  TextButton(
                                    onPressed: () => context
                                        .read<AppInitializer>()
                                        .bypassMaintenanceMode(),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.tertiaryColor,
                                      textStyle: TextStyle(
                                        fontSize: (constraints.maxWidth * .04)
                                            .clamp(14.0, 18.0),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    child: Text(l10n.continueInOfflineMode),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Image.asset(
                      'assets/neuro/unamused.webp',
                      width: constraints.maxWidth,
                      height: constraints.maxWidth * .9,
                      alignment: Alignment.topCenter,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ],
                ),
              );
            }
            final landscape =
                constraints.maxWidth >= 720 &&
                constraints.maxWidth > constraints.maxHeight;
            final image = Image.asset(
              'assets/neuro/unamused.webp',
              height: (constraints.maxHeight * (landscape ? .58 : .30)).clamp(
                108.0,
                320.0,
              ),
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            );
            final copy = Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeader(context, l10n, constraints),
                const SizedBox(height: 24),
                _buildContinueButton(context, l10n, constraints),
              ],
            );
            return FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Center(
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: landscape ? 900 : 500,
                        ),
                        padding: const EdgeInsets.all(24),
                        child: landscape
                            ? Row(
                                children: [
                                  Expanded(flex: 4, child: image),
                                  const SizedBox(width: 32),
                                  Expanded(flex: 5, child: copy),
                                ],
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  copy,
                                  const SizedBox(height: 24),
                                  image,
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Builds the "Under Maintenance" title and descriptive message.
  Widget _buildHeader(
    BuildContext context,
    AppLocalizations l10n,
    BoxConstraints constraints,
  ) {
    final screenWidth = constraints.maxWidth;
    final screenHeight = constraints.maxHeight;

    // Use clamp to ensure font sizes are responsive but within reasonable limits.
    final titleFontSize = (screenWidth * 0.08).clamp(28.0, 32.0);
    final messageFontSize = (screenWidth * 0.045).clamp(16.0, 17.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.maintenanceTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: titleFontSize,
            fontWeight: FontWeight.bold,
            color: AppColors.primaryColor.inverted,
          ),
        ),
        SizedBox(height: (screenHeight * 0.02).clamp(12.0, 20.0)),
        Text(
          l10n.maintenanceMessage,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: messageFontSize,
            color: AppColors.primaryColor.inverted.withValues(alpha: .78),
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildContinueButton(
    BuildContext context,
    AppLocalizations l10n,
    BoxConstraints constraints,
  ) {
    return TextButton(
      onPressed: () {
        context.read<AppInitializer>().bypassMaintenanceMode();
      },
      style: TextButton.styleFrom(
        backgroundColor: AppColors.primaryColor.inverted,
        foregroundColor: AppColors.background,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        textStyle: TextStyle(
          fontSize: (constraints.maxWidth * 0.04).clamp(14.0, 16.0),
          fontWeight: FontWeight.w500,
        ),
      ),
      child: Text(l10n.continueInOfflineMode),
    );
  }
}
