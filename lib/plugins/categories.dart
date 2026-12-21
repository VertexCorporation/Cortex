import '../l10n/app_localizations.dart';

String pluginCategoryLabel(AppLocalizations l, String raw) {
  final key = raw
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s_-]+'), ' ')
      .trim();
  if (key.isEmpty) return '';
  return switch (key) {
    'email' || 'e mail' => l.localeName.startsWith('en') ? 'E-mail' : l.email,
    'developer' ||
    'dev tools' ||
    'developer tools' => l.pluginFilterDeveloperTools,
    'ai agents' => l.pluginFilterAIAgents,
    'productivity' => l.pluginFilterProductivity,
    'communication' => l.pluginFilterCommunication,
    'social media' => l.pluginFilterSocialMedia,
    'marketing' => l.pluginFilterMarketing,
    'sales' => l.pluginFilterSales,
    'analytics' => l.pluginFilterAnalytics,
    'collaboration' => l.pluginFilterCollaboration,
    'project management' => l.pluginFilterProjectManagement,
    'finance' => l.pluginFilterFinance,
    'customer support' => l.pluginFilterCustomerSupport,
    'automation' => l.pluginFilterAutomation,
    'scheduling' => l.pluginFilterScheduling,

    _ =>
      key
          .split(' ')
          .map(
            (word) => switch (word) {
              'ai' ||
              'it' ||
              'seo' ||
              'crm' ||
              'api' ||
              'hr' ||
              'erp' ||
              'sms' => word.toUpperCase(),
              'email' => 'E-mail',
              _ => word[0].toUpperCase() + word.substring(1),
            },
          )
          .join(' '),
  };
}
