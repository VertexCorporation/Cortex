import 'package:flutter_test/flutter_test.dart';
import 'package:cortex/plugins/model.dart';
import 'package:cortex/plugins/implicit.dart';

void main() {
  const gmail = Plugin('gmail', 'Gmail', account: 'a');
  const outlook = Plugin('outlook', 'Outlook', account: 'b');
  test('plain app names and mailbox intent without account guessing', () {
    for (final q in ["Gmail'ime bak", 'gmailime bak', 'bugünkü postalarım', 'my inbox']) {
      expect(matchingApps(q, [gmail]), [gmail]);
    }
    expect(matchingApps('my inbox', [gmail, outlook]), isEmpty);
    expect(matchingApps('x@gmail.com', [gmail]), isEmpty);
    expect(matchingApps('Gmail', [const Plugin('gmail','Gmail')]), isEmpty);
    expect(matchingApps('Gmail', [const Plugin('gmail','Gmail',account:'x',permission:'off')]), isEmpty);
  });
}
