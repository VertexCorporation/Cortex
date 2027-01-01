import 'package:cortex/chat/screen/widgets/bottom/input/input.dart';
import 'package:cortex/chat/services/background.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each expanded prompt contains the compact anchor', () async {
    for (final locale in AppLocalizations.supportedLocales) {
      final labels = await AppLocalizations.delegate.load(locale);
      expect(labels.messageHintShort, isNotEmpty);
      expect(labels.messageHint.toLowerCase(),
          contains(labels.messageHintShort.toLowerCase()), reason: '$locale');
    }
  });

  test('composer widens on activation across phone and tablet sizes', () {
    for (final width in [320.0, 360.0, 390.0, 430.0, 800.0]) {
      expect(composerCapsuleInset(width, expanded: true),
          lessThan(composerCapsuleInset(width, expanded: false)));
    }
  });

  test('response attribution is isolated by chat and cleared on retry', () {
    final tasks = BackgroundTaskService();
    addTearDown(tasks.dispose);
    tasks.setResponseModel('one', 'provider/a');
    tasks.setResponseModel('two', 'provider/b');
    tasks.resetBuffer('one');
    expect(tasks.responseModel('one'), isNull);
    expect(tasks.responseModel('two'), 'provider/b');
    tasks.markComplete('two');
    expect(tasks.responseModel('two'), isNull);
  });
}
