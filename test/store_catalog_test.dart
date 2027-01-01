import 'dart:async';

import 'package:cortex/funds/backend/store_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

void main() {
  final failure = ProductDetailsResponse(
    productDetails: const [],
    notFoundIDs: const [],
    error: IAPError(
      source: 'app_store',
      code: 'storekit_no_response',
      message: 'StoreKit: Failed to get response from platform.',
    ),
  );
  final empty = ProductDetailsResponse(
    productDetails: const [],
    notFoundIDs: const ['plus'],
  );

  test('recovers after a StoreKit response error', () async {
    final success = ProductDetailsResponse(
      productDetails: [
        ProductDetails(
          id: 'plus',
          title: 'Plus',
          description: 'Monthly',
          price: '10 USD',
          rawPrice: 10,
          currencyCode: 'USD',
        ),
      ],
      notFoundIDs: const [],
    );
    var calls = 0;
    final result = await queryStoreCatalog(
      () async => ++calls == 1 ? failure : success,
      retryDelay: Duration.zero,
    );
    expect(result, same(success));
    expect(calls, 2);
  });

  test('persistent errors stop after one retry', () async {
    var calls = 0;
    final result = await queryStoreCatalog(() async {
      calls++;
      return failure;
    }, retryDelay: Duration.zero);
    expect(result.error, same(failure.error));
    expect(calls, 2);
  });

  test('missing product IDs do not trigger retries', () async {
    var calls = 0;
    await queryStoreCatalog(() async {
      calls++;
      return empty;
    });
    expect(calls, 1);
  });

  test('a stalled native query is bounded and never duplicated', () async {
    var calls = 0;
    await expectLater(
      queryStoreCatalog(() {
        calls++;
        return Completer<ProductDetailsResponse>().future;
      }, timeout: Duration.zero),
      throwsA(isA<TimeoutException>()),
    );
    expect(calls, 1);
  });
}
