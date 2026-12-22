import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'model.dart';

/// Local exceptions are bound to both accounts and the exact tool revision.
/// The backend remains authoritative for the account and permission mode.
class PluginGrants {
  PluginGrants(this.uid, this.plugin, this.current);
  final String uid;
  final Plugin plugin;
  final bool Function() current;

  String get _key => 'plugins.grants.v2.${jsonEncode([uid, plugin.slug, plugin.account])}';
  String _action(Json tool) => jsonEncode([tool['slug'], tool['version']]);

  bool _eligible(Json tool) => uid.isNotEmpty && plugin.connected &&
      plugin.permission == 'ask' && tool['version'] != null &&
      tool['slug'] is String && tool['toolkitSlug'] == plugin.slug &&
      tool['connectedAccountId'] == plugin.account && tool['permission'] == 'ask';

  Future<bool> allows(Json tool) async {
    if (!_eligible(tool) || !current()) return false;
    final prefs = await SharedPreferences.getInstance();
    return current() && (prefs.getStringList(_key) ?? const []).contains(_action(tool));
  }

  Future<void> remember(Json tool) async {
    if (!_eligible(tool) || !current()) return;
    final prefs = await SharedPreferences.getInstance();
    if (!current()) return;
    final next = {...?prefs.getStringList(_key), _action(tool)};
    await prefs.setStringList(_key, next.toList());
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    if (current()) await prefs.remove(_key);
  }
}
