// lib/chat/providers/conversation.dart

import 'package:cortex/chat/flux.dart';
import 'dart:async';

import 'package:cortex/chat/services/storage.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cortex/chat/messages/messages.dart';

import '../../cache.dart';
import '../../sync/open_conversation.dart';

/// A dedicated provider responsible for managing the state of an active conversation.
///
/// This provider's single responsibility is to manage the lifecycle of messages.
/// It holds the list of messages, the current conversation's ID and title, and flags
/// related to the message stream, such as `isWaitingForResponse`. It does not
/// concern itself with model details, user authentication, or UI modes.
class ConversationProvider with ChangeNotifier {
  // ===========================================================================
  // SECTION 1: PRIVATE STATE VARIABLES
  // ===========================================================================

  List<Message> _messages = [];
  // Every assignment also tells cloud sync which chat is on screen, so remote
  // changes to it are parked until it closes (see sync/open_conversation.dart).
  String? _conversationIDValue;
  String? get _conversationID => _conversationIDValue;
  set _conversationID(String? value) {
    _conversationIDValue = value;
    OpenConversationTracker.set(value);
  }
  String? _conversationTitle;
  bool _isWaitingForResponse = false;
  bool _responseStopped = false;
  bool _isLoadingMessages = false;
  bool _justFinishedLoading = false;
  bool _isEphemeral = false; // [NEW] Track if session is not yet saved

  // Persisted snapshot for deleted models
  String? _persistedModelId;
  String? _persistedModelTitle;
  String? _persistedModelImagePath;

  int _lastCleanupToken = 0;

  // Streaming performance: throttle UI updates and use StringBuffer for memory efficiency
  Timer? _streamThrottleTimer;
  bool _hasPendingStreamUpdate = false;
  static const _streamThrottleDuration = Duration(milliseconds: 16); // ~60fps
  // Only unpublished deltas. Metadata-only copies retain their notifier,
  // while a replacement response gets an independent stream identity.
  final _pendingText = StringBuffer();
  ValueNotifier<String>? _pendingOwner;

  void _discardPendingText() {
    _pendingText.clear();
    _pendingOwner = null;
  }

  void _publishPendingText() {
    if (_pendingText.isEmpty) return;
    final message = _messages.lastOrNull;
    if (message == null || !identical(message.notifier, _pendingOwner)) {
      _discardPendingText();
      return;
    }
    final text = message.text + _pendingText.toString();
    _discardPendingText();
    _messages[_messages.length - 1] = message.copyWithText(text);
  }

  StreamSubscription? _authSub;

  // ===========================================================================
  // SECTION 1.5: INITIALIZATION
  // ===========================================================================

  ConversationProvider() {
    try {
      if (Firebase.apps.isNotEmpty) {
        var sessionUid = FirebaseAuth.instance.currentUser?.uid;
      _authSub = FirebaseAuth.instance.authStateChanges().listen((
          User? user,
        ) {
          final previousUid=sessionUid;
        sessionUid=user?.uid;
        if (user == null || (previousUid != null && previousUid != sessionUid)) {
            resetForLogout();
          }
        });
      }
    } catch (e) {
      // Ignored during testing if Firebase is not mocked
    }
  }

  @override
  void dispose() {
    _streamThrottleTimer?.cancel();
    _discardPendingText();
    _authSub?.cancel();
    super.dispose();
  }

  // ===========================================================================
  // SECTION 2: PUBLIC GETTERS
  // ===========================================================================
  bool get isLoadingMessages => _isLoadingMessages;

  /// Marks the conversation as loading, showing skeleton UI.
  void setLoadingMessages(bool value) {
    if (_isLoadingMessages != value) {
      _isLoadingMessages = value;
      notifyListeners();
    }
  }

  List<Message> get messages => _messages;

  String? get conversationID => _conversationID;

  String? get conversationTitle => _conversationTitle;

  bool get isWaitingForResponse => _isWaitingForResponse;

  bool get wasResponseStopped => _responseStopped;

  bool get justFinishedLoading => _justFinishedLoading;

  String? get persistedModelId => _persistedModelId;
  String? get persistedModelTitle => _persistedModelTitle;
  String? get persistedModelImagePath => _persistedModelImagePath;

