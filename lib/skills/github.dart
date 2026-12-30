import 'dart:convert';

import 'package:cortex/chat/services/firewall.dart';
import 'package:cortex/skills/skills.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

enum SkillImportError { invalidLink, notFound, tooLarge, unavailable, rejected }

class SkillImportException implements Exception {
  const SkillImportException(this.code);
  final SkillImportError code;

  @override
  String toString() => 'SkillImportException($code)';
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

class _Repo extends _Target {
  const _Repo(this.owner, this.repo);
  final String owner, repo;
}

/// Parses GitHub links without touching the network.
class GitHubSkills {
  static const maxBytes = 64 * 1024;
  static const maxTitle = 60;
  static const maxDescription = 160;

  static final _owner = RegExp(r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$');
  static final _repo = RegExp(r'^[A-Za-z0-9_.-]{1,100}$');
  static final _segment = RegExp(r'^[A-Za-z0-9._~-]{1,100}$');
  static final _branch = RegExp(r'^[A-Za-z0-9._/-]{1,100}$');
  static final _header = RegExp(
    r'^([A-Za-z][A-Za-z0-9_-]{0,30}):\s*(.*)$',
  );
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
    if (parts.length == 2) return _Repo(owner, repo);
    final kind = parts[2];
    if ((kind != 'blob' && kind != 'tree') || parts.length < 4) {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    final branch = parts[3];
    if (!_branch.hasMatch(branch) || branch.split('/').contains('..')) {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    var path = parts.skip(4).toList();
    if (!_validPath(path)) {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    if (kind == 'blob' && !path.last.toLowerCase().endsWith('.md')) {
      throw const SkillImportException(SkillImportError.invalidLink);
    }
    if (kind == 'tree' &&
        (path.isEmpty || !path.last.toLowerCase().endsWith('.md'))) {
      path = [...path, 'SKILL.md'];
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

  /// Parses a SKILL.md document. Returns null when the text cannot be a skill.
  static Skill? parseDocument(
    String content, {
    required String source,
    required String fallbackTitle,
  }) {
    var text = content.replaceFirst('\uFEFF', '').replaceAll('\r\n', '\n');
    if (text.length > maxBytes) return null;
    String? name, description;
    var body = text.trim();
    if (body.startsWith('---\n') || body == '---') {
      final end = body.indexOf('\n---', 4);
      if (end < 0) return null;
      final header = body.substring(4, end);
      var after = end + 4;
      if (after < body.length && body[after] == '\n') after++;
      body = body.substring(after).trim();
      for (final line in header.split('\n')) {
        final match = _header.firstMatch(line.trim());
        if (match == null) continue;
        final key = match.group(1)!.toLowerCase();
        var value = match.group(2)!.trim();
        if (value.length >= 2 &&
            ((value.startsWith('"') && value.endsWith('"')) ||
                (value.startsWith("'") && value.endsWith("'")))) {
          value = value.substring(1, value.length - 1).trim();
        }
        if (key == 'name' || key == 'title') name ??= value;
        if (key == 'description') description ??= value;
      }
    }
    if (body.isEmpty || body.length > skillMaxInstruction) return null;
    final prompt = Skill.wrap(body);
    if (PromptFirewall.sanitizeCustomInstruction(prompt) != prompt) {
      return null;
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

  Future<Skill> fetch(String input) async {
    final target = GitHubSkills._parse(input);
    switch (target) {
      case _Raw(:final raw, :final canonical, :final title):
        final content = await _download(raw);
        return _parse(content, canonical, title);
      case _Repo(:final owner, :final repo):
        final branch = await _defaultBranch(owner, repo);
        final raw = Uri.https(
          'raw.githubusercontent.com',
          '/$owner/$repo/$branch/SKILL.md',
        );
        final content = await _download(raw);
        return _parse(content, raw.toString(), repo);
    }
  }

  Skill _parse(String content, String source, String title) {
    final skill = GitHubSkills.parseDocument(
      content,
      source: source,
      fallbackTitle: title,
    );
    if (skill == null) {
      throw const SkillImportException(
        SkillImportError.rejected,
      );
    }
    return skill;
  }

  Future<String> _defaultBranch(String owner, String repo) async {
    final text = await _download(
      Uri.https('api.github.com', '/repos/$owner/$repo'),
    );
    Object? json;
    try {
      json = jsonDecode(text);
    } catch (_) {
      throw const SkillImportException(SkillImportError.unavailable);
    }
    final branch = json is Map ? json['default_branch'] : null;
    if (branch is! String ||
        !RegExp(r'^[A-Za-z0-9._/-]{1,100}$').hasMatch(branch) ||
        branch.split('/').contains('..')) {
      throw const SkillImportException(SkillImportError.unavailable);
    }
    return branch;
  }

  Future<String> _download(Uri uri) async {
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
    if (status != 200) {
      throw const SkillImportException(SkillImportError.unavailable);
    }
    final content = response.data;
    if (content is! String) {
      throw const SkillImportException(SkillImportError.unavailable);
    }
    if (utf8.encode(content).length > GitHubSkills.maxBytes) {
      throw const SkillImportException(SkillImportError.tooLarge);
    }
    return content;
  }
}
