import 'dart:convert';
import 'package:cortex/news/service.dart';
import 'package:cortex/initialization.dart';
import 'package:cortex/internet.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Ready extends Fake implements AppInitializer {
  @override
  Future<void> get onCoreServicesReady => Future<void>.value();
}

class _Online extends Fake implements InternetProvider {
  @override
  bool get isConnected => true;
  @override
  void addListener(void Function() listener) {}
  @override
  void removeListener(void Function() listener) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('multilingual feed reuses versions and accepts an empty publication', () async {
    SharedPreferences.setMockInitialValues({});
    final dio = Dio();
    var posts = 0, downloads = 0;
    dio.interceptors.add(InterceptorsWrapper(onRequest: (req, handler) {
      if (req.method == 'POST') {
        posts++;
        final version = jsonDecode(req.data as String)['data']?['version'];
        handler.resolve(Response(requestOptions: req, statusCode: 200, data: {
          'result': version == 'a' && posts == 2
              ? {'version':'a', 'unchanged':true}
              : {'version':posts == 1 ? 'a' : 'b','signedUrl':'https://example.invalid/news'}
        }));
      } else {
        downloads++;
        final bytes = utf8.encode(downloads == 1
            ? '[{"id":"a","translations":{"en":{"title":"News","summary":"Summary"}}}]'
            : '[]');
        handler.resolve(Response<List<int>>(requestOptions:req,statusCode:200,data:bytes));
      }
    }));
    final news = NewsService(dio:dio,appInitializer:_Ready(),internetProvider:_Online());
    addTearDown(news.dispose);
    await Future.wait([news.loadNewsForLanguage('tr'),news.loadNewsForLanguage('en')]);
    expect(news.articles.single.id,'a');
    await news.loadNewsForLanguage('de');
    expect(posts,1);
    await news.forceRefreshCurrentLanguage();
    expect(downloads,1);
    await news.forceRefreshCurrentLanguage();
    expect(news.articles,isEmpty);
    expect(downloads,2);
  });
}
