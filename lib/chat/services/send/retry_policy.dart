import '../api.dart';
import '../chat_failure.dart';

/// A turn with attachments or an explicit replay must not be sent twice.
bool canRepeatSend(
  Object error, {
  required bool hasAttachments,
  required bool isExplicitRetry,
}) {
  if (hasAttachments || isExplicitRetry) return false;
  if (error is! ApiException) return true;
  return canRetryChatFailure(error.code) &&
      !const {
        'IMAGE_EDIT_FAILED',
        'MEDIA_GENERATION_FAILED',
        'MEDIA_GENERATION_UNAVAILABLE',
        'PROVIDER_RATE_LIMITED',
        'RATE_LIMIT_EXCEEDED',
        'RATE_LIMITED',
        'CONNECTION_ERROR',
        'MODERATION_UNAVAILABLE',
      }.contains(error.code);
}

bool shouldFallbackServerErrorToDynamic(Object error, String? modelId) {
  final normalizedModelId = (modelId ?? '').toLowerCase();
  if (normalizedModelId == 'cortex/auto' || normalizedModelId == 'dynamic') {
    return false;
  }

  if (error is! ApiException) return true;

  final code = error.code?.toUpperCase();
  if (code == null || code.isEmpty) return true;

  if (!canRetryChatFailure(code) || code == 'MODERATION_UNAVAILABLE') {
    return false;
  }

  // Provider-side/runtime failures should not leak as raw model failures.
  // Give Cortex dynamic chat one clean chance; if that also fails, the
  // caller will surface the localized error.
  return true;
}
