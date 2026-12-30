import 'package:cortex/sync.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('unconfirmed restores stay retryable until acknowledged once', () async {
    final queue = PurchaseSyncQueue(isSessionCurrent: () => true);
    var completions = 0;
    Future<void> submit(Object? data) => queue.submit(
      key: 'same-purchase',
      verify: () async => requireVerifiedPurchase(data),
      complete: () async {
        completions++;
      },
    );

    for (final data in [null, false, {}, {'success': 'true'}, {'success': false}]) {
      await expectLater(submit(data), throwsStateError);
    }
    expect(completions, 0);
    await submit({'success': true});
    await submit({'success': true});
    expect(completions, 1);
  });
}
