import 'package:cortex/security/media_vault.dart';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as excel;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:cortex/rag/extractors.dart';

part 'document_artifacts/documents.dart';
part 'document_artifacts/spreadsheets.dart';
part 'document_artifacts/slides.dart';
part 'document_artifacts/text.dart';

/// Deterministic on-device file engine used by the chat tools.
///
/// The model decides WHAT should be created or changed. Cortex owns the file
/// format work so online models and Dynamic Chat never need to emit binary
/// files or understand OOXML/PDF internals.
class DocumentArtifactService {
  static const int _maxToolPayloadChars = 750000;
  static const int maxSourceBytes = 20 * 1024 * 1024;

  static const Set<String> supportedCreateFormats = {
    'pdf',
    'docx',
    'xlsx',
    'pptx',
    'txt',
    'md',
    'csv',
    'json',
  };

  static const Set<String> supportedEditFormats = {
    'pdf',
    'docx',
    'xlsx',
    'pptx',
    'txt',
    'md',
    'csv',
    'json',
  };

  static Future<Map<String, dynamic>> create(Map<String, dynamic> args) async {
    _guardToolPayload(args);
    final account = MediaVault.owner;

    final format = (args['format'] ?? 'pdf').toString().toLowerCase().trim();
    if (!supportedCreateFormats.contains(format)) {
      throw ArgumentError('Unsupported document format: $format');
    }

    final output = await _outputFile(
      requestedName: args['file_name']?.toString(),
      extension: format,
      fallbackBase: 'cortex_document',
    );

    switch (format) {
      case 'pdf':
        await _writePdf(output, args);
        break;
      case 'docx':
        await _writeDocx(output, args);
        break;
      case 'xlsx':
        await _writeXlsx(output, args);
        break;
      case 'pptx':
        await _writePptx(output, args);
        break;
      case 'txt':
      case 'md':
        await output.writeAsString(_plainDocumentText(args), flush: true);
        break;
      case 'csv':
        await output.writeAsString(_csvText(args), flush: true);
        break;
      case 'json':
        await output.writeAsString(
          const JsonEncoder.withIndent('  ')
              .convert(args['data'] ?? _documentJson(args)),
          flush: true,
        );
        break;
    }

    await MediaVault.sealArtifact(output, account);
    return _artifactMetadata(
      output,
      format: format,
      summary: 'Created ${p.basename(output.path)}.',
    );
  }

  /// Produces a revised copy. The user's original file is never overwritten.
  static Future<Map<String, dynamic>> edit(
    Map<String, dynamic> args, {
    required String sourcePath,
  }) async {
    _guardToolPayload(args);
    final account = MediaVault.owner;

    final source = await MediaVault.open(File(sourcePath), expected: account);
    if (!await source.exists()) {
      throw ArgumentError('The source document no longer exists.');
    }
    if (await source.length() > maxSourceBytes) {
      throw ArgumentError('Source document exceeds the 20 MB editing limit.');
    }

    final extension = p
        .extension(source.path)
        .replaceFirst('.', '')
        .toLowerCase();
    if (!supportedEditFormats.contains(extension)) {
      throw ArgumentError('Editing .$extension files is not supported.');
    }

    final operations = _mapList(args['operations']);
    if (operations.isEmpty) {
      throw ArgumentError('edit_document requires at least one operation.');
    }

    final output = await _outputFile(
      requestedName: args['file_name']?.toString(),
      extension: extension,
      fallbackBase: '${p.basenameWithoutExtension(source.path)}_edited',
    );

    String? warning;
    switch (extension) {
      case 'xlsx':
        await _editXlsx(source, output, operations);
        break;
      case 'pdf':
        warning = await _rebuildTextDocument(
          source,
          output,
          operations,
          format: 'pdf',
        );
        break;
      case 'docx':
        warning = await _rebuildTextDocument(
          source,
          output,
          operations,
          format: 'docx',
        );
        break;
      case 'pptx':
        warning = await _rebuildTextDocument(
          source,
          output,
          operations,
          format: 'pptx',
        );
        break;
      case 'txt':
      case 'md':
      case 'csv':
      case 'json':
        await _editTextFile(source, output, operations);
        break;
    }

    await MediaVault.sealArtifact(output, account);
    return _artifactMetadata(
      output,
      format: extension,
      summary:
          'Edited ${p.basename(source.path)} and created ${p.basename(output.path)}.',
      warning: warning,
    );
  }

