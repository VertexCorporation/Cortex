import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

/// Retry only a failed metadata response. A timeout may leave a native query
/// running, so never launch another query on timeout.
Future<ProductDetailsResponse> queryStoreCatalog(
  Future<ProductDetailsResponse> Function() query, {
  Duration retryDelay = const Duration(milliseconds: 750),
  Duration timeout = const Duration(seconds: 10),
}) async {
  final first = await query().timeout(timeout);
  if (first.error == null) return first;
  await Future<void>.delayed(retryDelay);
  return query().timeout(timeout);
}
