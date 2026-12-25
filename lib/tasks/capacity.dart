import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import '../funds/routing.dart';
import '../funds/plan_copy.dart';
import '../notifications/introvert.dart';
import '../server/subscription.dart';
import '../server/user.dart';
import 'limits.dart';
import 'task.dart';

bool allowNewTask(BuildContext context, List<CortexTask> tasks) {
  final tier = context.read<UserProvider>().subscription.effectiveTier;
  if (canActivateTask(tasks, tier)) return true;
  final count = tasks.where((task) => !task.isDone).length;
  final eligible = SubscriptionTier.values.where((t) => activeTaskLimit(t) > count);
  if (eligible.isNotEmpty) {
    openNextSubscriptionStep(context, minimumTier: eligible.first);
  } else {
    IntrovertNotificationService.show(context,
      PlanCopy.limitMessage(Localizations.localeOf(context).languageCode, activeTaskLimit(tier)),
      type: NotificationType.warning);
  }
  return false;
}
