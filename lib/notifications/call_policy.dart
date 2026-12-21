import 'package:shared_preferences/shared_preferences.dart';

/// Local to this account and installation. Never sync microphone invitations.
class CallPolicy {
  CallPolicy(this.prefs, String uid) : key = 'cortex.calls.v1.$uid';
  final SharedPreferences prefs;
  final String key;
  static const interval = Duration(days: 7);
  static const warmup = Duration(days: 1);

  bool get enabled => prefs.getInt(key) != null;

  Future<bool> configure(bool value, DateTime now) async {
    final previous = prefs.getInt(key);
    final saved = value
        ? await prefs.setInt(key, now.millisecondsSinceEpoch)
        : await prefs.remove(key);
    // SharedPreferences updates the cache before the platform confirms writes.
    if (!saved && value && previous == null) await prefs.remove(key);
    return saved;
  }

  bool due(DateTime now) {
    final start = prefs.getInt(key);
    if (start == null || now.hour < 10 || now.hour >= 20) return false;
    final last = prefs.getInt('$key.last');
    final ms = now.millisecondsSinceEpoch;
    return ms - start >= warmup.inMilliseconds &&
        (last == null || ms - last >= interval.inMilliseconds);
  }

  // Count the invitation, including missed and declined calls.
  Future<bool> reserve(DateTime now) async {
    if (!due(now)) return false;
    return prefs.setInt('$key.last', now.millisecondsSinceEpoch);
  }
}
