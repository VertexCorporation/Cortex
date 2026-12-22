import 'package:cortex/chat/messages/markdown/utils.dart';
import 'package:cortex/plugins/grants.dart';
import 'package:cortex/plugins/model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('grants are isolated by user, connection, tool version and session', () async {
    SharedPreferences.setMockInitialValues({
      'integration.mode.gmail': 'allowAll',
      'integration.always.gmail': ['GMAIL_LIST'],
    });
    var active = true;
    const plugin = Plugin('gmail', 'Gmail', account: 'account');
    const action = {'slug': 'GMAIL_LIST', 'version': '1', 'toolkitSlug':'gmail',
      'connectedAccountId':'account', 'permission':'ask'};
    final grants = PluginGrants('alice', plugin, () => active);
    expect(await grants.allows(action), isFalse);
    await grants.remember(action);
    expect(await grants.allows(action), isTrue);
    expect(await PluginGrants('bob', plugin, () => true).allows(action), isFalse);
    expect(await grants.allows({...action, 'version': '2'}), isFalse);
    expect(await grants.allows({...action, 'connectedAccountId':'other'}), isFalse);
    active = false;
    expect(await grants.allows(action), isFalse);
    active = true;
    await grants.clear();
    expect(await grants.allows(action), isFalse);
  });

  test('only generated file paths at the tool origin use authorized downloads', () {
    expect(isGeneratedFileLink('/files/report.pdf'), isTrue);
    expect(isGeneratedFileLink('file/a.csv'), isTrue);
    for (final url in ['//other.test/file/a', 'https://other.test/file/a',
      '/file/../secret','/files/a%2Fb','https://executetool-o5h7dmtija-ew.a.run.app:8888/files/a']) {
      expect(isGeneratedFileLink(url), isFalse);
    }
  });
}
