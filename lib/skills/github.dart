import 'dart:convert';

import 'package:cortex/chat/services/firewall.dart';
import 'package:cortex/skills/skills.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

enum SkillImportError {
  invalidLink,
  notFound,

  /// The file has no instructions, or its front matter never ends.
  empty,

  /// The file is over [GitHubSkills.maxBytes].
  tooLarge,

  /// The instructions are over [skillMaxInstruction].
  tooLong,

  /// The prompt firewall would withhold the instructions from every message.
  blocked,

  /// GitHub limits how often its API answers without an account.
  busy,
  unavailable,
}

class SkillImportException implements Exception {
  const SkillImportException(this.code);
  final SkillImportError code;

  @override
  String toString() => 'SkillImportException($code)';
}

/// The link holds several skills, so the user has to pick one of [skills].
class SkillChoice implements Exception {
  const SkillChoice(this.skills);
  final List<SkillLink> skills;
}

/// A SKILL.md found in a repository. [url] can be passed to
/// [SkillImporter.fetch].
class SkillLink {
  const SkillLink(this.url, this.title, this.folder);
  final String url, title, folder;
}

sealed class _Target {
  const _Target();
}

class _Raw extends _Target {
  const _Raw(this.raw, this.canonical, this.title);
  final Uri raw;
  final String canonical;
  final String title;
}

/// A repository, or one of its folders. A null [branch] is the default one.
class _Folder extends _Target {
  const _Folder(this.owner, this.repo, [this.branch, this.path = const []]);
  final String owner, repo;
  final String? branch;
  final List<String> path;
}

/// Parses GitHub links without touching the network.
class GitHubSkills {
  static const maxBytes = 64 * 1024;
  static const maxListingBytes = 8 * 1024 * 1024;
  static const maxTitle = 60;
  static const maxDescription = 160;