  static void _guardToolPayload(Map<String, dynamic> args) {
    final encoded = jsonEncode(args);
    if (encoded.length > _maxToolPayloadChars) {
      throw ArgumentError('Document tool payload is too large.');
    }
  }

  static Future<File> _outputFile({
    required String? requestedName,
    required String extension,
    required String fallbackBase,
  }) async {
    final root = await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(root.path, 'Cortex', 'Documents'));
    await directory.create(recursive: true);

    final raw = (requestedName ?? '').trim();
    var baseName = raw.isEmpty
        ? '${fallbackBase}_${DateTime.now().millisecondsSinceEpoch}'
        : p.basename(raw);

    // Hyphen is deliberately last in the character class so the RegExp is
    // valid on every Dart target. This also prevents model-controlled paths.
    baseName = baseName.replaceAll(RegExp(r'[^A-Za-z0-9._() -]'), '_');
    if (baseName.isEmpty || baseName == '.' || baseName == '..') {
      baseName = '${fallbackBase}_${DateTime.now().millisecondsSinceEpoch}';
    }

    final wantedExtension = '.$extension';
    if (!baseName.toLowerCase().endsWith(wantedExtension)) {
      baseName = '${p.basenameWithoutExtension(baseName)}$wantedExtension';
    }

    // Atomically allocate a private directory, including concurrent calls with
    // identical names. An exists-then-write check could overwrite another result.
    if (baseName.length > 120) {
      baseName =
          '${p.basenameWithoutExtension(baseName).substring(0, 100)}$wantedExtension';
    }
    final uniqueDirectory = await directory.createTemp('artifact_');
    return File(p.join(uniqueDirectory.path, baseName));
  }

  /// Model-authored widget markers are untrusted. Never share arbitrary app
  /// files (databases, preferences, credentials) via an artifact_path marker.
  static Future<File> resolveShareableArtifact(String path) async {
    final root = await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(root.path, 'Cortex', 'Documents'));
    final canonicalRoot = await directory.resolveSymbolicLinks();
    final file = File(path);
    final canonicalPath = await file.resolveSymbolicLinks();
    if (!p.isWithin(canonicalRoot, canonicalPath) ||
        !supportedCreateFormats.contains(
          p.extension(canonicalPath).substring(1).toLowerCase(),
        )) {
      throw ArgumentError('Not a Cortex document artifact.');
    }
    return MediaVault.open(File(canonicalPath));
  }

  static Map<String, dynamic> _artifactMetadata(
    File file, {
    required String format,
    required String summary,
    String? warning,
  }) {
    return {
      'path': file.path,
      'file_name': p.basename(file.path),
      'format': format,
      'media_type': _mediaTypeFor(format),
      'summary': summary,
      if (warning != null && warning.isNotEmpty) 'warning': warning,
    };
  }

  static String _mediaTypeFor(String extension) {
    return switch (extension) {
      'pdf' => 'application/pdf',
      'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'csv' => 'text/csv',
      'json' => 'application/json',
      'md' => 'text/markdown',
      _ => 'text/plain',
    };
  }

  static String _xml(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static void _addUtf8(Archive archive, String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  static Future<void> _writeZip(File output, Archive archive) async {
    final bytes = ZipEncoder().encode(archive);
    if (bytes == null) throw StateError('ZIP encoder returned no bytes.');
    await output.writeAsBytes(bytes, flush: true);
  }

  static const String _docxContentTypes =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>''';

  static const String _docxRootRels =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>''';

  static const String _pptxRootRels =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
</Relationships>''';

  static String _pptxContentTypes(int slideCount) =>
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
  <Override PartName="/ppt/slideMasters/slideMaster1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/>
  <Override PartName="/ppt/slideLayouts/slideLayout1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/>
  <Override PartName="/ppt/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>
  ${List.generate(slideCount, (i) => '<Override PartName="/ppt/slides/slide${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>').join()}
</Types>''';

  static String _pptxPresentation(int slideCount) =>
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst>
  <p:sldIdLst>${List.generate(slideCount, (i) => '<p:sldId id="${256 + i}" r:id="rId${i + 2}"/>').join()}</p:sldIdLst>
  <p:sldSz cx="12192000" cy="6858000" type="screen16x9"/>
  <p:notesSz cx="6858000" cy="9144000"/>
</p:presentation>''';

  static String _pptxPresentationRels(int slideCount) =>
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="slideMasters/slideMaster1.xml"/>
  ${List.generate(slideCount, (i) => '<Relationship Id="rId${i + 2}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide${i + 1}.xml"/>').join()}
</Relationships>''';

  static const String _pptxSlideRels =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>
</Relationships>''';

  static const String _pptxSlideLayoutRels =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="../slideMasters/slideMaster1.xml"/>
</Relationships>''';

  static const String _pptxSlideMasterRels =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="../theme/theme1.xml"/>
</Relationships>''';

  static const String _pptxSlideLayout =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sldLayout xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" type="blank" preserve="1">
  <p:cSld name="Blank"><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr></p:spTree></p:cSld>
  <p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>
</p:sldLayout>''';

  static const String _pptxSlideMaster =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sldMaster xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:cSld name="Master"><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr></p:spTree></p:cSld>
  <p:clrMap accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" bg1="lt1" bg2="lt2" folHlink="folHlink" hlink="hlink" tx1="dk1" tx2="dk2"/>
  <p:sldLayoutIdLst><p:sldLayoutId id="1" r:id="rId1"/></p:sldLayoutIdLst>
  <p:txStyles><p:titleStyle/><p:bodyStyle/><p:otherStyle/></p:txStyles>
</p:sldMaster>''';

  static const String _pptxTheme =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="Cortex">
  <a:themeElements>
    <a:clrScheme name="Cortex"><a:dk1><a:sysClr val="windowText" lastClr="000000"/></a:dk1><a:lt1><a:sysClr val="window" lastClr="FFFFFF"/></a:lt1><a:dk2><a:srgbClr val="1F1F1F"/></a:dk2><a:lt2><a:srgbClr val="F2F2F2"/></a:lt2><a:accent1><a:srgbClr val="4F46E5"/></a:accent1><a:accent2><a:srgbClr val="06B6D4"/></a:accent2><a:accent3><a:srgbClr val="10B981"/></a:accent3><a:accent4><a:srgbClr val="F59E0B"/></a:accent4><a:accent5><a:srgbClr val="EF4444"/></a:accent5><a:accent6><a:srgbClr val="8B5CF6"/></a:accent6><a:hlink><a:srgbClr val="0563C1"/></a:hlink><a:folHlink><a:srgbClr val="954F72"/></a:folHlink></a:clrScheme>
    <a:fontScheme name="Cortex"><a:majorFont><a:latin typeface="Arial"/><a:ea typeface=""/><a:cs typeface=""/></a:majorFont><a:minorFont><a:latin typeface="Arial"/><a:ea typeface=""/><a:cs typeface=""/></a:minorFont></a:fontScheme>
    <a:fmtScheme name="Cortex"><a:fillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:fillStyleLst><a:lnStyleLst><a:ln w="9525"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:prstDash val="solid"/></a:ln></a:lnStyleLst><a:effectStyleLst><a:effectStyle><a:effectLst/></a:effectStyle></a:effectStyleLst><a:bgFillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:bgFillStyleLst></a:fmtScheme>
  </a:themeElements>
</a:theme>''';
}

extension _FirstOrNullExtension<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}
