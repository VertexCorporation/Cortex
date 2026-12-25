import 'package:flutter/widgets.dart';
import 'package:cortex/funds/routing.dart';

/// An explicit locked-model tap goes directly to the eligible plan.
void showPremiumBottomSheet(BuildContext context) =>
    openNextSubscriptionStep(context);
