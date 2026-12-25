part of '../document_artifacts.dart';

// ---------------------------------------------------------------------------
// Rebuild-based editing for PDF/DOCX/PPTX
// ---------------------------------------------------------------------------

Future<String?> _rebuildTextDocument(
  File source,
  File output,
  List<Map<String, dynamic>> operations, {
  required String format,
}) async {
  final extracted = await DocTextExtractor().extractText(source.path);
  if (extracted == null || extracted.trim().isEmpty) {
    throw ArgumentError('Could not extract text from the source document.');
  }

  var text = extracted;
  for (final operation in operations) {
    final type = operation['type']?.toString() ?? '';
    if (type == 'replace_text') {
      text = _replaceText(text, operation);
    } else if (type == 'append_text') {
      final value = (operation['text'] ?? '').toString();
      if (value.isNotEmpty) {
        text = '$text${text.endsWith('\n') ? '' : '\n'}$value';
      }
    } else {
      throw ArgumentError('$format edit operation not supported: $type');
    }
  }

  if (format == 'pdf') {
    await _writePdf(output, {
      'title': p.basenameWithoutExtension(source.path),
      'content': text,
    });
    return 'The PDF was rebuilt from extracted text; complex original layout, forms, or positioned graphics may not be preserved.';
  }

  if (format == 'docx') {
    await _writeDocx(output, {
      'title': p.basenameWithoutExtension(source.path),
      'content': text,
    });
    return 'The DOCX was rebuilt from extracted text; complex original styling, images, headers, or positioned elements may not be preserved.';
  }

  final slideBodies = text
      .split(RegExp(r'\n\s*\n'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();
  await _writePptx(output, {
    'slides': [
      for (var i = 0; i < slideBodies.length; i++)
        {'title': 'Slide ${i + 1}', 'body': slideBodies[i]},
    ],
  });
  return 'The PPTX was rebuilt from extracted text; original theme, images, animations, and exact slide layout may not be preserved.';
}

// ---------------------------------------------------------------------------
// TXT / MD / CSV / JSON
// ---------------------------------------------------------------------------

Future<void> _editTextFile(
  File source,
  File output,
  List<Map<String, dynamic>> operations,
) async {
  var text = await source.readAsString();
  for (final operation in operations) {
    final type = operation['type']?.toString() ?? '';
    if (type == 'replace_text') {
      text = _replaceText(text, operation);
    } else if (type == 'append_text') {
      final value = (operation['text'] ?? '').toString();
      if (value.isNotEmpty) {
        text = '$text${text.endsWith('\n') ? '' : '\n'}$value';
      }
    } else {
      throw ArgumentError('Text edit operation not supported: $type');
    }
  }

  if (p.extension(source.path).toLowerCase() == '.json') {
    jsonDecode(text);
  }
  await output.writeAsString(text, flush: true);
}

String _plainDocumentText(Map<String, dynamic> args) {
  final buffer = StringBuffer();
  final title = (args['title'] ?? '').toString().trim();
  if (title.isNotEmpty) buffer.writeln('$title\n');

  final content = (args['content'] ?? '').toString();
  if (content.isNotEmpty) buffer.writeln(content);

  for (final section in _mapList(args['sections'])) {
    final heading = (section['heading'] ?? section['title'] ?? '')
        .toString()
        .trim();
    final body = (section['body'] ?? section['content'] ?? '').toString();
    if (heading.isNotEmpty) buffer.writeln('\n$heading');
    if (body.isNotEmpty) buffer.writeln(body);
  }
  return buffer.toString().trimRight();
}

String _csvText(Map<String, dynamic> args) {
  final rows = _rowList(args['rows']);
  if (rows.isEmpty) return (args['content'] ?? '').toString();
  return rows.map((row) => row.map(_csvCell).join(',')).join('\n');
}

String _csvCell(dynamic value) {
  final text = value?.toString() ?? '';
  if (text.contains(',') || text.contains('"') ||
      text.contains('\n') || text.contains('\r')) {
    return '"${text.replaceAll('"', '""')}"';
  }
  return text;
}

Map<String, dynamic> _documentJson(Map<String, dynamic> args) => {
  'title': args['title'] ?? '',
  'content': args['content'] ?? '',
  'sections': args['sections'] ?? const [],
  'tables': args['tables'] ?? const [],
};

// ---------------------------------------------------------------------------
// Helpers / OOXML constants
// ---------------------------------------------------------------------------

String _replaceText(String text, Map<String, dynamic> operation) {
  final find = (operation['find'] ?? '').toString();
  final replace = (operation['replace'] ?? '').toString();
  if (find.isEmpty || !text.contains(find)) {
    throw ArgumentError(
      'Replacement text was not found; no revised file was written.',
    );
  }
  final matches = operation['replace_all'] == false
      ? 1
      : find.allMatches(text).length;
  if (text.length + matches * (replace.length - find.length) >
      DocumentArtifactService._maxToolPayloadChars) {
    throw ArgumentError('Replacement would make the document too large.');
  }
  return operation['replace_all'] == false
      ? _replaceFirst(text, find, replace)
      : text.replaceAll(find, replace);
}

String _replaceFirst(String source, String from, String to) {
  final index = source.indexOf(from);
  if (index < 0) return source;
  return source.replaceRange(index, index + from.length, to);
}

List<String> _paragraphStrings(String text) => text
    .split(RegExp(r'\n\s*\n'))
    .map((part) => part.trim())
    .where((part) => part.isNotEmpty)
    .toList();

List<Map<String, dynamic>> _mapList(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

List<dynamic> _dynamicList(dynamic value) {
  if (value is List) return List<dynamic>.from(value);
  return const [];
}

List<List<dynamic>> _rowList(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<List>()
      .map((row) => List<dynamic>.from(row))
      .toList();
}
