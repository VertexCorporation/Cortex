part of '../ai.dart';

class _InlineOptionsRow extends StatefulWidget {
  final Message message;
  final VoidCallback? onReport;
  final void Function({String? newModelId})? onRegenerate;
  final double scale;
  final bool revealComplete;
  final bool isExiting;

  const _InlineOptionsRow({
    required this.message,
    this.onReport,
    this.onRegenerate,
    required this.scale,
    required this.revealComplete,
    this.isExiting = false,
  });

  @override
  State<_InlineOptionsRow> createState() => _InlineOptionsRowState();
}

class _InlineOptionsRowState extends State<_InlineOptionsRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtl;
  List<MessageOption> _visibleOptions = [];
  Message? _sourceMessage;
  List<Source> _sources = const [];

  @override
  void initState() {
    super.initState();
    _animCtl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    // If the message is already done, start animation immediately
    if (widget.revealComplete && !widget.message.isError) {
      _animCtl.forward();
    }
  }

  @override
  void didUpdateWidget(covariant _InlineOptionsRow old) {
    super.didUpdateWidget(old);
    if (!old.revealComplete &&
        widget.revealComplete &&
        !widget.message.isError) {
      _animCtl.forward(from: 0.0);
    } else if (old.revealComplete && !widget.revealComplete) {
      _animCtl.reverse();
    }
  }

  @override
  void dispose() {
    _animCtl.dispose();
    super.dispose();
  }

  void _onCopyTapped() async {
    final localizations = AppLocalizations.of(context)!;
    final message = widget.message;
    final bool isMediaOnly =
        message.hasAttachments && message.displayableText.trim().isEmpty;

    if (isMediaOnly) {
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

    await Clipboard.setData(ClipboardData(text: Preferences.copyText(message.displayableText)));
    if (!mounted) return;
    Provider.of<IntrovertNotificationService>(context, listen: false)
        .showNotification(
            message: localizations.messageCopied,
            type: NotificationType.success);
  }

  Future<void> _saveFirstMediaToGallery(
      Message message, AppLocalizations localizations) async {
    final notificationService =
        Provider.of<IntrovertNotificationService>(context, listen: false);
    try {
      final firstPath = message.attachmentPaths.first;
      final ext = firstPath.toLowerCase().split('.').last;
      final isVideo = ['mp4', 'mov', 'avi', 'mkv', 'webm'].contains(ext);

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

  void _onChangeModelTapped() {
    showModelSelectionDialog(
      context: context,
      currentModelId: widget.message.model ?? '',
      onRegenerate: widget.onRegenerate,
    );
  }

  Widget _buildIcon(MessageOption option, double s, int index, int total) {
    // Staggered animation
    final start = (index / total) * 0.5;
    final end = start + 0.5;
    final animation = CurvedAnimation(
      parent: _animCtl,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );

    String iconAsset = '';
    VoidCallback onTap = () {};

    switch (option) {
      case MessageOption.copy:
        iconAsset = 'assets/icons/copy.svg';
        onTap = _onCopyTapped;
        break;
      case MessageOption.report:
        iconAsset = 'assets/icons/warning.svg';
        onTap = () => widget.onReport?.call();
        break;
      case MessageOption.regenerate:
        iconAsset = 'assets/icons/regenerate.svg';
        onTap = () => widget.onRegenerate?.call();
        break;
      case MessageOption.changeModel:
        iconAsset = 'assets/icons/variant.svg';
        onTap = _onChangeModelTapped;
        break;
      case MessageOption.speak:
        iconAsset = 'assets/icons/voice.svg';
        onTap = () {
          final ttsService = TtsService();
          final langCode = Localizations.localeOf(context).languageCode;
          ttsService.speak(widget.message.displayableText,
              languageCode: langCode);
        };
        break;
      default:
        break;
    }

    if (iconAsset.isEmpty) return const SizedBox.shrink();

    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(-0.3, 0), end: Offset.zero)
            .animate(animation),
        child: Padding(
          padding: EdgeInsets.only(right: 6.0 * s),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10 * s),
              onTap: onTap,
              splashColor:
                  AppColors.primaryColor.inverted.withValues(alpha: 0.1),
              highlightColor:
                  AppColors.primaryColor.inverted.withValues(alpha: 0.05),
              child: Padding(
                padding: EdgeInsets.all(6.0 * s),
                child: SvgPicture.asset(
                  iconAsset,
                  width: CortexDesign.iconSmall,
                  height: CortexDesign.iconSmall,
                  colorFilter: ColorFilter.mode(
                    AppColors.primaryColor.inverted,
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.revealComplete || widget.message.isError) {
      return const SizedBox.shrink();
    }

    final modelService = context.read<ModelService>();
    final creditsMgr = context.read<CreditsManager>();
    final totalCredits = creditsMgr.totalCreditsNotifier.value ?? 0;

    final viewModel = OptionsPanelViewModel(
      session: context.read<ChatSessionProvider>(),
      conversation: context.read<ConversationProvider>(),
      internet: context.read<InternetProvider>(),
      message: widget.message,
      modelService: modelService,
      totalCredits: totalCredits,
    );

    // Keep the pre-regeneration button set while the outgoing row is fading.
    // The provider is already waiting for the new response at this point,
    // which would otherwise hide or reorder the old controls mid-animation.
    if (!widget.isExiting || _visibleOptions.isEmpty) {
      _visibleOptions = viewModel.getVisibleOptions(context);
    }

    // Remove options that are not supported inline
    _visibleOptions.remove(MessageOption.stop);
    _visibleOptions.remove(MessageOption.changeModel);

    if (!identical(widget.message, _sourceMessage)) {
      _sourceMessage = widget.message;
      _sources = messageSources(widget.message.displayableText, widget.message.webSearchSources);
    }
    if (_visibleOptions.isEmpty && _sources.isEmpty) return const SizedBox.shrink();

    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Padding(
        padding:
            EdgeInsets.only(top: 10.0 * widget.scale, left: 2.0 * widget.scale),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 4 * widget.scale,
          children: [
            for (var i = 0; i < _visibleOptions.length; i++)
              _buildIcon(_visibleOptions[i], widget.scale, i, _visibleOptions.length),
            if (_visibleOptions.isNotEmpty)
              FadeTransition(
                opacity: _animCtl,
                child: IconButton(
                  tooltip: Localizations.localeOf(context).languageCode == 'tr'
                      ? 'Mesaj bilgisi' : 'Message details',
                  style: IconButton.styleFrom(
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.all(6 * widget.scale),
                  ),
                  icon: VertexIcon(Icons.info_outline_rounded,
                      size: CortexDesign.iconSmall, color: AppColors.primaryColor.inverted),
                  onPressed: () => _showDetails(context),
                ),
              ),
            if (_sources.isNotEmpty)
              FadeTransition(
                opacity: _animCtl.drive(CurveTween(curve: const Interval(.45, 1))),
                child: WebSearchSourcesWidget(
                  scale: widget.scale.clamp(.95, 1.15).toDouble(),
                  sources: _sources,
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showDetails(BuildContext context) {
    final m = widget.message;
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    final at = m.sentAt == null ? null : DateTime.fromMillisecondsSinceEpoch(m.sentAt!);
    final id = m.model?.trim() ?? '';
    var model = '—';
    if (id.isNotEmpty && id != 'dynamic' && id != 'cortex/auto') {
      final title = context.read<ModelService>().getPreciseModelData(
        id, langCode: Localizations.localeOf(context).languageCode,
      ).displayTitle.trim();
      model = title.isNotEmpty && title != 'Unknown Model' && title != id
          ? title
          : id.split('/').last.split(RegExp(r'[-_ ]+')).where((s) => s.isNotEmpty)
              .map((s) => s.toLowerCase() == 'gpt' ? 'GPT' : s[0].toUpperCase() + s.substring(1))
              .join(' ');
    }
    final l = MaterialLocalizations.of(context);
    final rows = [
      (Icons.memory, 'Model', model),
      (Icons.timer_outlined, tr ? 'Gönderim' : 'Sent', at == null ? '—' :
          '${l.formatMediumDate(at)} · ${l.formatTimeOfDay(TimeOfDay.fromDateTime(at), alwaysUse24HourFormat: true)}'),
      (Icons.text_fields_rounded, tr ? 'Karakter' : 'Characters', '${m.displayableText.characters.length}'),
      (Icons.language, tr ? 'Kaynak' : 'Sources', '${_sources.length}'),
      (Icons.description_outlined, tr ? 'Ek' : 'Attachments', '${m.attachmentPaths.length}'),
    ];
    showCortexSheet<void>(
      context: context, isScrollControlled: true, useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        final ink = AppColors.primaryColor.inverted;
        return SafeArea(top: false, child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr ? 'Mesaj bilgisi' : 'Message details',
                style: TextStyle(color: ink, fontSize: 21, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            for (final row in rows)
              Padding(padding: const EdgeInsets.symmetric(vertical: 13), child: Row(children: [
                VertexIcon(row.$1, size: 19, color: ink.withValues(alpha: .65)),
                const SizedBox(width: 12),
                Expanded(child: Text(row.$2, style: TextStyle(color: ink.withValues(alpha: .72)))),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: Text(row.$3, textAlign: TextAlign.right,
                    style: TextStyle(fontWeight: FontWeight.w500, color: ink))),
              ])),
          ]),
        ));
      },
    );
  }
}
