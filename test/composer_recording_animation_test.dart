import 'package:cortex/fog.dart';
import 'dart:io';

import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/services/speech.dart';
import 'package:cortex/chat/services/voice.dart';
import 'package:cortex/chat/screen/widgets/bottom/input/input.dart';
import 'package:cortex/chat/screen/widgets/bottom/input/buttons.dart';
import 'package:cortex/chat/screen/widgets/bottom/panels/edit.dart';
import 'package:cortex/design.dart';
import 'package:cortex/chat/screen/widgets/wave.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/server/credits.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/server/subscription.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

part 'composer_recording_animation/dictation.dart';
part 'composer_recording_animation/editing.dart';


class _Speech extends ChangeNotifier implements SpeechService {
  @override
  bool get isListening => true;
  @override
  bool get isDeviceSupported => true;
  @override
  double get soundLevel => 0;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Voice extends ChangeNotifier implements VoiceService {
  @override
  VoiceState get state => VoiceState.idle;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Session extends ChangeNotifier implements ChatSessionProvider {
  _Session({this.localModelLoaded = false});

  final bool localModelLoaded;

  @override
  ModelEntity? get selectedModel => null;
  @override
  bool get isLocalModelLoaded => localModelLoaded;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Internet extends ChangeNotifier implements InternetProvider {
  @override
  bool get isConnected => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// True when [button]'s subtree contains an [Opacity] gate at 40% — the
/// shared "dimmed but visible" treatment used while dictation runs.
bool _isDimmed(Finder button, WidgetTester tester) => tester
    .widgetList<Opacity>(
        find.descendant(of: button, matching: find.byType(Opacity)))
    .any((gate) => gate.opacity == 0.4);

Future<void> _pumpComposer(
  WidgetTester tester, {
  required InputProvider input,
  required TextEditingController text,
  required FocusNode focus,
  bool isLimitExceeded = true,
  bool isLocalModelLoaded = false,
  Future<void> Function()? onSend,
  AppLocalizations? localizations,
}) async {
  final loc =
      localizations ?? await AppLocalizations.delegate.load(const Locale('en'));
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<InputProvider>.value(value: input),
      ChangeNotifierProvider<SpeechService>(create: (_) => _Speech()),
      ChangeNotifierProvider<VoiceService>(create: (_) => _Voice()),
      ChangeNotifierProvider<ChatSessionProvider>(
          create: (_) => _Session(localModelLoaded: isLocalModelLoaded)),
      ChangeNotifierProvider<InternetProvider>(create: (_) => _Internet()),
      // The real singleton's neutral state is "open" (full access band), so
      // the send/action gates pass without any Firestore wiring.
      Provider<CreditsManager>.value(value: CreditsManager.instance),
    ],
    child: MaterialApp(
      theme: AppColors.currentTheme == 'dark' ? ThemeData.dark() : ThemeData.light(),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: InputField(
            localizations: loc,
            isDynamicChatMode: false,
            isLimitExceeded: isLimitExceeded,
            controller: text,
            textFieldFocusNode: focus,
            onSend: onSend ?? () async {},
            onApplyEditedMessage: () async {},
            isPhotoLoading: false,
            isSending: false,
            isPremiumModel: false,
            isSubscribed: false,
            userTier: SubscriptionTier.free,
            isStorageSufficient: true,
            totalCredits: 0,
            isServerSideModel: false,
            onStop: () {},
            canHandleImage: false,
            modelMissing: false,
            onCancelEditing: () {},
          ),
        ),
      ),
    ),
  ));
}

