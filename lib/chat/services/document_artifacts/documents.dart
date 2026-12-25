part of '../document_artifacts.dart';

// ---------------------------------------------------------------------------
// PDF
// ---------------------------------------------------------------------------

Future<void> _writePdf(File output, Map<String, dynamic> args) async {
  final document = pw.Document();

  pw.Font? regular;
  pw.Font? bold;
  try {
    regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/inter/Inter-Regular.ttf'),
    );
    bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/inter/Inter-Bold.ttf'),
    );
  } catch (_) {
    // Built-in fonts remain a fallback if bundled fonts cannot be loaded.
  }

  final theme = regular == null
      ? null
      : pw.ThemeData.withFont(base: regular, bold: bold ?? regular);

  final widgets = <pw.Widget>[];
  final title = (args['title'] ?? '').toString().trim();
  if (title.isNotEmpty) {
    widgets.add(pw.Header(level: 0, child: pw.Text(title)));
  }

  final content = (args['content'] ?? '').toString();
  widgets.addAll(_pdfParagraphs(content));

  for (final section in _mapList(args['sections'])) {
    final heading = (section['heading'] ?? section['title'] ?? '')
        .toString()
        .trim();
    final body = (section['body'] ?? section['content'] ?? '').toString();
    if (heading.isNotEmpty) {
      widgets.add(pw.SizedBox(height: 8));
      widgets.add(pw.Header(level: 1, child: pw.Text(heading)));
    }
    widgets.addAll(_pdfParagraphs(body));
  }

  for (final table in _mapList(args['tables'])) {
    final headers = _dynamicList(table['headers']);
    final rows = _rowList(table['rows']);
    if (headers.isEmpty && rows.isEmpty) continue;

    final data = <List<dynamic>>[
      if (headers.isNotEmpty)
        headers.map((value) => value?.toString() ?? '').toList(),
      ...rows.map(
        (row) => row.map((value) => value?.toString() ?? '').toList(),
      ),
    ];

    widgets.add(pw.SizedBox(height: 12));
    widgets.add(
      pw.TableHelper.fromTextArray(
        data: data,
        headerCount: headers.isNotEmpty ? 1 : 0,
      ),
    );
  }

  if (widgets.isEmpty) widgets.add(pw.Text(''));

  document.addPage(
    pw.MultiPage(
      theme: theme,
      maxPages: 100,
      header: (context) {
        // MultiPage's own page-limit assertion is disabled in release builds.
        if (context.pageNumber > 100) {
          throw ArgumentError('PDF exceeds 100 pages; split the document.');
        }
        return pw.SizedBox(height: 0);
      },
      build: (_) => widgets,
    ),
  );
  await output.writeAsBytes(await document.save(), flush: true);
}

List<pw.Widget> _pdfParagraphs(String text) {
  if (text.trim().isEmpty) return const <pw.Widget>[];
  return _paragraphStrings(text)
      .map<pw.Widget>(
        (paragraph) => pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Text(paragraph),
        ),
      )
      .toList();
}

  // ---------------------------------------------------------------------------
  // DOCX
  // ---------------------------------------------------------------------------

  Future<void> _writeDocx(File output, Map<String, dynamic> args) async {
    final body = StringBuffer();
    final title = (args['title'] ?? '').toString().trim();
    if (title.isNotEmpty) {
      body.write(_wordParagraph(title, bold: true, sizeHalfPoints: 32));
    }

    for (final paragraph in _paragraphStrings(
      (args['content'] ?? '').toString(),
    )) {
      body.write(_wordParagraph(paragraph));
    }

    for (final section in _mapList(args['sections'])) {
      final heading = (section['heading'] ?? section['title'] ?? '')
          .toString()
          .trim();
      final sectionBody = (section['body'] ?? section['content'] ?? '')
          .toString();
      if (heading.isNotEmpty) {
        body.write(_wordParagraph(heading, bold: true, sizeHalfPoints: 26));
      }
      for (final paragraph in _paragraphStrings(sectionBody)) {
        body.write(_wordParagraph(paragraph));
      }
    }

    for (final table in _mapList(args['tables'])) {
      final headers = _dynamicList(table['headers']);
      final rows = _rowList(table['rows']);
      if (headers.isNotEmpty || rows.isNotEmpty) {
        body.write(_wordTable(headers, rows));
      }
    }

    final documentXml =
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    $body
    <w:sectPr>
      <w:pgSz w:w="11906" w:h="16838"/>
      <w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/>
    </w:sectPr>
  </w:body>
</w:document>''';

    final archive = Archive();
    DocumentArtifactService._addUtf8(archive, '[Content_Types].xml', DocumentArtifactService._docxContentTypes);
    DocumentArtifactService._addUtf8(archive, '_rels/.rels', DocumentArtifactService._docxRootRels);
    DocumentArtifactService._addUtf8(archive, 'word/document.xml', documentXml);
    await DocumentArtifactService._writeZip(output, archive);
  }

String _wordParagraph(
  String text, {
  bool bold = false,
  int? sizeHalfPoints,
}) {
  final runProperties = StringBuffer();
  if (bold) runProperties.write('<w:b/>');
  if (sizeHalfPoints != null) {
    runProperties.write('<w:sz w:val="$sizeHalfPoints"/>');
  }
  final rPr = runProperties.isEmpty
      ? ''
      : '<w:rPr>${runProperties.toString()}</w:rPr>';
  return '<w:p><w:r>$rPr<w:t xml:space="preserve">${DocumentArtifactService._xml(text)}</w:t></w:r></w:p>';
}

String _wordTable(List<dynamic> headers, List<List<dynamic>> rows) {
  final allRows = <List<dynamic>>[if (headers.isNotEmpty) headers, ...rows];
  final buffer = StringBuffer(
    '<w:tbl><w:tblPr><w:tblBorders>'
    '<w:top w:val="single" w:sz="4"/><w:left w:val="single" w:sz="4"/>'
    '<w:bottom w:val="single" w:sz="4"/><w:right w:val="single" w:sz="4"/>'
    '<w:insideH w:val="single" w:sz="4"/><w:insideV w:val="single" w:sz="4"/>'
    '</w:tblBorders></w:tblPr>',
  );
  for (final row in allRows) {
    buffer.write('<w:tr>');
    for (final value in row) {
      buffer.write(
        '<w:tc><w:p><w:r><w:t xml:space="preserve">'
        '${DocumentArtifactService._xml(value?.toString() ?? '')}'
        '</w:t></w:r></w:p></w:tc>',
      );
    }
    buffer.write('</w:tr>');
  }
  buffer.write('</w:tbl>');
  return buffer.toString();
}
