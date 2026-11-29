import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/screen/widgets/tiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows a single image in the normal user message layout', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Tiles.buildNormalUserContent(
              context: context,
              message: Message(
                text: 'What is in this photo?',
                isUserMessage: true,
                attachmentPaths: ['/missing/photo.heif'],
              ),
              index: 0,
              screenWidth: 400,
              screenHeight: 800,
              onEdit: () {},
            ),
          ),
        ),
      ),
    );

    // Allow the file-image stream to resolve into the existing error fallback.
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('What is in this photo?'), findsOneWidget);
  });

  testWidgets('keeps non-image attachments visible without message text', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Tiles.buildNormalUserContent(
              context: context,
              message: Message(
                text: '',
                isUserMessage: true,
                attachmentPaths: ['/attachments/notes.pdf'],
              ),
              index: 0,
              screenWidth: 400,
              screenHeight: 800,
              onEdit: () {},
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.picture_as_pdf_rounded), findsOneWidget);
  });
}
