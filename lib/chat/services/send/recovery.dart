part of '../send.dart';

extension _SendRecovery on SendService {
  void _handleSendError(
    Object error,
    bool isRegenerate,
    int? regenerateAiIndex,
    AppLocalizations localizations, {
    String? failedUserText,
    String? failedMode,
    String? failedModel,
    String? failedPlugins,
    List<String>? failedAttachmentPaths,
    String? generationTarget,
    String? langCode,
  }) {
    String errorMessage = error is ApiException
        ? error.message
        : localizations.anErrorOccurred;
    final errorCode = error is ApiException ? error.code : null;
    final bool isContentFlagError =
        error is ApiException &&
        error.message == localizations.errorPromptFlagged;

    // Credit-limit conversational recovery: a typed server refusal is
    // answered with ONE natural assistant message instead of an error
    // bubble. The bubble starts as the same canonical credit copy the
    // briefing overlay uses (what happened, when it renews, what to do) and
    // is refined in place by a lightweight-model reply composed from
    // structured facts only — see `_recoverCreditRefusal`. When the client
    // credit state is too thin to be deterministic, or the refusal came from
    // a regenerate turn, the error styling with the canonical copy is kept.
    if (error is ApiException) {
      final credits = CreditsManager.instance;
      final String? deterministicCopy = creditRefusalRecoveryMessage(
        code: error.code,
        spendable: credits.spendableNotifier.value,
        debtFloor: credits.debtFloor,
        access: credits.accessNotifier.value,
        tier: credits.subscriptionTier,
        renewalRemaining: credits.nextDailyRenewal().difference(DateTime.now()),
        localizations: localizations,
      );
      if (deterministicCopy != null && !isRegenerate) {
        _recoverCreditRefusal(
          code: error.code ?? 'INSUFFICIENT_CREDITS',
          deterministicCopy: deterministicCopy,
          failedUserText: failedUserText ?? '',
          failedAttachmentPaths: failedAttachmentPaths ?? const <String>[],
          generationTarget: generationTarget,
          langCode: langCode,
        );
        return;
      }
      errorMessage = deterministicCopy ?? errorMessage;
    }

    if (isRegenerate && regenerateAiIndex != null) {
      _conversationProvider.setErrorMessage(
        regenerateAiIndex,
        errorMessage,
        isContentFlagError,
        errorCode: isContentFlagError ? 'CONTENT_FLAGGED' : errorCode,
      );
    } else {
      final userMessagePlaceholder = Message(
        id: _uuid.v4(),
        text: failedUserText ?? "",
        inputMode: failedMode,
        retryPlugins: failedPlugins,
        model: failedModel,
        isUserMessage: true,
        attachmentPaths:
            failedAttachmentPaths ??
            _inputProvider.attachments.map((a) => a.file.path).toList(),
        includeInContext: !isContentFlagError,
      );

      _conversationProvider.showSendError(
        userMessagePlaceholder,
        errorMessage,
        isContentFlagError,
        errorCode: isContentFlagError ? 'CONTENT_FLAGGED' : errorCode,
      );
    }
  }

  /// One recovery in flight at a time, plus a dedupe key so the same refusal
  /// surfacing twice within a few seconds (double dispatch, send + regenerate
  /// overlap) inserts exactly one recovery pair.
  static bool _recoveryInFlight = false;
  static String? _lastRecoveryKey;
  static DateTime _lastRecoveryAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Credit-limit recovery for a recognized, typed server refusal.
  ///
  /// Shows the deterministic canonical copy as ONE in-context assistant
  /// message immediately (so feedback never waits on the network), then
  /// refines that same bubble in place with a natural reply composed by the
  /// backend's lightweight model from STRUCTURED FACTS ONLY — no invented
  /// prices, renewal dates, or policy, and never an answer to the original
  /// request.
  ///
  /// Safety properties: the model call goes straight to the fast endpoint
  /// (never through the send flow, so it cannot re-enter this code path and
  /// cannot recurse); it is one-shot — any failure keeps the deterministic
  /// copy with no retry and no resend of the original request; the in-flight
  /// flag and dedupe key collapse duplicate refusals into one message.
  Future<void> _recoverCreditRefusal({
    required String code,
    required String deterministicCopy,
    required String failedUserText,
    required List<String> failedAttachmentPaths,
    required String? generationTarget,
    required String? langCode,
  }) async {
    final credits = CreditsManager.instance;

    final dedupeKey = '$code|${credits.spendableNotifier.value}';
    final now = DateTime.now();
    if (_recoveryInFlight) return;
    if (_lastRecoveryKey == dedupeKey &&
        now.difference(_lastRecoveryAt) < const Duration(seconds: 3)) {
      return;
    }
    _recoveryInFlight = true;
    _lastRecoveryKey = dedupeKey;
    _lastRecoveryAt = now;

    try {
      final aiIndex = _conversationProvider.showCreditRecovery(
        Message(
          text: failedUserText,
          isUserMessage: true,
          attachmentPaths: failedAttachmentPaths,
        ),
        deterministicCopy,
      );
      if (aiIndex == null) return;

      final naturalReply = await _apiService.getCreditRecoveryMessage(
        failedUserText: failedUserText,
        operation: generationTarget == 'music' ? 'audio' : generationTarget ?? 'text',
        code: code,
        spendable: credits.spendableNotifier.value ?? 0,
        debtFloor: credits.debtFloor,
        access: credits.accessNotifier.value,
        tier: credits.subscriptionTier,
        renewalRemaining: credits.nextDailyRenewal().difference(DateTime.now()),
        langCode: langCode ?? 'en',
      );
      if (naturalReply == null || naturalReply.isEmpty) return;

      _conversationProvider.updateCreditRecoveryText(aiIndex, naturalReply);
    } finally {
      _recoveryInFlight = false;
    }
  }

  String _localizedFalFallbackMessage(
    ApiException error,
    AppLocalizations localizations,
  ) {
    switch (error.code) {
      case 'FAL_IMAGE_REQUIRED':
        return localizations.falErrorImageRequired;
      case 'FAL_AUDIO_REQUIRED':
        return localizations.falErrorAudioRequired;
      case 'FAL_VIDEO_REQUIRED':
        return localizations.falErrorVideoRequired;
      case 'FAL_IMAGE_CORRUPTED':
        return localizations.falErrorImageCorrupted;
      case 'FAL_SCHEMA_INVALID':
        return localizations.falErrorSchemaInvalid;
      case 'FAL_SCHEMA_REJECTED':
        return localizations.falErrorSchemaRejected;
      default:
        return error.message;
    }
  }
}
