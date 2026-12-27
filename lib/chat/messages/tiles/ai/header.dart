part of '../ai.dart';

class _AiHeader extends StatelessWidget {
  final bool waiting;
  final Message message;
  final String avatarPath;
  final double scale;
  final Animation<double> thinkPulseAnim;
  final Animation<double> thinkRotateAnim;
  final Animation<double> headerEntryAnim;
  final Animation<double> modelDetailsAnim;
  final String textToDisplay;
  final bool isCortexDynamic;

  static final _nameSplitter = RegExp(r'[-_]');

  const _AiHeader({
    required this.waiting,
    required this.message,
    required this.avatarPath,
    required this.scale,
    required this.thinkPulseAnim,
    required this.thinkRotateAnim,
    required this.headerEntryAnim,
    required this.modelDetailsAnim,
    required this.textToDisplay,
    required this.isCortexDynamic,
  });

  static _HeaderData _resolveHeaderData(BuildContext context, Message message) {
    final modelService = context.read<ModelService>();
    final langCode = Localizations.localeOf(context).languageCode;
    final mId = message.model ?? '';

    bool isDynamicConversationId(String? id) {
      final normalized = (id ?? '').trim().toLowerCase();
      return normalized == 'cortex/auto' || normalized == 'dynamic';
    }

    String? associatedUserModelId;
    final convProvider = context.read<ConversationProvider>();
    final messagesList = convProvider.messages;
    final msgIndex = messagesList.indexOf(message);
    if (msgIndex >= 0) {
      for (int i = msgIndex - 1; i >= 0; i--) {
        if (messagesList[i].isUserMessage) {
          associatedUserModelId = messagesList[i].model;
          break;
        }
      }
    }

    final bool conversationStartedAsDynamic =
        isDynamicConversationId(convProvider.persistedModelId) ||
        isDynamicConversationId(associatedUserModelId);

    final ModelEntity model;
    if (modelService.hasModelInCache(mId)) {
      model = modelService.getPreciseModelData(mId, langCode: langCode);
    } else if (convProvider.persistedModelId == mId &&
        convProvider.persistedModelTitle != null) {
      model = ModelEntity.fromMap({
        'id': mId,
        'title': convProvider.persistedModelTitle,
        'imagePath': convProvider.persistedModelImagePath,
        'producer': 'Unknown',
        'type': 'online',
        'category': 'online',
      }, langCode);
    } else {
      model = modelService.getPreciseModelData(mId, langCode: langCode);
    }

    String formatModelId(String rawId) {
      if (rawId.isEmpty) return 'Cortex';
      if (rawId == 'cortex/auto' || rawId == 'dynamic') return 'Cortex';
      String name = rawId.contains('/') ? rawId.split('/').last : rawId;
      return name
          .split(_nameSplitter)
          .map((w) {
            if (w.isEmpty) return '';
            if (w.toLowerCase() == 'gpt') return 'GPT';
            return '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}';
          })
          .join(' ');
    }

    final bool isCortexDynamic =
        isDynamicConversationId(mId) ||
        message.isServerFallback ||
        conversationStartedAsDynamic;

    String textToDisplay = '';
    if (isCortexDynamic) {
      textToDisplay = 'Cortex';
    } else if (model.category == 'self' || model.category == 'roleplay') {
      textToDisplay = model.displayTitle.isNotEmpty
          ? model.displayTitle
          : formatModelId(mId);
    } else {
      final parentSeries = ModelDataUtils.findParentSeriesData(
        mId,
        langCode: langCode,
        modelService: modelService,
      );
      final isRealVariantSeries =
          parentSeries != null &&
          parentSeries.variants != null &&
          parentSeries.variants!.isNotEmpty;
      if (isRealVariantSeries) {
        final seriesTitle = parentSeries.series ?? parentSeries.displayTitle;
        if (seriesTitle.isNotEmpty && seriesTitle != 'Unknown Model') {
          textToDisplay = seriesTitle;
        } else {
          textToDisplay =
              model.displayTitle.isNotEmpty &&
                  model.displayTitle != 'Unknown Model'
              ? model.displayTitle
              : formatModelId(mId);
        }
      } else if (model.displayTitle == 'Unknown Model' ||
          model.displayTitle.isEmpty) {
        textToDisplay = formatModelId(mId);
      } else if (model.displayTitle == model.id) {
        textToDisplay = formatModelId(mId);
      } else {
        textToDisplay = model.displayTitle;
      }
    }

    final participant = FlowParticipantMetadata.fromKey(
      message.flowParticipant,
    );
    if (participant != null) {
      textToDisplay =
          '${participant.localizedName(AppLocalizations.of(context)!)} | '
          '$textToDisplay';
    }
    return _HeaderData(
      textToDisplay: textToDisplay,
      isCortexDynamic: isCortexDynamic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final participant = FlowParticipantMetadata.fromKey(
      message.flowParticipant,
    );
    final identityColor = participant?.color ?? AppColors.primaryColor.inverted;

    // Reserve the header's vertical footprint before the first token arrives.
    // This keeps the whole message column from shifting when the model label
    // fades in or the search label changes.
    return SizedBox(
      height: 30 * scale,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _AiCortexIcon(
            isThinking: message.isThinking,
            inlineSize: 16 * scale,
            identityColor: identityColor,
          ),
          // Opacity keeps the header width stable while its metadata appears.
          FadeTransition(
            opacity: modelDetailsAnim,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(width: 8 * scale),
                if (!isCortexDynamic) _buildAvatar(scale * 0.7, identityColor),
                if (textToDisplay.isNotEmpty) ...[
                  if (!isCortexDynamic) SizedBox(width: 6 * scale),
                  if (!isCortexDynamic)
                    Text(
                      "|",
                      style: TextStyle(
                        color: identityColor.withValues(alpha: 0.5),
                        fontSize: 14 * scale,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  if (!isCortexDynamic) SizedBox(width: 6 * scale),
                  _IdentityLabel(
                    waiting: waiting,
                    name: ModelDataUtils.formatModelName(textToDisplay),
                    style: TextStyle(
                      color: identityColor.withValues(alpha: 0.7),
                      fontSize: 12 * scale,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(double s, Color identityColor) {
    final containerSize = 30 * s;
    final iconSize = 24 * s;
    final fallbackWidget = SvgPicture.asset(
      'assets/icons/self.svg',
      width: CortexDesign.icon,
      height: CortexDesign.icon,
      fit: BoxFit.contain,
      colorFilter: ColorFilter.mode(identityColor, BlendMode.srcIn),
    );
    Widget imageWidget;
    if (avatarPath.isEmpty || avatarPath.endsWith('self.svg')) {
      imageWidget = fallbackWidget;
    } else {
      final isSvg = avatarPath.toLowerCase().endsWith('.svg');
      final isAsset = avatarPath.startsWith('assets/');
      if (isSvg) {
        imageWidget = isAsset
            ? SvgPicture.asset(
                avatarPath,
                width: CortexDesign.icon,
                height: CortexDesign.icon,
                colorFilter: ColorFilter.mode(identityColor, BlendMode.srcIn),
                fit: BoxFit.contain,
                placeholderBuilder: (_) => fallbackWidget,
              )
            : (localSvgFile(
                  avatarPath,
                  width: iconSize,
                  height: iconSize,
                  colorFilter: ColorFilter.mode(identityColor, BlendMode.srcIn),
                  fit: BoxFit.contain,
                  placeholderBuilder: (_) => fallbackWidget,
                ) ??
                fallbackWidget);
      } else {
        ImageProvider imageProvider = isAsset
            ? AssetImage(avatarPath) as ImageProvider
            : (localFileImage(avatarPath) ??
                const AssetImage('assets/icons/self.svg'));
        final int cacheSize = (containerSize * 3).toInt().clamp(50, 200);
        imageProvider = ResizeImage(
          imageProvider,
          width: cacheSize,
          height: cacheSize,
        );
        imageWidget = Image(
          image: imageProvider,
          width: containerSize,
          height: containerSize,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallbackWidget,
        );
      }
    }
    return Container(
      padding: EdgeInsets.all(1.5 * s),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: identityColor.withValues(alpha: 0.35),
          width: 1.0,
        ),
      ),
      child: Container(
        width: containerSize,
        height: containerSize,
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          color: AppColors.secondaryColor,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: imageWidget,
      ),
    );
  }
}

/// Only the small face animates during generation.
class _AiCortexIcon extends StatelessWidget {
  const _AiCortexIcon({
    required this.isThinking,
    required this.inlineSize,
    required this.identityColor,
  });

  final bool isThinking;
  final double inlineSize;
  final Color identityColor;

  @override
  Widget build(BuildContext context) => CortexMascot(
    size: inlineSize,
    color: identityColor,
    pose: isThinking ? CortexPose.thinking : CortexPose.idle,
  );
}

class _HeaderData {
  final String textToDisplay;
  final bool isCortexDynamic;
  const _HeaderData({
    required this.textToDisplay,
    required this.isCortexDynamic,
  });
}


class _IdentityLabel extends StatefulWidget {
  const _IdentityLabel({required this.waiting, required this.name, required this.style});
  final bool waiting;
  final String name;
  final TextStyle style;

  @override
  State<_IdentityLabel> createState() => _IdentityLabelState();
}

class _IdentityLabelState extends State<_IdentityLabel> {
  bool entered = false;

  @override
  void initState() {
    super.initState();
    if (!widget.waiting) {
      entered = true;
    } else {
      // Let the parent tile fade in before sending its label into the icon.
      Future<void>.delayed(const Duration(milliseconds: 130), () {
        if (mounted) setState(() => entered = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final busy = widget.waiting && (entered || reduced);
    final label = busy ? (AppLocalizations.of(context)?.thinking ?? 'Thinking') : widget.name;
    final text = Text(label, key: ValueKey(busy), style: busy ? widget.style.copyWith(fontWeight: FontWeight.w400) : widget.style, maxLines: 1,
        overflow: TextOverflow.ellipsis);
    if (reduced) return text;
    return AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        reverseDuration: const Duration(milliseconds: 165),
        switchInCurve: const Interval(.38, 1, curve: Curves.easeOut),
        switchOutCurve: Curves.easeInOut,
        layoutBuilder: (current, previous) => Stack(
          clipBehavior: Clip.none,
          alignment: AlignmentDirectional.centerStart,
          children: [...previous, ?current],
        ),
        transitionBuilder: (child, animation) {
          final sign = Directionality.of(context) == TextDirection.ltr ? -1.0 : 1.0;
          return AnimatedBuilder(
            animation: animation,
            child: child,
            builder: (_, label) {
              final t = animation.value;
              if (t >= 1) return label!;
              final leaving = animation.status == AnimationStatus.reverse;
              final edge = (leaving ? 1 - t : t) * 1.7 - .35;
              // Keep the translation inside the icon gutter. Move the fade
              // with the glyphs so neither end meets a hard clipping edge.
              return Transform.translate(
                offset: Offset(sign * (widget.style.fontSize ?? 14) * .25 * (1 - t), 0),
                child: Opacity(
                  opacity: t,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => LinearGradient(
                      colors: leaving
                          ? const [Colors.transparent, Colors.white]
                          : const [Colors.white, Colors.transparent],
                      stops: [(edge - .35).clamp(0.0, 1.0).toDouble(),
                              (edge + .35).clamp(0.0, 1.0).toDouble()],
                    ).createShader(bounds),
                    child: label,
                  ),
                ),
              );
            },
          );
        },
        child: busy
            ? Shimmer.fromColors(
                key: const ValueKey('thinking'),
                period: const Duration(milliseconds: 1250),
                baseColor: (widget.style.color ?? AppColors.action).withValues(alpha: .42),
                highlightColor: (widget.style.color ?? AppColors.action).withValues(alpha: 1),
                child: text,
              )
            : text,
    );
  }
}
