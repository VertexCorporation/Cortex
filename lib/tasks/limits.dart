import '../server/subscription.dart';
import 'task.dart';

int activeTaskLimit(SubscriptionTier tier) => switch (tier) {
  SubscriptionTier.free => 5,
  SubscriptionTier.plus => 10,
  SubscriptionTier.pro => 15,
  SubscriptionTier.ultra => 20,
};

bool canActivateTask(Iterable<CortexTask> tasks, SubscriptionTier tier) =>
    tasks.where((task) => !task.isDone).length < activeTaskLimit(tier);
