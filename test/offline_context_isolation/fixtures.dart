part of '../offline_context_isolation_test.dart';

class _FakeSession extends ChangeNotifier implements ChatSessionProvider {
  @override
  String? get modelId => 'qwen3-06b';

  @override
  String? get modelPath => '/tmp/fake-model.gguf';

  bool _loaded = true;

  @override
  bool get isLocalModelLoaded => _loaded;

  @override
  void setLocalModelLoaded(bool value) {
    _loaded = value;
  }

  @override
  Locale getLocale() => const Locale('en');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Minimal stand-in for [ModelService]: answers everything with the
/// offline test model, no vision support.
class _FakeModelService implements ModelService {
  @override
  ModelEntity getPreciseModelData(String modelId,
          {required String langCode}) =>
      _offlineQwen;

  @override
  bool hasModality(String modelId,
          {required String langCode, String? modality}) =>
      false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Minimal stand-in for [RagChatService]: never injects context, records
/// the arguments so the test can prove RAG stays disabled by default.
class _FakeRagChat implements RagChatService {
  bool called = false;
  bool toggleEnabled = true;
  List<String> documentIds = const [];
  List<String> attachmentPaths = const [];

  @override
  Future<String?> buildContext({
    required String queryText,
    required bool toggleEnabled,
    required List<String> toggleDocumentIds,
    required List<String> attachmentPaths,
  }) async {
    called = true;
    this.toggleEnabled = toggleEnabled;
    documentIds = toggleDocumentIds;
    this.attachmentPaths = attachmentPaths;
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Wires a REAL ConversationProvider + ResponseService + ContextService +
/// OfflineService against a mocked native channel, mirroring the native
/// stop semantics: when Dart requests 'stopGeneration', the abandoned
/// stream emits one in-flight token and then its terminal ack.
class _Harness {
  _Harness() {
    conversation = ConversationProvider();
    ragChat = _FakeRagChat();
    offline = OfflineService(
      responseService: ResponseService(
        conversationProvider: conversation,
        scrollService: ScrollService(),
      ),
      sessionProvider: _FakeSession(),
      modelService: _FakeModelService(),
      contextService: ContextService(
        conversationProvider: conversation,
        modelService: _FakeModelService(),
      ),
      ragChat: ragChat,
    );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_llamaChannel, (call) async {
      calls.add(call.method);
      if (call.method == 'sendMessage') {
        final args = call.arguments as Map;
        prompts.add(args['message'] as String);
        final earlyToken = synchronousTokenOnSend;
        if (earlyToken != null) {
          await offline.methodCallHandler(
              MethodCall('onMessageResponse', earlyToken));
        }
        if (synchronousCompleteOnSend) {
          await offline.methodCallHandler(const MethodCall('onMessageComplete'));
        }
      } else if (call.method == 'stopGeneration') {
        // Mirror native semantics: the abandoned stream is halted, but not
        // before emitting one in-flight token and its terminal completion.
        await offline.methodCallHandler(
            const MethodCall('onMessageResponse', 'STALE_TURKISH_TOKEN'));
        await offline.methodCallHandler(const MethodCall('onMessageComplete'));
      }
      return null;
    });
  }

  late ConversationProvider conversation;
  late _FakeRagChat ragChat;
  late OfflineService offline;
  final List<String> calls = [];
  final List<String> prompts = [];
  String? synchronousTokenOnSend;
  bool synchronousCompleteOnSend = false;

  Future<void> deliverToken(String token) async {
    await offline.methodCallHandler(MethodCall('onMessageResponse', token));
  }

  Future<void> deliverComplete() async {
    await offline.methodCallHandler(const MethodCall('onMessageComplete'));
  }
}