  // ===========================================================================
  // SECTION 3: STATE MUTATION METHODS (ACTIONS)
  // ===========================================================================

  // -------------------- Conversation Lifecycle Actions --------------------

  /// Sets the context for an existing conversation that is being loaded.
  void setConversationContext(
    String id,
    String title, {
    String? persistedModelId,
    String? persistedModelTitle,
    String? persistedModelImagePath,
  }) {
    _conversationID = id;
    _conversationTitle = title;
    _persistedModelId = persistedModelId;
    _persistedModelTitle = persistedModelTitle;
    _persistedModelImagePath = persistedModelImagePath;
    notifyListeners();
  }

  /// Clears all message and conversation data. This should be called when
  /// a chat is exited or a new one is started.
  void updateConversationTitle(String newTitle) {
    _conversationTitle = newTitle;
    notifyListeners();
  }

  void clearConversation({
    bool resetLoadingState = true,
    bool startLoading = false,
  }) {
    // Cancel any pending stream updates
    _streamThrottleTimer?.cancel();
    _streamThrottleTimer = null;
    _hasPendingStreamUpdate = false;

    _discardPendingText();
    _messages = [];
    _conversationID = null;
    _conversationTitle = null;
    _persistedModelId = null;
    _persistedModelTitle = null;
    _persistedModelImagePath = null;
    _isWaitingForResponse = false;
    _responseStopped = false;

    if (startLoading) {
      _isLoadingMessages = true;
    } else if (resetLoadingState) {
      _isLoadingMessages = false;
    }

    _justFinishedLoading = false;
    notifyListeners();
  }

  /// Strictly resets all conversation state for a complete sign-out, ensuring
  /// no memory leaks or persisting sessions leak into another user's account.
  void resetForLogout() {
    _streamThrottleTimer?.cancel();
    _streamThrottleTimer = null;
    _hasPendingStreamUpdate = false;

    _discardPendingText();
    _messages = [];
    _conversationID = null;
    _conversationTitle = null;
    _persistedModelId = null;
    _persistedModelTitle = null;
    _persistedModelImagePath = null;
    _isWaitingForResponse = false;
    _responseStopped = false;
    _isLoadingMessages = false;
    _justFinishedLoading = false;
    _isEphemeral = false;
    notifyListeners();
  }

  /// Stops the current AI generation/streaming process.
  /// This sets a flag that services (like SendService) check to abort their loops.
  void stopGenerating() {
    if (_isWaitingForResponse) {
      _responseStopped = true;
      _isWaitingForResponse = false;
      // Flush pending updates when stopping
      flushStreamUpdates();
      notifyListeners();
    }
  }

  // -------------------- Message Management Actions --------------------

  /// Adds a full list of messages, typically when loading a conversation from history.
  void loadMessages(List<Message> loadedMessages) {
    _discardPendingText();
    _messages = loadedMessages;
    _isLoadingMessages = false; // Loading complete
    _justFinishedLoading = true;
    notifyListeners();
  }

  /// This prevents the scroll action from re-triggering on subsequent rebuilds.
  void consumeJustFinishedLoadingFlag() {
    _justFinishedLoading = false;
  }

  /// Truncates the message list to a specific index.
  /// Used by the EditService to prepare the UI for editing a message.
  void truncateMessages({required int upToIndex}) {
    if (upToIndex >= 0 && upToIndex <= _messages.length) {
      _messages = _messages.sublist(0, upToIndex);
      notifyListeners();
    }
  }

