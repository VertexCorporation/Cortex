part of '../cards.dart';

extension _ModelTileStateDownloads on _ModelTileState {
  Widget _buildButton(BuildContext context, double w, AppLocalizations loc) {
    const double radiusFactor = .08;
    final double h = CortexDesign.control;
    final double btnW = w * .25;
    final BorderRadius br = BorderRadius.circular(w * radiusFactor);
    final manager = widget.manager;

    if (manager?.isDownloading ?? false) {
      return AnimatedCancelButton(
        key: ValueKey('cancel-${widget.model.id}'),
        onPressed: widget.onCancelDownload,
        width: btnW,
        height: h,
        borderRadius: w * radiusFactor,
        borderColor: AppColors.primaryColor.inverted,
        text: loc.cancel,
        fontSize: 14,
      );
    }

    if (manager?.isPaused ?? false) {
      return SizedBox(
        key: ValueKey('resume-${widget.model.id}'),
        width: btnW,
        height: h,
        child: ElevatedButton(
          onPressed: () {
            CortexHaptics.lightImpact();
            widget.onResumeDownload();
          },
          style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3B82F6),
              shape: RoundedRectangleBorder(borderRadius: br),
              padding: EdgeInsets.zero),
          child:
              FittedBox(child: Text(loc.resume, style: _boldWhite(context, w))),
        ),
      );
    }

    // Logic uses the entity's properties for clarity.
    final bool showChatButton =
        (widget.isDownloaded || (manager?.isDownloaded ?? false)) ||
            widget.model.isCustomModel ||
            widget.model.isServerSide;
    if (showChatButton) {
      Widget chatBtn = ElevatedButton(
        onPressed: () {
          CortexHaptics.lightImpact();
          // Check Premium Access
          final isOnlineOrRP =
              widget.model.isServerSide || widget.model.category == 'roleplay';
          if (widget.model.isPremium || isOnlineOrRP) {
            final userProvider =
                Provider.of<UserProvider>(context, listen: false);
            if (!userProvider.subscription.isActive) {
              showPremiumBottomSheet(context);
              return;
            }
          }
          widget.onChatPressed();
        },
        style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF3B82F6),
            shape: RoundedRectangleBorder(borderRadius: br),
            padding: EdgeInsets.zero),
        child: FittedBox(
          child: Text(loc.chat, style: _boldWhite(context, w)),
        ),
      );

      return SizedBox(
        key: ValueKey('chat-${widget.model.id}'),
        width: btnW,
        height: h,
        child: chatBtn,
      );
    }

    // Use Provider to listen to the centralized InternetProvider, which supports forceOffline.
    final internetProvider = Provider.of<InternetProvider>(context);
    final bool hasInternet = internetProvider.isConnected;

    final bool isCompatible =
        widget.compatibilityStatus == CompatibilityStatus.compatible;
    bool isButtonEnabled;
    String buttonText;
    double fontSize = w * .035;

    // Use entity property 'isServerSide'.
    if (!widget.model.isServerSide && !hasInternet) {
      buttonText = loc.noInternetConnection;
      isButtonEnabled = false;
      fontSize = w * .028;
    } else if (isCompatible) {
      buttonText = loc.download;
      isButtonEnabled = true;
    } else {
      buttonText =
          (widget.compatibilityStatus == CompatibilityStatus.insufficientRAM
              ? loc.insufficientRAM
              : loc.insufficientStorage);
      isButtonEnabled = false;
      fontSize = w * .025;
    }

    return SizedBox(
      width: btnW,
      height: h,
      child: ElevatedButton(
        onPressed: isButtonEnabled
            ? () {
                CortexHaptics.lightImpact();
                widget.onDownloadPressed();
              }
            : null,
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color>((s) =>
              s.contains(WidgetState.disabled)
                  ? AppColors.quaternaryColor
                  : AppColors.primaryColor.inverted),
          foregroundColor: WidgetStateProperty.resolveWith<Color>((s) =>
              s.contains(WidgetState.disabled)
                  ? AppColors.tertiaryColor
                  : AppColors.primaryColor),
          shape: WidgetStateProperty.all<RoundedRectangleBorder>(
              RoundedRectangleBorder(borderRadius: br)),
          padding: WidgetStateProperty.all<EdgeInsets>(EdgeInsets.zero),
        ),
        child: FittedBox(
            child: Text(buttonText,
                style: TextStyle(
                    fontSize: fontSize, fontWeight: FontWeight.bold))),
      ),
    );
  }
}
