import 'package:cortex/security/media_vault.dart';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:cortex/network/fulcrum_http.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/rag/extractors.dart';
import 'package:uuid/uuid.dart';

import 'document_artifacts.dart';

part 'tools/definitions.dart';

/// Represents a tool that the AI can call.
class CortexTool {
  final String name;
  final String description;
  final Map<String, dynamic> parameters;
  final Future<String> Function(Map<String, dynamic> args) function;

  CortexTool({
    required this.name,
    required this.description,
    required this.parameters,
    required this.function,
  });

  Map<String, dynamic> toJson() {
    return {
      'type': 'function',
      'function': {
        'name': name,
        'description': description,
        'parameters': parameters,
      }
    };
  }
}

class _ScopedDocumentContext {
  final Map<String, dynamic> document;
  final DateTime registeredAt;

  const _ScopedDocumentContext({
    required this.document,
    required this.registeredAt,
  });
}

/// Central registry for all available tools.
class ToolRegistry {
  static final Map<String, CortexTool> _tools = {};
  static const Uuid _uuid = Uuid();

  /// Document attachments are registered by an opaque per-attachment scope.
  ///
  /// The old implementation kept one process-global `_currentDocuments` list.
  /// Two conversations generating concurrently could therefore overwrite each
  /// other's document payload and a later document-free request could inherit
  /// an older PDF. Scopes make document lookup explicit and request-safe: the
  /// model receives the scope in the attachment marker and must echo it in the
  /// document tool call.
  static final Map<String, _ScopedDocumentContext> _documentsByScope = {};
  static const Duration _documentScopeTtl = Duration(minutes: 15);

  static void register(CortexTool tool) {
    _tools[tool.name] = tool;
  }

  static CortexTool? getTool(String name) {
    return _tools[name];
  }

  static const String _executeToolUrl =
      "https://executetool-o5h7dmtija-ew.a.run.app";

  /// Returns localized tool definitions to send to the server.
  /// The same list is used by normal online models and Dynamic Chat.
  static List<Map<String, dynamic>> getLocalizedToolsJson(
      String langCode, AppLocalizations l10n) =>
      _definitionsGetLocalizedToolsJson(langCode, l10n);

  static void _pruneExpiredDocumentContexts() {
    final cutoff = DateTime.now().subtract(_documentScopeTtl);
    _documentsByScope.removeWhere(
      (_, context) => context.registeredAt.isBefore(cutoff),
    );
  }

  static void setDocumentsContext(List<Map<String, dynamic>> documents) {
    _pruneExpiredDocumentContexts();
    final now = DateTime.now();
    for (final document in documents) {
      final scope = document['scope']?.toString();
      if (scope == null || scope.isEmpty) continue;
      _documentsByScope[scope] = _ScopedDocumentContext(
        document: Map<String, dynamic>.from(document),
        registeredAt: now,
      );
    }
  }

  static void clearDocumentsContext() {
    _pruneExpiredDocumentContexts();
  }

  static String? _documentPathForScope(String scope) {
    _pruneExpiredDocumentContexts();
    return _documentsByScope[scope]?.document['path']?.toString();
  }

  static Future<Map<String, dynamic>?> _materializeScopedDocument(
      String scope) async {
    _pruneExpiredDocumentContexts();
    final scoped = _documentsByScope[scope];
    if (scoped == null) return null;

    final document = Map<String, dynamic>.from(scoped.document);
    final path = document.remove('path')?.toString();
    document.remove('scope');

    // Web attachments carry their payload embedded (there is no local file
    // system in the browser): the data is already in place, no file I/O.
    if (document['data'] is String && (document['data'] as String).isNotEmpty) {
      return document;
    }

    if (path == null || path.isEmpty) return null;

    final file = await MediaVault.open(File(path));
    if (!await file.exists()) return null;
    if (await file.length() > DocumentArtifactService.maxSourceBytes) {
      throw ArgumentError('Document exceeds the 20 MB reading limit.');
    }

    final bytes = await file.readAsBytes();
    document['data'] = base64Encode(bytes);
    return document;
  }