  /// Starts a new conversation session with the first user message.
  /// This atomic operation sets the conversation ID, title, and adds the
  /// initial user message and a "thinking" bubble.
  Future<void> startNewConversationSession(
    String id,
    String title,
    String modelIdForStorage,
    Message userMessage, {
    String? modelTitleForStorage,
    String? modelImagePathForStorage,
  }) async {
    _conversationID = id;
    _conversationTitle = title;

    final thinkingMessage = Message(
      text: "",
      isUserMessage: false,
      isThinking: true,
      model: userMessage.model,
    );

    _discardPendingText();
    _messages = [userMessage, thinkingMessage];
    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;

    // Persist the new conversation structure — await sequentially so the
    // inbox stream never fires before the DB row actually exists.
    notifyListeners();
    await (() async {
      try {
        final persistedTitle = await ChatStorageService.saveConversation(
          id,
          title,
          [],
          modelId: modelIdForStorage,
          modelTitle: modelTitleForStorage,
          modelImagePath: modelImagePathForStorage,
        );
        if (persistedTitle != null && _conversationID == id) {
          _conversationTitle = persistedTitle;
          notifyListeners();
        }
        await ChatStorageService.upsertMessage(id, 0, userMessage);
      } catch (e) {
        debugPrint(
          '[ConversationProvider] Failed to persist new conversation: $e',
        );
      }
    })();
    CacheService.invalidateConversationCache();

    notifyListeners();
  }

  /// Appends a user message and a corresponding "thinking" bubble to an existing conversation.
  void appendMessageToConversation(Message userMessage) {
    final thinkingMessage = Message(
      text: "",
      isUserMessage: false,
      isThinking: true,
      model: userMessage.model,
      flowParticipant: userMessage.flowParticipant,
    );

    _publishPendingText();
    _messages.add(userMessage);
    _messages.add(thinkingMessage);

    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;

    if (_conversationID != null) {
      ChatStorageService.upsertMessage(
        _conversationID!,
        _messages.length - 2,
        userMessage,
      );
    }

    notifyListeners();
  }

  /// Adds an assistant turn without inventing a user message. Flow uses this
  /// for Red/Green/Yellow (and later rounds) so every participant shares the
  /// normal conversation history as an ordinary assistant message.
  int appendAssistantThinking({
    required String model,
    required String flowParticipant,
  }) {
    final message = Message(
      text: '',
      isUserMessage: false,
      isThinking: true,
      model: model,
      flowParticipant: flowParticipant,
    );
    _publishPendingText();
    _messages.add(message);
    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;
    notifyListeners();
    return _messages.length - 1;
  }

  /// Starts a session solely in memory. Does not save to storage yet.
  /// Used for Flow Mode hidden prompts.
  void startEphemeralSession(
    String id,
    String modelIdForStorage,
    Message userMessage, {
    String? title,
  }) {
    _conversationID = id;
    _conversationTitle = title ?? "New Chat";
    _isEphemeral = true;

    final thinkingMessage = Message(
      text: "",
      isUserMessage: false,
      isThinking: true,
      model: userMessage.model,
    );

    _discardPendingText();
    _messages = [userMessage, thinkingMessage];
    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;

    notifyListeners();
  }

  /// Promotes an ephemeral session to a real stored conversation.
  Future<void> promoteToPersistentSession() async {
    if (!_isEphemeral || _conversationID == null || isFluxId(_conversationID)) return;

    final conversationId = _conversationID!;

    // We can use a generic title or generate one later.
    // For Flow Mode, we might have set a specific title in startEphemeralSession
    final title = _conversationTitle ?? "New Chat";

    final persistedTitle = await ChatStorageService.saveConversation(
      conversationId,
      title,
      [],
      modelId: _messages.first.model,
    );
    if (persistedTitle != null && _conversationID == conversationId) {
      _conversationTitle = persistedTitle;
      notifyListeners();
    }

    _publishPendingText();
    final futures = <Future>[];
    for (int i = 0; i < _messages.length; i++) {
      futures.add(
        ChatStorageService.upsertMessage(conversationId, i, _messages[i]),
      );
    }
    await Future.wait(futures);

    _isEphemeral = false;
  }

