import 'package:flutter_test/flutter_test.dart';
import 'package:cortex/library/backend/data/crypto.dart';

void main() {
  group('CryptoHelper', () {
    test('encrypt and decrypt preserve the model payload', () async {
      const payload = '{"id":"self_test","name":"Offline model"}';
      const userId = 'test-user-123';

      final encrypted = await CryptoHelper.encrypt(payload, userId);

      expect(encrypted, isNotNull);
      expect(await CryptoHelper.decrypt(encrypted!, userId), payload);
    });

    test('encrypted payload cannot be read by a different user', () async {
      final encrypted = await CryptoHelper.encrypt('private model', 'owner');

      expect(encrypted, isNotNull);
      expect(await CryptoHelper.decrypt(encrypted!, 'another-user'), isNull);
    });

    test('malformed ciphertext is rejected without throwing', () async {
      expect(await CryptoHelper.decrypt('not-a-ciphertext', 'user'), isNull);
    });
  });
}
