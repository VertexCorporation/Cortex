part of '../send.dart';

extension _TurnMemory on SendService {
  void _extractMemory({
    required BuildContext context,
    required String text,
    required String langCode,
    required String? originChat,
    required bool isServerSide,
    required bool isHidden,
  }) {
    final ownerGeneration = _userMemoryProvider.generation;
    if (!isFluxId(originChat) && isServerSide &&
        _userMemoryProvider.ready &&
        _userMemoryProvider.automatic &&
        text.isNotEmpty &&
        !isHidden &&
        isMemoryWorthy(text) &&
        // FIREWALL: an injection payload must never become a persistent
        // memory that is re-injected into every future request.
        PromptFirewall.inspect(text).action == FirewallAction.allow) {
      debugPrint("[SendService] Triggering Memory Extraction...");
      _apiService
          .extractUserMemory(text, langCode)
          .then((facts) async {
            if (facts != null && facts.isNotEmpty) {
              bool memoryAdded = false;
              for (final fact in facts) {
                if (PromptFirewall.inspect(fact).action !=
                    FirewallAction.allow) {
                  continue;
                }
                if (!_userMemoryProvider.memoryList.contains(fact)) {
                  if (ownerGeneration != _userMemoryProvider.generation ||
                      !_userMemoryProvider.automatic) {
                    return;
                  }
                  await _userMemoryProvider.addMemory(
                    fact,
                    source: 'chat',
                    chat: originChat,
                  );
                  memoryAdded = true;
                }
              }
              if (memoryAdded && context.mounted) {
                IntrovertNotificationService.show(
                  context,
                  langCode == 'tr' ? 'Hafıza güncellendi' : 'Memory updated',
                  type: NotificationType.memoryUpdated,
                );
              }
            }
          })
          .catchError((e) {
            debugPrint("MemoryExtraction error");
          });
    }
  }
}