  /// Saves a short Q&A created from the Android home-screen quick-ask widget.
  Future<void> importWidgetQaSession({
    required String id,
    required String prompt,
    required String answer,
    required String modelId,
    String? modelTitle,
    String? modelImagePath,
  }) async {
    _streamThrottleTimer?.cancel();
    _streamThrottleTimer = null;
    _hasPendingStreamUpdate = false;

    final rawTitle = prompt.trim();
    final title = rawTitle.length > 36
        ? '${rawTitle.substring(0, 36)}…'
        : (rawTitle.isEmpty ? 'Cortex Widget' : rawTitle);
    final userMessage = Message(
      text: prompt,
      isUserMessage: true,
      model: modelId,
    );
    final assistantMessage = Message(
      text: answer,
      isUserMessage: false,
      isThinking: false,
      model: modelId,
    );

    _conversationID = id;
    _conversationTitle = title;
    _discardPendingText();
    _messages = [userMessage, assistantMessage];
    _isWaitingForResponse = false;
    _responseStopped = false;
    _isLoadingMessages = false;
    _justFinishedLoading = true;
    _isEphemeral = false;
    notifyListeners();

    try {
      final savedTitle = await ChatStorageService.saveConversation(
        id,
        title,
        const [],
        modelId: modelId,
        modelTitle: modelTitle,
        modelImagePath: modelImagePath,
      );
      if (savedTitle != null && _conversationID == id) {
        _conversationTitle = savedTitle;
      }
      await ChatStorageService.upsertMessage(id, 0, userMessage);
      await ChatStorageService.upsertMessage(id, 1, assistantMessage);
      CacheService.invalidateConversationCache();
      notifyListeners();
    } catch (error) {
      debugPrint('[ConversationProvider] Widget Q&A save failed: $error');
    }
  }

  /// Prepares the conversation state for a regeneration action in a single, atomic operation.
  ///
  /// This method replaces the previous two-step fade-out/finalize process. It works for two scenarios:
  /// 1. Regenerating an existing message: It truncates the message list to the target AI message's index.
  /// 2. Appending a new response (e.g., after an edit): It uses the full existing list.
  ///
  /// In both cases, it then appends a new "thinking" placeholder, ensuring the UI
  /// updates instantly and consistently without glitches or race conditions.
  ///
  /// - [aiMessageIndex]: The index where the new "thinking" bubble should be.
  ///   This is also the index at which the message list will be truncated.
  /// - [newModelId]: The model ID to associate with the new "thinking" message.
  void prepareForRegeneration(int aiMessageIndex, String newModelId) {
    if (aiMessageIndex < 0) {
      debugPrint(
        "[ConversationProvider] Invalid negative index for regeneration. Aborting.",
      );
      return;
    }

    // Atomically truncate the list. If the index is out of bounds (for appending),
    // it effectively takes the whole list.
    _publishPendingText();
    if (aiMessageIndex <= _messages.length) {
      _messages = _messages.sublist(0, aiMessageIndex);
    } else {
      debugPrint(
        "[ConversationProvider] Invalid index $aiMessageIndex for list of length ${_messages.length}. Aborting regeneration prep.",
      );
      return;
    }

    // Create and add the new "thinking" placeholder.
    final thinkingPlaceholder = Message(
      text: "",
      isThinking: true,
      isUserMessage: false,
      isError: false,
      opacity: 1.0,
      // Ensure it's visible.
      model: newModelId,
    );
    _messages.add(thinkingPlaceholder);

    // Update the provider's state to reflect the new operation.
    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;

    notifyListeners();
    debugPrint(
      "[ConversationProvider] Atomically prepared for regeneration. List truncated to index $aiMessageIndex and 'thinking' bubble added.",
    );
  }

  /// Marks a truncated AI message as the target of a continuation request.
  ///
  /// Unlike [prepareForRegeneration] the existing text is KEPT: the stream
  /// buffer holds only new deltas, so continuation chunks append to the
  /// partial answer instead of replacing it. The stale `isIncomplete`
  /// marker is cleared up front; the server's fresh terminal `done` event
  /// re-applies it if the continuation is cut short again.
  void prepareForContinuation(int aiMessageIndex) {
    if (aiMessageIndex < 0 || aiMessageIndex >= _messages.length) {
      debugPrint(
        "[ConversationProvider] Invalid index $aiMessageIndex for continuation. Aborting.",
      );
      return;
    }
    _publishPendingText();
    final target = _messages[aiMessageIndex];
    if (target.isUserMessage) {
      debugPrint(
        "[ConversationProvider] Continuation target is a user message. Aborting.",
      );
      return;
    }

    _messages[aiMessageIndex] = target.copyWith(
      isThinking: true,
      isIncomplete: false,
      toolActivity: '',
    );

    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;

    notifyListeners();
    debugPrint(
      "[ConversationProvider] Prepared for continuation at index $aiMessageIndex (${target.text.length} chars kept).",
    );
  }

