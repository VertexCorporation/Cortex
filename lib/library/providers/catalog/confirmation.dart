part of '../catalog.dart';

extension _ModelCatalogProviderConfirmation on ModelCatalogProvider {
  Future<bool> _confirmationShowRemoveConfirmationDialog(BuildContext context, String title,
      AppLocalizations localizations) async {
    final restoreNavBar = Darkener.darken();
    // Get screen dimensions once for responsive sizing.
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;

    final result = await showCortexDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'RemoveModelConfirmation',
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (ctx, _, _) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: screenWidth * 0.8,
              decoration: CortexGlass.decoration,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: EdgeInsets.all(screenWidth * 0.05),
                      // Dynamic padding
                      child: Column(
                        children: [
                          Text(
                            localizations.removeModel,
                            style: TextStyle(
                              fontSize: screenWidth * 0.045,
                              // Dynamic font size
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryColor.inverted,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: screenHeight * 0.02),
                          // Dynamic spacing
                          Text(
                            localizations.confirmRemoveModel(title),
                            style: TextStyle(
                              color: AppColors.primaryColor.inverted
                                  .withValues(alpha: 0.6),
                              fontSize:
                                  screenWidth * 0.035, // Dynamic font size
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    IntrinsicHeight(
                      child: CortexDialogActions(
                        children: [
                          Expanded(
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => Navigator.of(ctx).pop(false),
                                child: Container(
                                  alignment: Alignment.center,
                                  padding: EdgeInsets.symmetric(
                                      vertical: screenHeight * 0.02),
                                  // Dynamic padding
                                  child: Text(localizations.cancel,
                                      style: TextStyle(
                                        color: AppColors.senaryColor,
                                        fontSize: screenWidth *
                                            0.04, // Dynamic font size
                                      )),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => Navigator.of(ctx).pop(true),
                                child: Container(
                                  alignment: Alignment.center,
                                  padding: EdgeInsets.symmetric(
                                      vertical: screenHeight * 0.02),
                                  // Dynamic padding
                                  child: Text(localizations.remove,
                                      style: TextStyle(
                                        color: AppColors.septenaryColor,
                                        fontSize: screenWidth *
                                            0.04, // Dynamic font size
                                      )),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ).whenComplete(() {
      restoreNavBar();
    });

    return result ?? false;
  }
}
