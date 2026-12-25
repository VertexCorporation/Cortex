part of '../document_artifacts.dart';

// ---------------------------------------------------------------------------
// PPTX
// ---------------------------------------------------------------------------

Future<void> _writePptx(File output, Map<String, dynamic> args) async {
  final slides = _mapList(args['slides']);
  final normalized = slides.isEmpty
      ? <Map<String, dynamic>>[
          {'title': args['title'] ?? '', 'body': args['content'] ?? ''},
        ]
      : slides;

  final archive = Archive();
  DocumentArtifactService._addUtf8(
    archive,
    '[Content_Types].xml',
    DocumentArtifactService._pptxContentTypes(normalized.length),
  );
  DocumentArtifactService._addUtf8(archive, '_rels/.rels', DocumentArtifactService._pptxRootRels);
  DocumentArtifactService._addUtf8(
    archive,
    'ppt/presentation.xml',
    DocumentArtifactService._pptxPresentation(normalized.length),
  );
  DocumentArtifactService._addUtf8(
    archive,
    'ppt/_rels/presentation.xml.rels',
    DocumentArtifactService._pptxPresentationRels(normalized.length),
  );
  DocumentArtifactService._addUtf8(archive, 'ppt/slideMasters/slideMaster1.xml', DocumentArtifactService._pptxSlideMaster);
  DocumentArtifactService._addUtf8(
    archive,
    'ppt/slideMasters/_rels/slideMaster1.xml.rels',
    DocumentArtifactService._pptxSlideMasterRels,
  );
  DocumentArtifactService._addUtf8(archive, 'ppt/slideLayouts/slideLayout1.xml', DocumentArtifactService._pptxSlideLayout);
  DocumentArtifactService._addUtf8(
    archive,
    'ppt/slideLayouts/_rels/slideLayout1.xml.rels',
    DocumentArtifactService._pptxSlideLayoutRels,
  );
  DocumentArtifactService._addUtf8(archive, 'ppt/theme/theme1.xml', DocumentArtifactService._pptxTheme);

  for (var i = 0; i < normalized.length; i++) {
    final spec = normalized[i];
    final title = (spec['title'] ?? '').toString();
    final body = (spec['body'] ?? spec['content'] ?? '').toString();
    final bullets = _dynamicList(spec['bullets'])
        .map((value) => value?.toString() ?? '')
        .where((value) => value.trim().isNotEmpty)
        .map((value) => '• $value')
        .toList();
    final combinedBody = [
      if (body.trim().isNotEmpty) body.trim(),
      ...bullets,
    ].join('\n');

    DocumentArtifactService._addUtf8(
      archive,
      'ppt/slides/slide${i + 1}.xml',
      _pptxSlide(title, combinedBody),
    );
    DocumentArtifactService._addUtf8(
      archive,
      'ppt/slides/_rels/slide${i + 1}.xml.rels',
      DocumentArtifactService._pptxSlideRels,
    );
  }

  await DocumentArtifactService._writeZip(output, archive);
}

  String _pptxSlide(String title, String body) =>
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:cSld><p:spTree>
    <p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>
    <p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>
    ${_pptxTextBox(2, 'Title', title, 800000, 500000, 10500000, 1200000, 2800, true)}
    ${_pptxTextBox(3, 'Body', body, 800000, 1900000, 10500000, 4000000, 1800, false)}
  </p:spTree></p:cSld>
  <p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>
</p:sld>''';

  String _pptxTextBox(
    int id,
    String name,
    String text,
    int x,
    int y,
    int cx,
    int cy,
    int fontSize,
    bool bold,
  ) {
    final paragraphs = text.split('\n').map((line) {
      return '<a:p><a:r><a:rPr lang="en-US" sz="$fontSize" b="${bold ? 1 : 0}"/>'
          '<a:t>${DocumentArtifactService._xml(line)}</a:t></a:r>'
          '<a:endParaRPr lang="en-US" sz="$fontSize"/></a:p>';
    }).join();

    return '''<p:sp>
      <p:nvSpPr><p:cNvPr id="$id" name="$name"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>
      <p:spPr><a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$cx" cy="$cy"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom><a:noFill/><a:ln><a:noFill/></a:ln></p:spPr>
      <p:txBody><a:bodyPr wrap="square"/><a:lstStyle/>$paragraphs</p:txBody>
    </p:sp>''';
  }