  static final _owner = RegExp(r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$');
  static final _repo = RegExp(r'^[A-Za-z0-9_.-]{1,100}$');
  static final _segment = RegExp(r'^[A-Za-z0-9._~-]{1,100}$');
  static final _branch = RegExp(r'^[A-Za-z0-9._/-]{1,100}$');
  static final _header = RegExp(
    r'^([A-Za-z][A-Za-z0-9_-]{0,30}):\s*(.*)$',
  );
  /// Marks a value written on the indented lines below its key.
  static final _block = RegExp(r'^[>|][+-]?[1-9]?[+-]?(\s+#.*)?$');
  static final _heading = RegExp(r'^#\s+(.+)$', multiLine: true);

  static _Target _parse(String input) {
    final text = input.trim();
    Uri uri;
    try {
      uri = Uri.parse(text);
    } catch (_) {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.port != 443) {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    final host = uri.host.toLowerCase();
    final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (host == 'raw.githubusercontent.com') {
      if (parts.length < 4) {
        throw const SkillImportException(SkillImportError.invalidLink);
      }
      final owner = parts[0];
      final repo = parts[1];
      final path = parts.skip(2).toList();
      if (!_owner.hasMatch(owner) ||
          !_repo.hasMatch(repo) ||
          !_validPath(path) ||
          !path.last.toLowerCase().endsWith('.md')) {
        throw const SkillImportException(SkillImportError.invalidLink);
      }
      final raw = Uri(
        scheme: 'https',
        host: host,
        path: '/${[owner, repo, ...path].join('/')}',
      );
      return _Raw(raw, raw.toString(), _titleFromPath(path, repo));
    }
    if (host != 'github.com' && host != 'www.github.com') {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    if (parts.length < 2) {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    final owner = parts[0];
    final repo = parts[1].endsWith('.git')
        ? parts[1].substring(0, parts[1].length - 4)
        : parts[1];
    if (!_owner.hasMatch(owner) || !_repo.hasMatch(repo)) {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    if (parts.length == 2) return _Folder(owner, repo);
    final kind = parts[2];
    if ((kind != 'blob' && kind != 'tree') || parts.length < 4) {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    final branch = parts[3];
    if (!_branch.hasMatch(branch) || branch.split('/').contains('..')) {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    final path = parts.skip(4).toList();
    if (!_validPath(path)) {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    if (path.isEmpty || !path.last.toLowerCase().endsWith('.md')) {
      if (kind == 'tree') return _Folder(owner, repo, branch, path);
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    final raw = Uri(
      scheme: 'https',
      host: 'raw.githubusercontent.com',
      path: '/${[owner, repo, branch, ...path].join('/')}',
    );
    return _Raw(raw, raw.toString(), _titleFromPath(path, repo));
  }

  static bool _validPath(List<String> path) => path.every(
    (s) => _segment.hasMatch(s) && s != '.' && s != '..',
  );

  static String _titleFromPath(List<String> path, String repo) {
    final last = path.last.replaceFirst(RegExp(r'\.md$', caseSensitive: false), '');
    return last.toLowerCase() == 'skill' || last.isEmpty ? repo : last;
  }

  /// Finds the skills in GitHub's file list [json], limited to [path].
  static List<SkillLink> parseListing(
    Object? json, {
    required String owner,
    required String repo,
    required String branch,
    List<String> path = const [],
  }) {
    final files = json is Map ? json['tree'] : null;
    if (files is! List) {
      throw const SkillImportException(SkillImportError.unavailable);
    }
    final prefix = path.isEmpty ? '' : '${path.join('/')}/';
    final skills = <SkillLink>[];
    for (final entry in files) {
      if (entry is! Map || entry['type'] != 'blob') continue;
      final file = entry['path'];
      if (file is! String || !file.startsWith(prefix)) continue;
      final parts = file.split('/');
      if (parts.last.toLowerCase() != 'skill.md' || !_validPath(parts)) {
        continue;
      }
      final folder = parts.sublist(0, parts.length - 1);
      skills.add(
        SkillLink(
          Uri.https(
            'raw.githubusercontent.com',
            '/$owner/$repo/$branch/$file',
          ).toString(),
          folder.lastOrNull ?? repo,
          folder.join('/'),
        ),
      );
    }
    return skills..sort((a, b) => a.folder.compareTo(b.folder));
  }

  /// Parses a SKILL.md document. Throws a [SkillImportException] that says why
  /// the text cannot be used.
  static Skill parseDocument(
    String content, {
    required String source,
    required String fallbackTitle,
  }) {
    final text = content.replaceFirst('\uFEFF', '').replaceAll('\r\n', '\n');
    if (text.length > maxBytes) {
      throw const SkillImportException(SkillImportError.tooLarge);
    }
    String? name, description;
    var body = text.trim();
    if (body.startsWith('---\n') || body == '---') {
      final end = body.indexOf('\n---', 4);
      if (end < 0) throw const SkillImportException(SkillImportError.empty);
      final header = body.substring(4, end);
      var after = end + 4;
      if (after < body.length && body[after] == '\n') after++;
      body = body.substring(after).trim();
      final fields = _fields(header);
      name = fields['name'] ?? fields['title'];
      description = fields['description'];
    }
    if (body.isEmpty) throw const SkillImportException(SkillImportError.empty);
    if (body.length > skillMaxInstruction) {
      throw const SkillImportException(SkillImportError.tooLong);
    }
    final prompt = Skill.wrap(body);
    if (PromptFirewall.sanitizeCustomInstruction(prompt) != prompt) {
      throw const SkillImportException(SkillImportError.blocked);
    }
    final title = clean(
      name ?? _heading.firstMatch(body)?.group(1) ?? fallbackTitle,
      maxTitle,
    );
    final summary = clean(
      description ?? _firstParagraph(body),
      maxDescription,
    );
    final id =
        'gh_${sha256.convert(utf8.encode(source)).toString().substring(0, 16)}';
    return Skill.imported(
      id: id,
      title: title.isEmpty ? 'Skill' : title,
      description: summary,
      instruction: body,
      source: source,
    );
  }

  /// Reads the top-level front matter fields. Published skills often hold text
  /// that strict YAML refuses, such as an unquoted colon, so this stays
  /// lenient. Indented lines continue the field above them.
  static Map<String, String> _fields(String header) {
    final fields = <String, String>{};
    String? key;
    for (final line in header.split('\n')) {
      final match = _header.firstMatch(line);
      if (match != null) {
        final found = match.group(1)!.toLowerCase();
        key = fields.containsKey(found) ? null : found;
        final value = match.group(2)!.trim();
        if (key != null) fields[key] = _block.hasMatch(value) ? '' : value;
      } else if (key != null && line.startsWith(RegExp(r'[ \t]'))) {
        fields[key] = '${fields[key]} ${line.trim()}'.trim();
      }
    }
    fields.updateAll((_, value) {
      if (value.length < 2) return value;
      final quote = value[0];
      return (quote == '"' || quote == "'") && value.endsWith(quote)
          ? value.substring(1, value.length - 1).trim()
          : value;
    });
    return fields..removeWhere((_, value) => value.isEmpty);
  }

  static String clean(String value, int max) {
    final flat = value
        .replaceAll(RegExp(r'[\p{C}]', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return flat.length <= max ? flat : flat.substring(0, max).trim();
  }

  static String _firstParagraph(String body) {
    for (final line in body.split('\n')) {
      final text = line.trim();
      if (text.isEmpty || text.startsWith('#') || text.startsWith('```')) {
        continue;
      }
      return text.replaceFirst(RegExp(r'^(?:[-*+>]|\d+[.)])\s+'), '');
    }
    return '';
  }
}

class SkillImporter {
  SkillImporter({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              sendTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 15),
            ),
          );

  final Dio _dio;

  /// Downloads the skill behind [input]. Throws a [SkillChoice] when the link
  /// holds several.
  Future<Skill> fetch(String input) async {
    switch (GitHubSkills._parse(input)) {
      case final _Raw file:
        return _read(file);
      case final _Folder folder:
        final _Folder(:owner, :repo, :path) = folder;
        final branch = folder.branch ?? await _defaultBranch(owner, repo);
        final raw = Uri.https(
          'raw.githubusercontent.com',
          '/${[owner, repo, branch, ...path, 'SKILL.md'].join('/')}',
        );
        try {
          return await _read(
            _Raw(raw, raw.toString(), path.lastOrNull ?? repo),
          );
        } on SkillImportException catch (e) {
          if (e.code != SkillImportError.notFound) rethrow;
        }
        final skills = GitHubSkills.parseListing(
          _json(
            await _download(
              Uri.https(
                'api.github.com',
                '/repos/$owner/$repo/git/trees/$branch',
                {'recursive': '1'},
              ),
              GitHubSkills.maxListingBytes,
            ),
          ),
          owner: owner,
          repo: repo,
          branch: branch,
          path: path,
        );
        if (skills.isEmpty) {
          throw const SkillImportException(SkillImportError.notFound);
        }
        if (skills.length > 1) throw SkillChoice(skills);
        final only = skills.single;
        return _read(_Raw(Uri.parse(only.url), only.url, only.title));
    }
  }

  Future<Skill> _read(_Raw file) async => GitHubSkills.parseDocument(
    await _download(file.raw),
    source: file.canonical,
    fallbackTitle: file.title,
  );

  static Object? _json(String text) {
    try {
      return jsonDecode(text);
    } catch (_) {
      throw const SkillImportException(SkillImportError.unavailable);
    }
  }

  Future<String> _defaultBranch(String owner, String repo) async {
    final json = _json(
      await _download(Uri.https('api.github.com', '/repos/$owner/$repo')),
    );
    final branch = json is Map ? json['default_branch'] : null;
    if (branch is! String ||
        !RegExp(r'^[A-Za-z0-9._/-]{1,100}$').hasMatch(branch) ||
        branch.split('/').contains('..')) {
      throw const SkillImportException(SkillImportError.unavailable);
    }
    return branch;
  }

  Future<String> _download(
    Uri uri, [
    int maxBytes = GitHubSkills.maxBytes,
    int redirects = 3,
  ]) async {
    Response<dynamic> response;
    try {
      response = await _dio.getUri<dynamic>(
        uri,
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: false,
          validateStatus: (_) => true,
          headers: const {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'Cortex',
          },
        ),
      );
    } on DioException {
      throw const SkillImportException(SkillImportError.unavailable);
    }
    final status = response.statusCode ?? 0;
    if (status == 404) {
      throw const SkillImportException(SkillImportError.notFound);
    }
    if (status == 429 || (status == 403 && uri.host == 'api.github.com')) {
      throw const SkillImportException(SkillImportError.busy);
    }
    // The API redirects the old name of a renamed or moved repository.
    if (const {301, 302, 307, 308}.contains(status) && redirects > 0) {
      final target = Uri.tryParse(response.headers.value('location') ?? '');
      if (target != null &&
          uri.host == 'api.github.com' &&
          target.scheme == 'https' &&
          target.host == uri.host &&
          target.port == uri.port) {
        return _download(target, maxBytes, redirects - 1);
      }
    }
    if (status != 200) {
      throw const SkillImportException(SkillImportError.unavailable);
    }
    final content = response.data;
    if (content is! String) {
      throw const SkillImportException(SkillImportError.unavailable);
    }
    if (utf8.encode(content).length > maxBytes) {
      throw const SkillImportException(SkillImportError.tooLarge);
    }
    return content;
  }
}
