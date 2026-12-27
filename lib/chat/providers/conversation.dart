// lib/chat/providers/conversation.dart

import 'package:cortex/chat/flux.dart';
import 'dart:async';
import 'package:uuid/uuid.dart';

import 'package:cortex/chat/services/storage.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cortex/chat/messages/messages.dart';

import '../../cache.dart';
import '../../sync/open_conversation.dart';
import 'response_batch.dart';

part 'conversation/responses.dart';
part 'conversation/sessions.dart';
part 'conversation/failures.dart';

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
  final _loadClock = Stopwatch();
  bool fadeLoadedMessages = false;
  bool _isEphemeral = false; // [NEW] Track if session is not yet saved

  // Persisted snapshot for deleted models
  String? _persistedModelId;
  String? _persistedModelTitle;
  String? _persistedModelImagePath;

  int _lastCleanupToken = 0;

  late final _responseBatch = ResponseBatch(() => _messages, notifyListeners);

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
    _responseBatch.reset();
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
      if (value) _loadClock..reset()..start();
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
  bool _savingFlux = false;
  bool get savingFlux => _savingFlux;

  Future<void> saveFlux({
    required String? modelId,
    required String? modelTitle,
    required String? modelImagePath,
    required VoidCallback onSaved,
  }) async {
    final source = _conversationID;
    if (_savingFlux || !isFluxId(source) || _isWaitingForResponse ||
        _messages.isEmpty) return;
    _savingFlux = true;
    notifyListeners();
    try {
      final id = const Uuid().v4();
      final text = _messages.first.text.trim();
      final title = text.isEmpty ? (_conversationTitle ?? 'New Chat')
          : String.fromCharCodes(text.runes.take(80));
      final length = _messages.length;
      bool current() => _conversationID == source && !_isWaitingForResponse &&
          _messages.length == length;
      await ChatStorageService.saveFluxSnapshot(
        source: source!, id: id, title: title, messages: _messages,
        modelId: modelId, modelTitle: modelTitle,
        modelImagePath: modelImagePath, stillCurrent: current,
      );
      CacheService.invalidateConversationCache();
      if (!current()) return;
      _isEphemeral = false;
      _conversationID = id;
      _conversationTitle = title;
      _persistedModelId = modelId;
      _persistedModelTitle = modelTitle;
      _persistedModelImagePath = modelImagePath;
      onSaved();
    } finally {
      _savingFlux = false;
      notifyListeners();
    }
  }

  void updateConversationTitle(String newTitle) {
    _conversationTitle = newTitle;
    notifyListeners();
  }

  void clearConversation({
    bool resetLoadingState = true,
    bool startLoading = false,
  }) {
    // Cancel any pending stream updates
    _responseBatch.reset();
    _messages = [];
    _conversationID = null;
    _conversationTitle = null;
    _persistedModelId = null;
    _persistedModelTitle = null;
    _persistedModelImagePath = null;
    _isWaitingForResponse = false;
    _responseStopped = false;

    if (startLoading) {
      if (!_isLoadingMessages) _loadClock..reset()..start();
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
    _responseBatch.reset();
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
    _responseBatch.discardText();
    _messages = loadedMessages;
    _isLoadingMessages = false; // Loading complete
    _loadClock.stop();
    fadeLoadedMessages = _loadClock.elapsed >= const Duration(seconds: 1);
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
  }) => _sessionsStartNewConversationSession(
    id,
    title,
    modelIdForStorage,
    userMessage,
    modelTitleForStorage: modelTitleForStorage,
    modelImagePathForStorage: modelImagePathForStorage,
  );

  /// Appends a user message and a corresponding "thinking" bubble to an existing conversation.
  void appendMessageToConversation(Message userMessage) =>
      _sessionsAppendMessageToConversation(userMessage);

  /// Adds an assistant turn without inventing a user message. Flow uses this
  /// for Red/Green/Yellow (and later rounds) so every participant shares the
  /// normal conversation history as an ordinary assistant message.
  int appendAssistantThinking({
    required String model,
    required String flowParticipant,
  }) => _sessionsAppendAssistantThinking(
    model: model,
    flowParticipant: flowParticipant,
  );

  /// Starts a session solely in memory. Does not save to storage yet.
  /// Used for Flow Mode hidden prompts.
  void startEphemeralSession(
    String id,
    String modelIdForStorage,
    Message userMessage, {
    String? title,
  }) => _sessionsStartEphemeralSession(
    id,
    modelIdForStorage,
    userMessage,
    title: title,
  );

  /// Promotes an ephemeral session to a real stored conversation.
  Future<void> promoteToPersistentSession() =>
      _sessionsPromoteToPersistentSession();

  /// Saves a short Q&A created from the Android home-screen quick-ask widget.
  Future<void> importWidgetQaSession({
    required String id,
    required String prompt,
    required String answer,
    required String modelId,
    String? modelTitle,
    String? modelImagePath,
  }) => _sessionsImportWidgetQaSession(
    id: id,
    prompt: prompt,
    answer: answer,
    modelId: modelId,
    modelTitle: modelTitle,
    modelImagePath: modelImagePath,
  );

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
  void prepareForRegeneration(int aiMessageIndex, String newModelId) =>
      _responsesPrepareForRegeneration(aiMessageIndex, newModelId);

  /// Marks a truncated AI message as the target of a continuation request.
  ///
  /// Unlike [prepareForRegeneration] the existing text is KEPT: the stream
  /// buffer holds only new deltas, so continuation chunks append to the
  /// partial answer instead of replacing it. The stale `isIncomplete`
  /// marker is cleared up front; the server's fresh terminal `done` event
  /// re-applies it if the continuation is cut short again.
  void prepareForContinuation(int aiMessageIndex) =>
      _responsesPrepareForContinuation(aiMessageIndex);

  /// Appends a chunk of text to the last AI message in the list (for streaming responses).
  /// Uses throttling to prevent excessive UI rebuilds during fast streaming.
  void appendToLastBotMessage(String chunk) =>
      _responsesAppendToLastBotMessage(chunk);

  void updateLastBotMessageSources(List<dynamic> sources) =>
      _responsesUpdateLastBotMessageSources(sources);

  /// Forces an immediate UI update, bypassing throttle.
  void flushStreamUpdates() => _responsesFlushStreamUpdates();

  /// Updates a specific message in the list with new data.
  void updateMessageAtIndex(int index, Message updatedMessage) =>
      _responsesUpdateMessageAtIndex(index, updatedMessage);

  /// Updates the opacity of a message to trigger a fade-out animation.
  void fadeOutMessage(int index) => _responsesFadeOutMessage(index);

  /// Removes a message at a specific index from the list.
  void removeMessageAtIndex(int index) => _responsesRemoveMessageAtIndex(index);

  /// Removes all messages after [index] (inclusive).
  void removeMessagesAfter(int index) {
    if (index >= 0 && index < _messages.length) {
      _messages = _messages.sublist(0, index);
      notifyListeners();
    }
  }

  /// Finalizes the AI response at a specific index, marking it as complete.
  void finishBotResponse(int index) => _responsesFinishBotResponse(index);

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
    _responseBatch.publishText();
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
  }) => _failuresSetErrorMessage(
    index,
    errorMessage,
    isContentFlagError,
    errorCode: errorCode,
  );

  /// Adds a new user message and a corresponding error message to the list.
  void showSendError(
    Message userMessage,
    String errorMessage,
    bool isContentFlagError, {
    String? errorCode,
  }) => _failuresShowSendError(
    userMessage,
    errorMessage,
    isContentFlagError,
    errorCode: errorCode,
  );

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
  int? showCreditRecovery(Message userMessage, String recoveryText) =>
      _failuresShowCreditRecovery(userMessage, recoveryText);

  /// Replaces a credit-recovery assistant bubble's deterministic copy with
  /// the refined natural reply. Guards: correct conversation, valid index,
  /// still a plain assistant bubble (not error/thinking), and an actual
  /// change — a stale refinement arriving after a switch or reset is
  /// dropped silently.
  void updateCreditRecoveryText(
    int index,
    String text, {
    String? expectedConversationId,
  }) => _failuresUpdateCreditRecoveryText(
    index,
    text,
    expectedConversationId: expectedConversationId,
  );

  void _publishChanges() => notifyListeners();
}