  /// Appends a chunk of text to the last AI message in the list (for streaming responses).
  /// Uses throttling to prevent excessive UI rebuilds during fast streaming.
  void appendToLastBotMessage(String chunk) {
    if (chunk.isEmpty) return;
    final last = _messages.lastOrNull;
    if (last == null || last.isUserMessage) {
      _discardPendingText();
      final initial = chunk.startsWith('\n') ? chunk.trimLeft() : chunk;
      _messages.add(Message(text: initial, isUserMessage: false, isThinking: true));
    } else {
      if (!identical(_pendingOwner, last.notifier)) _discardPendingText();
      final first = last.text.isEmpty && _pendingText.isEmpty;
      if (first && chunk.trimLeft().isEmpty) return;
      _pendingOwner = last.notifier;
      _pendingText.write(first && chunk.startsWith('\n') ? chunk.trimLeft() : chunk);
      if (!first) {
        _scheduleStreamUpdate();
        return;
      }
    }
    // First token bypasses throttling. Subsequent chunks share the UI timer.
    _hasPendingStreamUpdate = true;
    flushStreamUpdates();
  }

  void updateLastBotMessageSources(List<dynamic> sources) {
    if (_messages.isNotEmpty && !_messages.last.isUserMessage) {
      final lastMessage = _messages.last;

      // Merge with existing sources if they exist, or just use the new ones
      List<dynamic> updatedSources = [];
      if (lastMessage.webSearchSources != null) {
        updatedSources.addAll(lastMessage.webSearchSources!);
      }
      for (var source in sources) {
        // Prevent duplicates
        bool exists = updatedSources.any((existing) {
          if (existing is Map && source is Map) {
            final url = source['url'] ?? source['link'];
            return url != null && (existing['url'] ?? existing['link']) == url;
          }
          return existing == source;
        });
        if (!exists) {
          updatedSources.add(source);
        }
      }

      _messages[_messages.length - 1] = lastMessage.copyWith(
        webSearchSources: updatedSources.isNotEmpty ? updatedSources : null,
      );
      _scheduleStreamUpdate(); // Reuse throttle logic
    }
  }

  /// Schedules a throttled UI update for streaming.
  void _scheduleStreamUpdate() {
    _hasPendingStreamUpdate = true;

    // If no timer is active, start a new throttle window
    if (_streamThrottleTimer == null || !_streamThrottleTimer!.isActive) {
      _streamThrottleTimer = Timer(_streamThrottleDuration, () {
        if (_hasPendingStreamUpdate) {
          _hasPendingStreamUpdate = false;
          _publishPendingText();
          notifyListeners();
        }
      });
    }
  }

  /// Forces an immediate UI update, bypassing throttle.
  /// Use this for important state changes like stream end.
  void flushStreamUpdates() {
    _streamThrottleTimer?.cancel();
    _streamThrottleTimer = null;
    if (_hasPendingStreamUpdate) {
      _hasPendingStreamUpdate = false;
      _publishPendingText();
      notifyListeners();
    }
  }

  /// Updates a specific message in the list with new data.
  void updateMessageAtIndex(int index, Message updatedMessage) {
    if (index >= 0 && index < _messages.length) {
      _messages[index] = updatedMessage;
      notifyListeners();
    }
  }

  /// Updates the opacity of a message to trigger a fade-out animation.
  void fadeOutMessage(int index) {
    if (index < 0 || index >= _messages.length) return;
    _messages[index] = _messages[index].copyWith(opacity: 0.0);
    _isWaitingForResponse = false;
    notifyListeners();
  }

  /// Removes a message at a specific index from the list.
  void removeMessageAtIndex(int index) {
    if (index >= 0 && index < _messages.length) {
      _messages.removeAt(index);
      notifyListeners();
    }
  }

  /// Removes all messages after [index] (inclusive).
  void removeMessagesAfter(int index) {
    if (index >= 0 && index < _messages.length) {
      _messages = _messages.sublist(0, index);
      notifyListeners();
    }
  }

