part of '../offline_prompt_and_tokens_test.dart';

class _FakeSession extends ChangeNotifier implements ChatSessionProvider {
  _FakeSession(this._locale);

  final Locale _locale;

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
  Locale getLocale() => _locale;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeModelService implements ModelService {
  _FakeModelService(this.model);

  final ModelEntity model;

  @override
  ModelEntity getPreciseModelData(String modelId, {required String langCode}) =>
      model;

  @override
  bool hasModality(String modelId,
          {required String langCode, String? modality}) =>
      false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRagChat implements RagChatService {
  @override
  Future<String?> buildContext({
    required String queryText,
    required bool toggleEnabled,
    required List<String> toggleDocumentIds,
    required List<String> attachmentPaths,
  }) async =>
      null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Harness {
  _Harness({Locale locale = const Locale('en'), ModelEntity? model}) {
    model ??= offlineModel(id: 'qwen3-06b', chatFormat: qwenChatFormat());
    conversation = ConversationProvider();
    offline = OfflineService(
      responseService: ResponseService(
        conversationProvider: conversation,
        scrollService: ScrollService(),
      ),
      sessionProvider: _FakeSession(locale),
      modelService: _FakeModelService(model),
      contextService: ContextService(
        conversationProvider: conversation,
        modelService: _FakeModelService(model),
      ),
      ragChat: _FakeRagChat(),
    );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_llamaChannel, (call) async {
      calls.add(call.method);
      if (call.method == 'sendMessage') {
        prompts.add(call.arguments['message'] as String);
      }
      return null;
    });
  }

  late ConversationProvider conversation;
  late OfflineService offline;
  final List<String> calls = [];
  final List<String> prompts = [];

  Future<void> send(String text, String convId) async {
    await conversation.startNewConversationSession(
      convId,
      'Chat $convId',
      'qwen3-06b',
      Message(text: text, isUserMessage: true),
    );
    await offline.sendMessage(text, null, null, [], false, [], convId);
  }
}
