import 'package:cortex/notifications/introvert.dart';
// lib/chat/services/send/circuit.dart

import 'package:flutter/material.dart';
import 'package:cortex/l10n/app_localizations.dart';

/// Circuit breaker and fallback notice coordinator for model execution failures.
class CircuitBreaker {
  static final Set<String> _failedModels = {};

  bool isFailed(String modelId) => _failedModels.contains(modelId);

  void recordFailure(String modelId) {
    _failedModels.add(modelId);
  }

  void reset() {
    _failedModels.clear();
  }

  /// Displays a subtle, localized floating notice when a model fails and
  /// the system automatically falls back to a working alternative.
  void displayFallbackNotice(
    BuildContext? context,
    AppLocalizations localizations,
  ) {
    if (context == null || !context.mounted) return;

    IntrovertNotificationService.show(
      context,
      localizations.fallbackInfoPanelText,
      type: NotificationType.warning,
    );
  }
}
