part of '../panel.dart';

// ===========================================================================
// SECTION: UI WIDGET (Unchanged)
// ===========================================================================

class AnimatedMessageOptionsPanel extends StatefulWidget {
  final Message message;
  final Offset position;
  final VoidCallback onDismiss;
  final ValueNotifier<String> messageNotifier;
  final VoidCallback? onReport;
  final void Function({String? newModelId})? onRegenerate;
  final VoidCallback? onStop;
  final VoidCallback? onEdit;
  final VoidCallback? onSpeak;

  const AnimatedMessageOptionsPanel({
    super.key,
    required this.message,
    required this.position,
    required this.onDismiss,
    required this.messageNotifier,
    this.onReport,
    this.onRegenerate,
    this.onStop,
    this.onEdit,
    this.onSpeak,
  });

  @override
  State<AnimatedMessageOptionsPanel> createState() =>
      _AnimatedMessageOptionsPanelState();
}

class _AnimatedMessageOptionsPanelState
    extends State<AnimatedMessageOptionsPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    IntrovertNotificationService.registerPanel(this);
    _animationController =
        AnimationController(duration: _kShortAnimationDuration, vsync: this);
    _scaleAnimation = Tween<double>(begin: 0.7, end: 1.0).animate(
        CurvedAnimation(
            parent: _animationController, curve: Curves.easeOutCubic));
    _animationController.forward();
  }

  @override
  void dispose() {
    IntrovertNotificationService.unregisterPanel(this);
    _animationController.dispose();
    super.dispose();
  }

  void _dismissPanel() {
    if (!mounted) return;
    if (_animationController.status == AnimationStatus.forward ||
        _animationController.status == AnimationStatus.completed) {
      _animationController.reverse().then((_) {
        if (mounted) widget.onDismiss();
      });
    }
  }

  void _navigateToScreen(BuildContext context, Widget screen) {
    navigateToScreen(screen, direction: const Offset(1.0, 0.0));
  }

  void _onCopyTapped() async {
    final localizations = AppLocalizations.of(context)!;
    final message = widget.message;

    // Smart copy: if the message is media-only, try to copy the image file.
    // If copying fails (e.g. unsupported platform), fallback to saving to gallery.
    final bool isMediaOnly =
        message.hasAttachments && message.displayableText.trim().isEmpty;

    if (isMediaOnly) {
      _dismissPanel();
      try {
        final path = message.attachmentPaths.first;
        final success = await Pasteboard.writeFiles([path]);
        if (success) {
          if (!mounted) return;
          Provider.of<IntrovertNotificationService>(context, listen: false)
              .showNotification(
                  message: localizations.messageCopied,
                  type: NotificationType.success);
        } else {
          _saveFirstMediaToGallery(message, localizations);
        }
      } catch (e) {
        _saveFirstMediaToGallery(message, localizations);
      }
      return;
    }

    Clipboard.setData(ClipboardData(text: Preferences.copyText(message.displayableText)));
    Provider.of<IntrovertNotificationService>(context, listen: false)
        .showNotification(
            message: localizations.messageCopied,
            type: NotificationType.success);
    _dismissPanel();
  }

  Future<void> _saveFirstMediaToGallery(
      Message message, AppLocalizations localizations) async {
    final notificationService =
        Provider.of<IntrovertNotificationService>(context, listen: false);
    try {
      final firstPath = message.attachmentPaths.first;
      final ext = p.extension(firstPath).toLowerCase();
      final isVideo = ['.mp4', '.mov', '.avi', '.mkv', '.webm'].contains(ext);

      bool? success;
      if (isVideo) {
        success = await GallerySaver.saveVideo(firstPath);
      } else {
        success = await GallerySaver.saveImage(firstPath);
      }

      notificationService.showNotification(
        message: success == true
            ? localizations.downloadSuccess
            : localizations.downloadFailed,
        type:
            success == true ? NotificationType.success : NotificationType.error,
      );
    } catch (_) {
      notificationService.showNotification(
        message: localizations.downloadFailed,
        type: NotificationType.error,
      );
    }
  }

  void _onSelectTapped() {
    _dismissPanel();
    _navigateToScreen(
        context, SelectTextScreen(messageNotifier: widget.messageNotifier));
  }

  void _onChangeModelTapped() {
    _dismissPanel();
    showModelSelectionDialog(
      context: context,
      currentModelId: widget.message.model ?? '',
      onRegenerate: widget.onRegenerate,
    );
  }

  void _onDeleteTapped() {
    _dismissPanel();
    final conv = context.read<ConversationProvider>();
    final idx = conv.messages.indexWhere((m) => m.id == widget.message.id);
    if (idx >= 0) {
      conv.removeMessageAtIndex(idx);
    }
  }

  void _onBranchTapped() {
    _dismissPanel();
    final conv = context.read<ConversationProvider>();
    final idx = conv.messages.indexWhere((m) => m.id == widget.message.id);
    if (idx >= 0 && widget.onRegenerate != null) {
      final removeFrom = widget.message.isUserMessage ? idx + 1 : idx;
      conv.removeMessagesAfter(removeFrom);
      widget.onRegenerate!();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionProvider = context.watch<ChatSessionProvider>();
    final conversationProvider = context.watch<ConversationProvider>();
    final internetProvider = context.watch<InternetProvider>();
    final localizations = AppLocalizations.of(context)!;
    final modelService = context.read<ModelService>();
    final totalCredits =
        context.watch<CreditsManager>().totalCreditsNotifier.value ?? 0;

    final viewModel = OptionsPanelViewModel(
      session: sessionProvider,
      conversation: conversationProvider,
      internet: internetProvider,
      message: widget.message,
      modelService: modelService,
      totalCredits: totalCredits,
    );

    final List<MessageOption> visibleOptions =
        viewModel.getVisibleOptions(context);

    if (visibleOptions.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _dismissPanel());
      return const SizedBox.shrink();
    }

    final screenSize = MediaQuery.of(context).size;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    final panelWidth = (screenSize.width * _UIFactors.panelWidthFactor).clamp(180.0, 280.0);
    final optionHeight = (screenSize.height * _UIFactors.optionHeightFactor).clamp(44.0, 56.0);
    final borderRadius = (screenSize.width * _UIFactors.borderRadiusFactor).clamp(20.0, 26.0).toDouble();
    final margin = screenSize.width * _UIFactors.marginFactor;

    final double estimatedPanelHeight = visibleOptions.fold(0.0, (sum, opt) {
      if (opt == MessageOption.changeModel) {
        return sum +
            (optionHeight +
                (screenSize.height *
                    _UIFactors.changeModelVerticalPaddingFactor *
                    2));
      }
      return sum + optionHeight;
    });

    double targetLeft = widget.position.dx;
    double targetTop = widget.position.dy;

    if (targetLeft + panelWidth > screenSize.width - margin) {
      targetLeft = widget.position.dx - panelWidth;
      if (targetLeft < margin) targetLeft = margin;
    }
    if (targetTop + estimatedPanelHeight >
        screenSize.height - margin - keyboardHeight) {
      targetTop = widget.position.dy - estimatedPanelHeight;
      if (targetTop < margin) targetTop = margin;
    }

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: _dismissPanel,
              behavior: HitTestBehavior.opaque,
              child: Container(color: Colors.transparent),
            ),
          ),
          AnimatedPositioned(
            duration: _kLongAnimationDuration,
            curve: Curves.easeOut,
            left: targetLeft,
            top: targetTop,
            child: FadeTransition(opacity: _animationController, child: ScaleTransition(
              scale: _scaleAnimation,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(borderRadius),
                child: BackdropFilter(
                  filter: CortexGlass.blur,
                  child: Container(
                    width: panelWidth,
                    decoration: BoxDecoration(
                      color: CortexGlass.fill,
                      borderRadius: BorderRadius.circular(borderRadius),
                      border: Border.all(
                        color: CortexGlass.line,
                        width: 0.8,
                      ),

                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: visibleOptions.map((option) {
                        switch (option) {
                          case MessageOption.copy:
                            return OptionPanelItem(
                                label: localizations.copy,
                                iconAsset: 'assets/icons/copy.svg',
                                onTap: _onCopyTapped,
                                borderRadius: borderRadius);
                          case MessageOption.report:
                            return OptionPanelItem(
                                label: localizations.report,
                                iconAsset: 'assets/icons/warning.svg',
                                onTap: () {
                                  _dismissPanel();
                                  widget.onReport?.call();
                                },
                                borderRadius: borderRadius);
                          case MessageOption.regenerate:
                            return OptionPanelItem(
                                label: localizations.regenerate,
                                iconAsset: 'assets/icons/regenerate.svg',
                                onTap: () {
                                  _dismissPanel();
                                  widget.onRegenerate?.call();
                                },
                                borderRadius: borderRadius);
                          case MessageOption.select:
                            return OptionPanelItem(
                                label: localizations.selectText,
                                iconAsset: 'assets/icons/select.svg',
                                onTap: _onSelectTapped,
                                borderRadius: borderRadius);
                          case MessageOption.changeModel:
                            return OptionPanelItem(
                              label: localizations.changeModel,
                              iconAsset: 'assets/icons/variant.svg',
                              onTap: _onChangeModelTapped,
                              padding: EdgeInsets.symmetric(
                                horizontal: screenSize.width.clamp(320.0,440.0) *
                                    _UIFactors.horizontalPaddingFactor,
                                vertical: screenSize.height *
                                    _UIFactors.changeModelVerticalPaddingFactor,
                              ),
                              borderRadius: borderRadius,
                            );
                          case MessageOption.stop:
                            return OptionPanelItem(
                                label: localizations.stop,
                                iconAsset: 'assets/icons/stop.svg',
                                onTap: () {
                                  _dismissPanel();
                                  widget.onStop?.call();
                                },
                                borderRadius: borderRadius);
                          case MessageOption.edit:
                            return OptionPanelItem(
                                label: localizations.edit,
                                iconAsset: 'assets/icons/edit.svg',
                                onTap: () {
                                  _dismissPanel();
                                  widget.onEdit?.call();
                                },
                                borderRadius: borderRadius);
                          case MessageOption.speak:
                            return OptionPanelItem(
                                label: localizations.speakTheMessage,
                                iconAsset: 'assets/icons/voice.svg',
                                onTap: () {
                                  _dismissPanel();
                                  widget.onSpeak?.call();
                                },
                                borderRadius: borderRadius);
                          case MessageOption.delete:
                            return OptionPanelItem(
                                label: localizations.delete,
                                iconAsset: 'assets/icons/delete.svg',
                                onTap: _onDeleteTapped,
                                borderRadius: borderRadius);
                          case MessageOption.branch:
                            return OptionPanelItem(
                                label: localizations.branch,
                                iconAsset: 'assets/icons/flow.svg',
                                onTap: _onBranchTapped,
                                borderRadius: borderRadius);
                        }
                      }).toList(),
                    ),
                  ),
                ),
              ),
            )),
          ),
        ],
      ),
    );
  }
}