  /// Finalizes the AI response at a specific index, marking it as complete.
  void finishBotResponse(int index) {
    // Guard against race conditions (e.g. StopService vs SendService completion)
    if (!_isWaitingForResponse) return;
    _isWaitingForResponse = false;

    // Flush any pending stream updates before finalizing
    flushStreamUpdates();

    if (index >= 0 && index < _messages.length) {
      final msg = _messages[index];

      // COSMETIC: Strip trailing markdown horizontal rules (---) that some
      // models add at the end of their responses. Only strip standalone ---
      // on its own line (not inside code blocks or inline).
      String cleanedText = msg.text;
      cleanedText = cleanedText.replaceAll(RegExp(r'\n---\s*$'), '');
      cleanedText = cleanedText.trimRight();

      if (msg.isThinking) {
        _messages[index] = msg.copyWith(
          text: cleanedText,
          isThinking: false,
          includeInContext: true,
          pendingMediaType: MediaGenerationType.none,
          toolActivity: '',
        );
      } else if (cleanedText != msg.text) {
        _messages[index] = msg.copyWith(
          text: cleanedText,
          pendingMediaType: MediaGenerationType.none,
          toolActivity: '',
        );
      } else if (msg.pendingMediaType != MediaGenerationType.none) {
        _messages[index] = msg.copyWith(
          pendingMediaType: MediaGenerationType.none,
          toolActivity: '',
        );
      }
      if (_conversationID != null) {
        if (_isEphemeral) {
          promoteToPersistentSession().then((_) {
            ChatStorageService.upsertMessage(
              _conversationID!,
              index,
              _messages[index],
            );
          });
        } else {
          ChatStorageService.upsertMessage(
            _conversationID!,
            index,
            _messages[index],
          );
        }
      }
    }
    notifyListeners();
  }

  /// Restores the waiting-for-response state when re-entering a conversation
  /// that has an active background stream. This ensures the UI shows the
  /// appropriate streaming/thinking indicators.
  void restoreWaitingState() {
    if (!_isWaitingForResponse) {
      _isWaitingForResponse = true;
      _responseStopped = false;
      notifyListeners();
    }
  }

  /// Appends a message restored from a background stream (e.g., when the
  /// user left and came back to a chat that was still generating).
  void appendBackgroundRestoredMessage(Message message) {
    _publishPendingText();
    _messages.add(message);
    _isWaitingForResponse = true;
    _responseStopped = false;
    notifyListeners();
  }

  // -------------------- Error Handling Actions --------------------

  /// Updates an existing AI message with an error state.
  void setErrorMessage(
    int index,
    String errorMessage,
    bool isContentFlagError, {
    String? errorCode,
  }) {
    if (index < 0 || index >= _messages.length) return;

    _publishPendingText();
    final aiMessage = _messages[index];

    // REFACTORED: We want to show the error message to the user (e.g. "Check your internet")
    // instead of silently removing the bubble, which makes it look like the app is ignoring them.

    // Only fade out if there is NO error message (which shouldn't happen usually)
    if (aiMessage.isThinking &&
        aiMessage.text.isEmpty &&
        errorMessage.isEmpty) {
      debugPrint(
        "[ConversationProvider] Error/Stop occurred with empty message. Fading out.",
      );
      _messages[index] = aiMessage.copyWith(opacity: 0.0);
      _isWaitingForResponse = false;
      notifyListeners();

      final cleanupToken = ++_lastCleanupToken;
      Future.delayed(const Duration(milliseconds: 250), () {
        if (cleanupToken != _lastCleanupToken) return;
        if (index < _messages.length && _messages[index].opacity == 0.0) {
          _messages.removeAt(index);
          notifyListeners();
        }
      });
      return;
    }

    _messages[index] = aiMessage.copyWith(
      text: errorMessage,
      isThinking: false,
      isError: true,
      errorCode: errorCode,
      pendingMediaType: MediaGenerationType.none,
      includeInContext: false,
      toolActivity: '',
    );

    if (_conversationID != null && !_isEphemeral) {
      ChatStorageService.upsertMessage(_conversationID!, index, _messages[index]);
    }

    if (isContentFlagError && index > 0) {
      final userMessageIndex = index - 1;
      final userMessage = _messages[userMessageIndex];
      if (userMessage.isUserMessage) {
        _messages[userMessageIndex] = userMessage.copyWith(
          includeInContext: false,
        );
        if (_conversationID != null) {
          ChatStorageService.updateStoredMessage(
            _conversationID!,
            _messages[userMessageIndex],
            userMessageIndex,
          );
        }
      }
    }

    _isWaitingForResponse = false;
    notifyListeners();
  }

