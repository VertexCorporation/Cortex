/// Keep refusals, invalid input and account issues out of automatic failover
/// and one-tap replay. These need a change from the user first.
const chatCreditCodes = {
  'INSUFFICIENT_USER_CREDITS',
  'PREDIT_EXHAUSTED',
  'DREDIT_EXHAUSTED',
  'PREMIUM_TRIAL_EXHAUSTED',
  'DYNAMIC_CREDITS_EXHAUSTED',
  'LIMIT_IMAGE_INSUFFICIENT',
  'LIMIT_VIDEO_INSUFFICIENT',
  'LIMIT_AUDIO_INSUFFICIENT',
  'LIMIT_MEDIA_INSUFFICIENT',
  'INSUFFICIENT_CREDITS',
  'INSUFFICIENT_BALANCE',
  'CREDITS_EXHAUSTED',
  'CREDIT_EXHAUSTED',
  'QUOTA_EXCEEDED',
  'PAYMENT_REQUIRED',
  'USER_CREDIT_EXHAUSTED',
  'CREDIT_POLICY_BLOCKED',
};

bool canRetryChatFailure(String? code) =>
    !chatCreditCodes.contains(code) &&
    !const {
      'SAFETY_BLOCKED',
      'INVALID_REQUEST',
      'USER_CANCELLED',
      'CONTENT_FLAGGED',
      'PROMPT_FIREWALL_BLOCKED',
      'VIDEO_ULTRA_ONLY',
      'NO_USER',
      'NO_TOKEN',
      'USER_CHANGED',
      'TOKEN_INVALID',
      'TOKEN_MISSING',
      'INVALID_ARGUMENT',
      'PERMISSION_DENIED',
      'ATTACHMENT_TOO_LARGE',
      'ATTACHMENT_UNAVAILABLE',
      'FAL_IMAGE_REQUIRED',
      'FAL_AUDIO_REQUIRED',
      'FAL_VIDEO_REQUIRED',
      'FAL_IMAGE_CORRUPTED',
      'FAL_SCHEMA_REJECTED',
      'FAL_SCHEMA_INVALID',
      'MUSIC_MODEL_UNAVAILABLE',
    }.contains(code);
