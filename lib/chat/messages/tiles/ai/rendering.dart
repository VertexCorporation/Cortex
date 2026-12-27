part of '../ai.dart';

extension _AIMessageTileStateRendering on _AIMessageTileState {
  Widget _buildErrorOnlyTile() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: ChatFailureRow(
        message: widget.message,
        onRetry: widget.onRegenerate == null
            ? null
            : () => widget.onRegenerate!(),
      ),
    );
  }

  Widget _buildStandardTile(BuildContext context, double scale) {
    final displayedMessage = _regenerationMessage ?? widget.message;
    final displayedMedia = _isRegenerating
        ? (_regenerationEmbeddedMedia ?? widget.embeddedMedia)
        : widget.embeddedMedia;
    final headerData = displayedMessage.flowParticipant == null
        ? const _HeaderData(textToDisplay: 'Cortex', isCortexDynamic: true)
        : _AiHeader._resolveHeaderData(context, displayedMessage);
    return FadeTransition(
      opacity: _entryScaleAnim,
      child: FadeTransition(
        opacity: _fadeAnim,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: GestureDetector(
            behavior: HitTestBehavior.deferToChild,
            onTap: _flushAnimation,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _reveal,
                    builder: (context, _) => _AiHeader(
                    waiting: headerData.isCortexDynamic && displayedMessage.flowParticipant == null &&
                        displayedMedia == null && displayedMessage.isThinking &&
                        !displayedMessage.isError && !displayedMessage.isWebSearchActive &&
                        (displayedMessage.webSearchSources?.isEmpty ?? true) &&
                        displayedMessage.toolActivity.isEmpty && displayedMessage.toolSteps.isEmpty &&
                        _reveal.visibleText.isEmpty,
                    message: displayedMessage,
                    avatarPath: widget.avatarPath,
                    scale: scale,
                    thinkPulseAnim: _thinkPulseAnim,
                    thinkRotateAnim: _thinkRotateCtl,
                    headerEntryAnim: _headerEntryAnim,
                    modelDetailsAnim: _isRegenerating
                        ? _regenerationExitAnim
                        : headerData.isCortexDynamic
                            ? const AlwaysStoppedAnimation<double>(1)
                            : _headerEntryAnim,
                    textToDisplay: headerData.textToDisplay,
                    isCortexDynamic: headerData.isCortexDynamic,
                  )),
                  FadeTransition(
                    opacity: _headerEntryAnim,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FadeTransition(
                          opacity: _regenerationExitAnim,
                          child: AnimatedBuilder(
                            animation: _reveal,
                            builder: (context, _) => _AiBodyContent(
                              dynamicHeader: headerData.isCortexDynamic && displayedMessage.flowParticipant == null,
                              message: displayedMessage,
                              embeddedMedia: displayedMedia,
                              mediaAboveText: widget.mediaAboveText,
                              reveal: _reveal,
                              scale: scale,
                              parseCache: _parseCache,
                              onContinue: widget.onContinue,
                            ),
                          ),
                        ),
                        FadeTransition(
                          opacity: _regenerationExitAnim,
                          child: _InlineOptionsRow(
                            message: displayedMessage,
                            onReport: widget.onReport,
                            onRegenerate: widget.onRegenerate,
                            scale: scale,
                            revealComplete: _visualComplete || _isRegenerating,
                            isExiting: _isRegenerating,
                          ),
                        ),
                        if (Pref.times.enabled && displayedMessage.sentAt != null && !displayedMessage.isThinking)
                          Padding(padding: const EdgeInsets.symmetric(horizontal:12),
                            child: MessageClock(displayedMessage.sentAt!)),
                        if (_shouldShowFallbackNotice(
                          context,
                          displayedMessage,
                        ))
                          FadeTransition(
                            opacity: _regenerationExitAnim,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.0, end: 1.0),
                              duration: const Duration(milliseconds: 600),
                              curve: Curves.easeOutCubic,
                              builder: (context, value, child) {
                                return Transform.translate(
                                  offset: Offset(0, 10 * (1 - value)),
                                  child: Opacity(opacity: value, child: child),
                                );
                              },
                              child: Padding(
                                padding: EdgeInsets.only(
                                  top: 8 * scale,
                                  left: 12 * scale,
                                  right: 12 * scale,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: EdgeInsets.only(top: 2 * scale),
                                      child: SvgPicture.asset(
                                        'assets/icons/warning.svg',
                                        width: CortexDesign.icon,
                                        height: CortexDesign.icon,
                                        colorFilter: ColorFilter.mode(
                                          AppColors.primaryColor.inverted
                                              .withValues(alpha: 0.5),
                                          BlendMode.srcIn,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 8 * scale),
                                    Expanded(
                                      child: Text(
                                        AppLocalizations.of(context)!
                                            .fallbackInfoPanelText,
                                        style: TextStyle(
                                          fontSize: 11 * scale,
                                          color: AppColors.primaryColor.inverted
                                              .withValues(alpha: 0.5),
                                          height: 1.4,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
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
      ),
    );
  }
}