  static Future<String> _registerArtifact(Map<String, dynamic> artifact) async {
    final path = artifact['path']?.toString();
    final fileName = artifact['file_name']?.toString();
    final format = artifact['format']?.toString();
    if (path == null || path.isEmpty || fileName == null || format == null) {
      return jsonEncode({
        'summary': 'Document operation finished without a usable artifact.'
      });
    }

    final file = await MediaVault.open(File(path));
    if (!await file.exists()) {
      return jsonEncode({
        'summary': 'Document operation finished, but the output file is missing.'
      });
    }

    final scope = _uuid.v4();
    setDocumentsContext([
      {
        'scope': scope,
        'path': path,
        'media_type': artifact['media_type'] ?? 'application/octet-stream',
        'fileName': fileName,
        'extension': format,
        'size': await file.length(),
      }
    ]);

    final warning = artifact['warning']?.toString();
    final summary = [
      artifact['summary']?.toString() ?? 'Document ready.',
      'Document scope: $scope.',
      'The document card is available in the assistant message and can be shared or saved from there.',
      if (warning != null && warning.isNotEmpty) 'Note: $warning',
    ].join(' ');

    // SendService recognizes structured widget responses. The local file path
    // is placed only inside the rendered widget marker; SendService replaces
    // the tool result returned to the online model with [summary], so device
    // paths never leave the UI channel.
    return jsonEncode({
      'widget': 'code_execution',
      'data': {
        'artifact_path': path,
        'file_name': fileName,
        'format': format,
        'document_scope': scope,
        if (warning != null && warning.isNotEmpty) 'warning': warning,
      },
      'summary': summary,
    });
  }

  static Future<String> _createDocument(Map<String, dynamic> args) async {
    try {
      final artifact = await DocumentArtifactService.create(args);
      return await _registerArtifact(artifact);
    } catch (e) {
      return 'Document creation failed: $e';
    }
  }

  static Future<String> _editDocument(Map<String, dynamic> args) async {
    try {
      final scope = args['document_scope']?.toString();
      if (scope == null || scope.isEmpty) {
        return 'Document edit failed: missing document_scope.';
      }
      final path = _documentPathForScope(scope);
      if (path == null || path.isEmpty) {
        return 'Document edit failed: source document is unavailable or its scope expired.';
      }

      final artifact = await DocumentArtifactService.edit(
        args,
        sourcePath: path,
      );
      return await _registerArtifact(artifact);
    } catch (e) {
      return 'Document edit failed: $e';
    }
  }

  static Future<String> _executeOnServer(
      String name, Map<String, dynamic> args) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return "Error: User not authenticated.";
      final requestUserId = user.uid;

      final Map<String, dynamic> forwardedArgs = Map.from(args);
      final Map<String, dynamic> requestData = {
        'name': name,
        'args': forwardedArgs,
      };

      if (name == 'read_document') {
        final scope = forwardedArgs.remove('document_scope')?.toString();
        if (scope == null || scope.isEmpty) {
          return "Error: Missing document_scope for read_document.";
        }

        final document = await _materializeScopedDocument(scope);
        if (document == null) {
          return "Error: Document is unavailable or its scope has expired.";
        }

        forwardedArgs['document_index'] = 0;
        requestData['documents'] = [document];
      }

      final token = await user.getIdToken();
      if (FirebaseAuth.instance.currentUser?.uid != requestUserId) {
        return "Error: User session changed while executing tool.";
      }

