import 'package:cortex/network/fulcrum_http.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef Json = Map<String, dynamic>;

class Toolkit {
  final String slug, name, description, permission;
  final String? logo, account;
  final bool connected;
  final int count;
  const Toolkit(
    this.slug,
    this.name, {
    this.description = '',
    this.permission = 'ask',
    this.logo,
    this.account,
    this.connected = false,
    this.count = 0,
  });
  factory Toolkit.parse(Json item) {
    final slug = item['slug'] as String;
    final logo = Uri.tryParse(item['logo'] as String? ?? '');
    return Toolkit(
      slug,
      item['name'] as String? ?? slug,
      description: item['description'] as String? ?? '',
      logo: logo?.scheme == 'https' && logo!.host.isNotEmpty
          ? logo.toString()
          : null,
      count: (item['toolsCount'] as num?)?.toInt() ?? 0,
      connected: item['connected'] == true,
      account: item['connectedAccountId'] as String?,
      permission: item['permission'] as String? ?? 'ask',
    );
  }
}

// Small, explicitly read-only preview from docs.composio.dev/toolkits.
// Never use this to determine which services are enabled or connected.
const preview = [
  Toolkit('gmail', 'Gmail'),
  Toolkit('github', 'GitHub'),
  Toolkit('googlecalendar', 'Google Calendar'),
  Toolkit('notion', 'Notion'),
  Toolkit('googlesheets', 'Google Sheets'),
  Toolkit('slack', 'Slack'),
  Toolkit('outlook', 'Outlook'),
  Toolkit('googledrive', 'Google Drive'),
  Toolkit('googledocs', 'Google Docs'),
  Toolkit('linear', 'Linear'),
  Toolkit('airtable', 'Airtable'),
  Toolkit('jira', 'Jira'),
  Toolkit('youtube', 'YouTube'),
  Toolkit('googletasks', 'Google Tasks'),
  Toolkit('discord', 'Discord'),
  Toolkit('figma', 'Figma'),
  Toolkit('asana', 'Asana'),
  Toolkit('trello', 'Trello'),
  Toolkit('googlemeet', 'Google Meet'),
  Toolkit('dropbox', 'Dropbox'),
  Toolkit('zoom', 'Zoom'),
  Toolkit('canva', 'Canva'),
  Toolkit('spotify', 'Spotify'),
];

typedef PageResult = ({List<Toolkit> items, String? next});

abstract interface class Catalog {
  Future<PageResult> list(String language, String query, String? cursor);
  Future<Uri> connect(String slug);
  Future<void> disconnect(String account);
  Future<void> permission(String slug, String mode);
}

bool isConnectLink(Uri url) =>
    url.scheme == 'https' &&
    url.userInfo.isEmpty &&
    url.port == 443 &&
    (url.host == 'composio.dev' || url.host.endsWith('.composio.dev'));

class FulcrumCatalog implements Catalog {
  final String uid;
  final Dio _client = configureFulcrumHttp(
    Dio(
      BaseOptions(
        baseUrl: 'https://europe-west1-vertex-ai-1618.cloudfunctions.net/',
        followRedirects: false,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 32),
      ),
    ),
  );
  FulcrumCatalog(this.uid);
  void close() => _client.close(force: true);
  Future<Json> _call(String endpoint, {Json? query, Json? body}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || user.uid != uid)
      throw StateError('Session changed');
    final token = await user.getIdToken().timeout(const Duration(seconds: 12));
    if (token == null ||
        token.isEmpty ||
        FirebaseAuth.instance.currentUser?.uid != uid)
      throw StateError('Session expired');
    final response = await _client.request<Json>(
      endpoint,
      queryParameters: query,
      data: body,
      options: Options(
        method: body == null ? 'GET' : 'POST',
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
    if (FirebaseAuth.instance.currentUser?.uid != uid ||
        response.data == null ||
        response.data!['error'] != null ||
        response.data!['success'] == false)
      throw StateError('Integration failed');
    return response.data!;
  }

  @override
  Future<PageResult> list(String language, String query, String? cursor) async {
    final data = await _call(
      'getIntegrations',
      query: {
        'lang': language,
        'limit': 100,
        if (query.isNotEmpty) 'search': query,
        if (cursor != null) 'cursor': cursor,
      },
    );
    final next = data['nextCursor'] as String?;
    return (
      items: (data['items'] as List)
          .whereType<Json>()
          .map(Toolkit.parse)
          .where((t) => t.slug.isNotEmpty)
          .toList(),
      next: next == '' ? null : next,
    );
  }

  @override
  Future<Uri> connect(String slug) async {
    final data = await _call(
      'startIntegrationConnection',
      body: {'toolkitSlug': slug},
    );
    final url = Uri.parse(data['redirectUrl'] as String);
    if (!isConnectLink(url))
      throw FormatException('Invalid authorization link');
    return url;
  }

  @override
  Future<void> disconnect(String account) async {
    await _call('disconnectIntegration', body: {'connectedAccountId': account});
  }

  @override
  Future<void> permission(String slug, String mode) async {
    await _call(
      'setIntegrationPermission',
      body: {'toolkitSlug': slug, 'permission': mode},
    );
  }
}
