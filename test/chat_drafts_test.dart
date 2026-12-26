import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/funds/plan_copy.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('drafts survive loading, clear on send, and never survive logout', () {
    final chat = ConversationProvider();
    final input = InputProvider(chat);
    addTearDown(chat.dispose);
    addTearDown(input.dispose);
    input.updateGlobalDraft('unsent');
    chat.setConversationContext('a', 'A');
    expect(input.globalDraft, isEmpty);
    final text = 'İstanbul 🌙\n' * 500;
    input.updateGlobalDraft(text);
    chat.clearConversation(startLoading: true);
    chat.setConversationContext('b', 'B');
    expect(input.globalDraft, isEmpty);
    input.updateGlobalDraft('other');
    chat.setConversationContext('a', 'A');
    expect(input.globalDraft, text);
    input.clearAfterSend();
    chat.clearConversation();
    expect(input.globalDraft, 'unsent');
    chat.setConversationContext('a', 'A');
    expect(input.globalDraft, isEmpty);
    chat.setConversationContext('b', 'B');
    expect(input.globalDraft, 'other');
    input.resetForLogout();
    chat.clearConversation();
    expect(input.globalDraft, isEmpty);
    chat.setConversationContext('b', 'B');
    expect(input.globalDraft, isEmpty);
  });

  test('benefit headings preserve casing, quota and Turkish dotted i', () {
    expect(PlanCopy.title('2,5× daha iyi API', 'tr'), '2,5× Daha İyi API');
    expect(PlanCopy.title('more in-app usage', 'en'), 'More In-App Usage');
  });

  testWidgets('automatic theme follows the device and manual theme survives', (t) async {
    final platform = t.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    final theme = ThemeProvider('system');
    addTearDown(theme.dispose);
    expect(theme.currentTheme, 'dark');
    platform.platformBrightnessTestValue = Brightness.light;
    expect(theme.currentTheme, 'light');
    expect(ThemeProvider.resolve('ocean'), 'ocean');
  });
}