      final dio = createFulcrumHttp();
      final response = await dio.post(
        _executeToolUrl,
        data: requestData,
        options: Options(sendTimeout: const Duration(seconds: 12), receiveTimeout: const Duration(seconds: 22), headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        }),
      );

      if (response.statusCode == 200) {
        final data = response.data;
        if (data is Map || data is List) {
          return jsonEncode(data);
        }
        return data.toString();
      } else {
        return "Error executing tool: ${response.statusCode}";
      }
    } catch (_) {
      return "Server execution failed.";
    }
  }

  /// Resolve only a scope registered by the current attachment pipeline.
  /// A tool error string must never be treated as file contents.
  static Future<String?> documentExcerpt(String scope) async {
    final args = <String, dynamic>{'document_scope': scope};
    try {
      final raw = await _executeOnServer('read_document', args)
          .timeout(const Duration(seconds: 24));
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded['success'] == true && decoded['content'] is String) {
        final text = (decoded['content'] as String).trim();
        if (text.isNotEmpty) return text;
      }
    } catch (_) {
      // A local extractor can still read supported documents.
    }
    final path = _documentPathForScope(scope);
    if (path == null || path.isEmpty) return null;
    try {
      final file = await MediaVault.open(File(path));
      if (await file.length() > DocumentArtifactService.maxSourceBytes) return null;
      return await DocTextExtractor().extractText(file.path)
          .timeout(const Duration(seconds: 12));
    } catch (_) {
      return null;
    }
  }

  static Future<String> _readDocument(Map<String, dynamic> args) async {
    final scope = args['document_scope']?.toString();
    if (scope == null || scope.isEmpty) {
      return 'Error: Missing document_scope for read_document.';
    }

    _pruneExpiredDocumentContexts();
    final scoped = _documentsByScope[scope];
    if (scoped == null) {
      return 'Error: Document is unavailable or its scope has expired.';
    }

    final path = scoped.document['path']?.toString();
    final extension = scoped.document['extension']?.toString().toLowerCase();
    if (path == null || path.isEmpty || extension == null) {
      return 'Error: Document information is incomplete.';
    }

    final file = await MediaVault.open(File(path));
    if (!await file.exists()) {
      return 'Error: The attached document is no longer available on this device.';
    }
    if (await file.length() > DocumentArtifactService.maxSourceBytes) {
      return 'Error: The document exceeds the 20 MB reading limit.';
    }

    if (DocTextExtractor.supportsOnDevice(extension) ||
        DocTextExtractor.textExtensions.contains(extension)) {
      try {
        final text = await DocTextExtractor().extractText(file.path);
        if (text == null || text.trim().isEmpty) {
          return 'The document could not be read. Scanned PDFs may need OCR, '
              'which is not available in the app yet.';
        }
        const maxCharacters = 60000;
        final excerpt = text.length > maxCharacters
            ? '${text.substring(0, maxCharacters)}\n[Document text truncated.]'
            : text;
        final fileName = scoped.document['fileName']?.toString() ?? 'document';
        return 'Document: $fileName\n$excerpt';
      } catch (e) {
        return 'The document could not be read on this device: $e';
      }
    }

    return _executeOnServer('read_document', args);
  }

  static void initialize() {
    register(CortexTool(
      name: 'read_document',
      description: 'Read document content.',
      parameters: {},
      function: _readDocument,
    ));

    register(CortexTool(
      name: 'create_document',
      description: 'Create a document file.',
      parameters: {},
      function: _createDocument,
    ));

    register(CortexTool(
      name: 'edit_document',
      description: 'Edit a scoped document file.',
      parameters: {},
      function: _editDocument,
    ));

    register(CortexTool(
      name: 'get_stock_price',
      description: 'Get stock/crypto price.',
      parameters: {},
      function: (args) => _executeOnServer('get_stock_price', args),
    ));

    register(CortexTool(
      name: 'get_weather',
      description: 'Get weather.',
      parameters: {},
      function: (args) => _executeOnServer('get_weather', args),
    ));

    register(CortexTool(
      name: 'run_python_code',
      description: 'Run python code.',
      parameters: {},
      function: (args) => _executeOnServer('run_python_code', args),
    ));

    register(CortexTool(
      name: 'calculate',
      description: 'Calculate expression.',
      parameters: {},
      function: (args) => _executeOnServer('calculate', args),
    ));

    register(CortexTool(
      name: 'render_chart',
      description: 'Render chart.',
      parameters: {},
      function: (args) => _executeOnServer('render_chart', args),
    ));
  }
}