void main() {
  for (final size in const [Size(320, 568), Size(844, 390), Size(1024, 768)]) {
    testWidgets('inline resize, back preview and cancel at $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final input = InputProvider();
      final text = TextEditingController(text: 'one\ntwo\nthree');
      final focus = FocusNode();
      addTearDown(input.dispose);
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await _pumpComposer(tester, input: input, text: text, focus: focus);
      await tester.pumpAndSettle();
      final strip = find.byKey(const ValueKey('attachment_strip_reveal'));
      if (size.width == 320) {
        input.addAttachment(File('${Directory.systemTemp.path}/draft.png'), isImage: true);
        await tester.pumpAndSettle();
      }
      final capsule = find.byKey(const ValueKey('composer_capsule'));
      final resize = find.byKey(const ValueKey('draft_resize'));
      final field = find.byKey(const ValueKey('chat_input_field'));
      final state = tester.state(field);
      final small = tester.getRect(capsule);
      await tester.tap(resize);
      await tester.pumpAndSettle();
      final large = tester.getRect(capsule);
      expect(large.top, closeTo(kToolbarHeight + 21, 2));
      expect(large.bottom, closeTo(small.bottom, 1));
      expect(large.height, greaterThan(small.height));
      expect(tester.state(field), same(state));
      if (size.width == 320) {
        final attachment = tester.getRect(strip);
        expect(attachment.height, greaterThan(0));
        expect(attachment.top, closeTo(large.top + 5, 1));
        expect(attachment.bottom, lessThanOrEqualTo(tester.getRect(field).top));
      }
      input.draftBack!.previewDraftBack(.5);
      await tester.pump();
      final preview = tester.getRect(capsule);
      expect(preview.height, greaterThan(small.height));
      expect(preview.height, lessThan(large.height));
      input.draftBack!.finishDraftBack(false);
      await tester.pumpAndSettle();
      expect(tester.getRect(capsule), large);
      expect(input.collapseDraft(), isTrue);
      await tester.pumpAndSettle();
      expect(tester.getRect(capsule), small);
      expect(input.draftBack, isNull);
      expect(text.text, 'one\ntwo\nthree');
      await tester.tap(resize);
      await tester.pumpAndSettle();
      await tester.tap(resize);
      await tester.pumpAndSettle();
      expect(tester.getRect(capsule), small);
    });
  }

  testWidgets('six lines and vertical fog track hidden text on each side', (tester) async {
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    final finder = find.byKey(const ValueKey('chat_input_field'));
    final field = tester.widget<TextField>(finder);
    expect(field.maxLines, 6);
    final scroll = field.scrollController!;
    Offset fog() {
      final root = tester.element(finder);
      var result = Offset.zero;
      root.visitAncestorElements((element) {
        if (element is RenderObjectElement && element.renderObject is RenderScrollFog) {
          result = (element.renderObject as RenderScrollFog).edgeWidths;
          return false;
        }
        return true;
      });
      return result;
    }
    text.text = List.filled(14, 'line').join('\n');
    await tester.pumpAndSettle();
    final end = scroll.position.maxScrollExtent;
    expect(end, greaterThan(0));
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(fog().dx, 0);
    expect(fog().dy, greaterThan(0));
    scroll.jumpTo(end / 2);
    await tester.pumpAndSettle();
    expect(fog().dx, greaterThan(0));
    expect(fog().dy, greaterThan(0));
    scroll.jumpTo(end);
    await tester.pumpAndSettle();
    expect(fog().dx, greaterThan(0));
    expect(fog().dy, 0);
    text.clear();
    await tester.pumpAndSettle();
    expect(fog(), Offset.zero);
  });

  for (final palette in ['light', 'dark']) {
    testWidgets('composer resizes in $palette without losing the draft', (tester) async {
      final input = InputProvider();
      final text = TextEditingController(text: 'draft');
      final focus = FocusNode();
      addTearDown(input.dispose);
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => AppColors.currentTheme = 'light');
      AppColors.currentTheme = palette;
      tester.view.devicePixelRatio = 1;
      await _pumpComposer(tester, input: input, text: text, focus: focus);
      for (final width in [360.0, 600.0, 840.0, 1200.0, 360.0]) {
        tester.view.physicalSize = Size(width, width > 800 ? 480 : 780);
        await tester.pumpAndSettle();
        final box = tester.getRect(find.byKey(const ValueKey('composer_capsule')));
        expect(box.center.dx, closeTo(width / 2, 1));
        expect(box.width, lessThanOrEqualTo(CortexDesign.readingWidth));
        expect(box.width, greaterThan(160));
        expect(text.text, 'draft');
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final width in [320.0, 390.0, 800.0]) {
    testWidgets('dictation keeps the composer in place at $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final input = InputProvider();
      final text = TextEditingController(text: 'original draft');
      final focus = FocusNode();
      addTearDown(input.dispose);
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await _pumpComposer(tester, input: input, text: text, focus: focus);
      await tester.pumpAndSettle();

      final addPhoto = find.byType(AddPhotoButton);
      final mic = find.byType(MicButton);
      final field = find.byType(TextField);
      final originalField = tester.state(find.byType(TextField));
      // The pre-filled transcript already holds the capsule open (content
      // in the field must never fall back into the compact pill), so this
      // is the expanded width.
      final expandedFieldWidth = tester.getSize(field).width;
      expect(addPhoto, findsOneWidget);
      expect(mic, findsOneWidget);

      // Dictation starts: the "+" and the mic dim but stay put, Stop
      // takes over the action slot, and the field is covered by the
      // dictation waveform — nothing vanishes, and the already-expanded
      // capsule holds its width.
      input.setVoiceRecording(true);
      // The waveform runs its own ticker, so pumpAndSettle would spin
      // forever while dictation runs; bounded pumps carry the 250ms
      // capsule morph and the sheet's fade instead.
      // forward() is started from a post-frame callback, so the ticker's
      // first frame is consumed capturing its start time (zero elapsed) —
      // one extra bounded frame must run before the 250ms advance.
      await tester.pump(); // mounts the dictation frame; starts forward() post-frame
      await tester.pump(); // the expand ticker's first frame, still zero elapsed
      await tester.pump(const Duration(milliseconds: 300)); // carries the morph to its end
      expect(addPhoto, findsOneWidget);
      expect(mic, findsOneWidget);
      expect(_isDimmed(addPhoto, tester), isTrue);
      expect(_isDimmed(mic, tester), isTrue);
      expect(find.byKey(const ValueKey('stop')), findsOneWidget);
      expect(find.byType(WaveformVisualizer), findsOneWidget);
      expect(tester.getSize(field).width, closeTo(expandedFieldWidth, 0.5));
      expect(tester.state(find.byType(TextField)), same(originalField));
      expect(text.text, 'original draft');
      expect(tester.takeException(), isNull);

      // Dictation ends: the wave clears, dim and Stop lift, and the
      // capsule stays where it was — the transcript still holds it open.
      input.setVoiceRecording(false);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('stop')), findsNothing);
      expect(find.byType(WaveformVisualizer), findsNothing);
      expect(_isDimmed(addPhoto, tester), isFalse);
      expect(_isDimmed(mic, tester), isFalse);
      expect(tester.state(find.byType(TextField)), same(originalField));
      expect(text.text, 'original draft');
      expect(tester.takeException(), isNull);
    });

    testWidgets('rapid dictation toggles do not destabilise the composer',
        (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final input = InputProvider();
      final text = TextEditingController(text: 'original draft');
      final focus = FocusNode();
      addTearDown(input.dispose);
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await _pumpComposer(tester, input: input, text: text, focus: focus);
      await tester.pumpAndSettle();

      // Interrupted expand/collapse reversals mid-flight, not just the
      // endpoints: the capsule animation must restart cleanly every time.
      for (var i = 0; i < 8; i++) {
        input.setVoiceRecording(i.isEven);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 73));
        expect(tester.takeException(), isNull);
      }
      input.setVoiceRecording(false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(text.text, 'original draft');
      expect(find.byKey(const ValueKey('stop')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('detached bubbles stay tappable when expanded at $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final input = InputProvider();
      final text = TextEditingController();
      final focus = FocusNode();
      addTearDown(input.dispose);
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await _pumpComposer(tester, input: input, text: text, focus: focus);
      await tester.pumpAndSettle();

      // Collapsed: the bubbles live inside the capsule — trivially tappable.
      expect(find.byType(AddPhotoButton).hitTestable(), findsOneWidget);

      // Expanded: the "+" and action bubbles ride OUTSIDE the painted capsule
      // border, but their full visible area must stay inside the hit-test
      // region (visible area == tappable area).
      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(find.byType(AddPhotoButton).hitTestable(), findsOneWidget);
      expect(find.byType(MicButton).hitTestable(), findsOneWidget);
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      // Empty text + supported device → voice-chat empty state.
      expect(find.byKey(const ValueKey('voice_chat')).hitTestable(),
          findsOneWidget);

      // Collapsing back must keep them tappable as well.
      focus.unfocus();
      await tester.pumpAndSettle();
      expect(find.byType(AddPhotoButton).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('detached bubbles are tappable mid-animation and right after it',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    await tester.pumpAndSettle();

    focus.requestFocus();
    await tester.pump(); // frame that starts the 250ms expansion
    await tester.pump(const Duration(milliseconds: 125)); // mid-morph
    expect(find.byType(AddPhotoButton).hitTestable(), findsOneWidget);
    expect(find.byType(MicButton).hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('voice_chat')).hitTestable(),
        findsOneWidget);

    // And immediately once the morph settles.
    await tester.pumpAndSettle();
    expect(find.byType(AddPhotoButton).hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('voice_chat')).hitTestable(),
        findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping the detached action bubble sends the typed message',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    int sent = 0;
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(
      tester,
      input: input,
      text: text,
      focus: focus,
      isLimitExceeded: false,
      isLocalModelLoaded: true,
      onSend: () async => sent++,
    );
    await tester.pumpAndSettle();

    // Tapping the field focuses it and expands the capsule.
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);

    // Typing switches the action bubble to Send; it must remain fully
    // hit-testable while detached outside the painted capsule border.
    await tester.enterText(find.byType(TextField), 'hello from the row');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('send')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('send')).hitTestable(), findsOneWidget);

    // Tapping the detached bubble must reach the send handler.
    await tester.tap(find.byKey(const ValueKey('send')));
    await tester.pump();
    expect(sent, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  _registerDictation();

  _registerEditing();

}