  /// Adds a new user message and a corresponding error message to the list.
  void showSendError(
    Message userMessage,
    String errorMessage,
    bool isContentFlagError, {
    String? errorCode,
  }) {
    if (_messages.isNotEmpty && _messages.last.isThinking) {
      setErrorMessage(_messages.length - 1, errorMessage, isContentFlagError,
          errorCode: errorCode);
      return;
    }

    final finalUserMessage = userMessage.copyWith(
      includeInContext: !isContentFlagError,
    );
    final errorAIMessage = Message(
      text: errorMessage,
      isUserMessage: false,
      isError: true,
      errorCode: errorCode,
      pendingMediaType: MediaGenerationType.none,
      includeInContext: false,
    );

    _messages.add(finalUserMessage);
    _messages.add(errorAIMessage);

    if (_conversationID != null) {
      ChatStorageService.upsertMessage(
        _conversationID!,
        _messages.length - 2,
        finalUserMessage,
      );
      ChatStorageService.upsertMessage(
        _conversationID!, _messages.length - 1, errorAIMessage,
      );
    }

    _isWaitingForResponse = false;
    notifyListeners();
  }

  /// Adds a user message and ONE in-context assistant recovery reply for a
  /// recognized credit-limit refusal. Unlike [showSendError], the assistant
  /// bubble is a normal reply (not an error state): the turn stays part of
  /// the conversation history, so the chat reads naturally and the user can
  /// simply continue. The [recoveryText] starts as the deterministic
  /// canonical copy and is refined in place by [updateCreditRecoveryText]
  /// when the lightweight model answers.
  ///
  /// Returns the index of the assistant message for that refinement, or null
  /// when the conversation was torn down mid-flight (nothing inserted).
  int? showCreditRecovery(Message userMessage, String recoveryText) {
    // Mid-send failures leave the "thinking" bubble in place — convert it
    // into the recovery reply instead of appending a duplicate pair.
    if (_messages.isNotEmpty && _messages.last.isThinking) {
      final index = _messages.length - 1;
      _messages[index] = _messages.last.copyWith(
        text: recoveryText,
        isThinking: false,
        isError: false,
      );
      if (_conversationID != null) {
        ChatStorageService.updateStoredMessage(
          _conversationID!,
          _messages[index],
          index,
        );
      }
      _isWaitingForResponse = false;
      notifyListeners();
      return index;
    }

    final recoveryAiMessage = Message(text: recoveryText, isUserMessage: false);

    _publishPendingText();
    _messages.add(userMessage);
    _messages.add(recoveryAiMessage);

    if (_conversationID != null) {
      ChatStorageService.upsertMessage(
        _conversationID!,
        _messages.length - 2,
        userMessage,
      );
      ChatStorageService.upsertMessage(
        _conversationID!,
        _messages.length - 1,
        recoveryAiMessage,
      );
    }

    _isWaitingForResponse = false;
    notifyListeners();
    return _messages.length - 1;
  }

  /// Replaces a credit-recovery assistant bubble's deterministic copy with
  /// the refined natural reply. Guards: correct conversation, valid index,
  /// still a plain assistant bubble (not error/thinking), and an actual
  /// change — a stale refinement arriving after a switch or reset is
  /// dropped silently.
  void updateCreditRecoveryText(
    int index,
    String text, {
    String? expectedConversationId,
  }) {
    if (expectedConversationId != null &&
        _conversationID != expectedConversationId) {
      return;
    }
    if (index < 0 || index >= _messages.length) return;
    final message = _messages[index];
    if (message.isUserMessage || message.isError || message.isThinking) return;
    if (message.text == text) return;

    _messages[index] = message.copyWith(text: text);
    if (_conversationID != null) {
      ChatStorageService.updateStoredMessage(
        _conversationID!,
        _messages[index],
        index,
      );
    }
    notifyListeners();
  }
}
