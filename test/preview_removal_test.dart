import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cortex/chat/messages/markup.dart';
import 'package:cortex/chat/services/utils.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('removal preserves transparent selection through PNG upload', () async {
    final temp = await Directory.systemTemp.createTemp('cortex-preview-');
    addTearDown(() => temp.delete(recursive: true));
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => temp.path);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawColor(Colors.blue, BlendMode.src);
    final picture = recorder.endRecording();
    final image = await picture.toImage(64, 32);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    final source = await File('${temp.path}/source.png').writeAsBytes(data!.buffer.asUint8List());
    final output = await renderCopy(source, [
      Stroke(Tool.eraser, Colors.white, .2, const Offset(.5, .5)),
    ], remove: true);
    final block = await Utils.processAttachment(output.path);
    final url = block!['image_url']['url'] as String;
    expect(url, startsWith('data:image/png;base64,'));
    final codec = await ui.instantiateImageCodec(base64Decode(url.split(',').last));
    final result = (await codec.getNextFrame()).image;
    expect(result.width, 64);
    expect(result.height, 32);
    final pixels = await result.toByteData();
    expect(pixels!.getUint8((16 * 64 + 32) * 4 + 3), 0);
    expect(pixels.getUint8(3), 255);
    result.dispose();
    codec.dispose();
    expect(await source.readAsBytes(), data.buffer.asUint8List());
  });

  test('all supported locales have a removal prompt', () async {
    final prompts = <String>{};
    for (final locale in AppLocalizations.supportedLocales) {
      final l = await AppLocalizations.delegate.load(locale);
      expect(l.removeSelectionPrompt, contains('PNG'));
      prompts.add(l.removeSelectionPrompt);
    }
    expect(prompts.length, AppLocalizations.supportedLocales.length);
  });
}
