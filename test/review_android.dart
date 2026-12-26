import 'package:cortex/chat/messages/activity.dart';
import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/messages/tiles/ai.dart';
import 'package:cortex/chat/messages/tiles/ai/reveal_text.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/screen/widgets/thinking.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/server/credits.dart';
import 'package:flutter/material.dart';
import 'package:cortex/theme.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

class _Models extends ChangeNotifier implements ModelService {
  @override
  bool hasModelInCache(String modelId) => true;

  @override
  ModelEntity getPreciseModelData(String modelId, {required String langCode}) =>
      ModelEntity.fromMap({
        'id': modelId.isEmpty ? 'cortex/auto' : modelId,
        'title': modelId.isEmpty ? 'Cortex' : modelId,
        'producer': 'Cortex',
        'type': 'online',
        'category': 'online',
      }, langCode);

  @override
  List<ModelEntity> getCachedModelsSync() => [];

  @override
  String getModelImagePath(ModelEntity model) => 'assets/icons/self.svg';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Session extends ChangeNotifier implements ChatSessionProvider {
  @override
  ModelEntity? get selectedModel => null;

  @override
  bool get isLocalModelLoaded => false;

  @override
  bool get isUserSubscribed => false;

  @override
  bool get isDynamicChat => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Credits implements CreditsManager {
  final ValueNotifier<int?> _credits = ValueNotifier<int?>(10);

  @override
  ValueNotifier<int?> get totalCreditsNotifier => _credits;

  @override
  bool get modelSelectionAllowed => true;

  @override
  bool get canChooseModel => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Internet extends ChangeNotifier implements InternetProvider {
  @override
  bool get isConnected => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Introvert implements IntrovertNotificationService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}


void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppColors.currentTheme = 'dark';
  runApp(const Review());
}
class Review extends StatefulWidget {
  const Review({super.key});
  @override
  State<Review> createState() => _ReviewState();
}
class _ReviewState extends State<Review> {
  int attempt = 0;
  Message message = Message(text:'', isUserMessage:false, model:'cortex/auto', isThinking:true);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(seconds: 2));
      for (final piece in ['Güneş ', 'battıktan sonra ', 'gökyüzü neden bir süre daha aydınlık kalır? ',
        'Güneş ufkun altına indiğinde bile atmosferin üst katmanları hâlâ ışık alır. ',
        'Havadaki küçük parçacıklar bu ışığı her yöne saçar. İşte bu kısa geçişe **alacakaranlık** diyoruz.']) {
        final updated = message.copyWithText(message.text + piece);
        setState(() => message = updated);
        await Future<void>.delayed(const Duration(milliseconds: 370));
      }
      setState(() => message = message.copyWith(isThinking:false));
      await Future<void>.delayed(const Duration(seconds: 3));
      setState(() {
        attempt++;
        message = Message(
          text: 'Bütün yanıt tek seferde geldiğinde de kelimeler sırayla görünmeli. Önce bu cümleyi, sonra ikinci satırı izleyebilirsin. **Kalın yazı** da aynı şekilde yumuşakça beliriyor.',
          isUserMessage: false,
          model: 'cortex/auto',
        );
      });
    });
  }
  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider<ConversationProvider>(
          create: (_) => ConversationProvider()..loadMessages([message])),
      ChangeNotifierProvider<ModelService>(create: (_) => _Models()),
      ChangeNotifierProvider<ChatSessionProvider>(create: (_) => _Session()),
      Provider<CreditsManager>(create: (_) => _Credits()),
      ChangeNotifierProvider<InternetProvider>(create: (_) => _Internet()),
      Provider<IntrovertNotificationService>(create: (_) => _Introvert()),
    ],
    child: MaterialApp(
      locale: const Locale('tr'),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Inter'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(

        body: SafeArea(child: SingleChildScrollView(child: AIMessageTile(
          key: ValueKey(attempt), message: message, avatarPath: 'assets/icons/self.svg',
        ))),
      ),
    ),
  );
}
