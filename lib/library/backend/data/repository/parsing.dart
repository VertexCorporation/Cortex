part of '../repository.dart';

List<Map<String, dynamic>> _parsingParseServerModelRows(
    Map<String, dynamic> rawData, String langCode) {
  final rows = <Map<String, dynamic>>[];
  final producers = rawData['producers'] != null
      ? Map<String, dynamic>.from(rawData['producers'] as Map)
      : <String, dynamic>{};

  for (final producerEntry in producers.entries) {
    final producerName = producerEntry.key;
    final seriesData = producerEntry.value;
    if (seriesData is! Map) continue;
    final seriesDataMap = Map<String, dynamic>.from(seriesData);
    for (final seriesEntry in seriesDataMap.entries) {
      final seriesName = seriesEntry.key;
      final seriesValue = seriesEntry.value;
      if (seriesValue is! Map) continue;
      final seriesValueMap = Map<String, dynamic>.from(seriesValue);

      final cleanSeriesValue = _staticSanitizeRawData(seriesValueMap);

      final variantsMap = Map<String, dynamic>.from(cleanSeriesValue)
        ..remove('series_description');
      if (variantsMap.isEmpty) continue;

      if (variantsMap.length == 1 && variantsMap.containsKey('Default')) {
        final model = _staticParseSingleVariantModel(
            seriesName, producerName, variantsMap['Default'], langCode);
        if (model != null) rows.add(model);
      } else {
        rows.addAll(_staticParseSeriesVariantRows(
            seriesName, producerName, cleanSeriesValue, langCode));
      }
    }
  }
  return rows;
}

Map<String, dynamic>? _staticParseSingleVariantModel(String seriesName,
    String producerName, Map<String, dynamic> variantData, String langCode) {
  final cleanVariantData = _staticSanitizeRawData(variantData);

  final modelId = cleanVariantData['id'] as String? ?? seriesName;
  final details = _safeStringKeyMap(cleanVariantData['details']);
  final englishDetails = _safeStringKeyMap(details['en']);

  String modelCategory = cleanVariantData['category']?.toString() ??
      cleanVariantData['type']?.toString() ??
      'online';

  final outputs = cleanVariantData['outputs'] as Map<String, dynamic>? ?? {};
  if (outputs['video'] == true) {
    modelCategory = 'video';
  } else if (outputs['image'] == true) {
    modelCategory = 'image';
  } else if (outputs['audio'] == true) {
    modelCategory = 'audio';
  }

  final bool isLocalized = (_normalizedLangCode(langCode) == 'en') ||
      (_hasLocalizedDetail(details, langCode, 'title') &&
          _hasLocalizedDetail(details, langCode, 'summary') &&
          _hasLocalizedDetail(details, langCode, 'description') &&
          _hasLocalizedDetail(details, langCode, 'role'));

  // Check if the single variant is Lyria, instead of Google
  String finalSeriesName = seriesName;
  String finalTitle = _localizedDetail(details, langCode, 'title') ??
      englishDetails['title']?.toString() ??
      seriesName;

  if (modelId.toLowerCase().contains('lyria')) {
    finalSeriesName = 'Lyria';
    if (!finalTitle.toLowerCase().contains('lyria')) {
      finalTitle = 'Lyria';
    }
  }

  return {
    ...cleanVariantData,
    'id': modelId,
    'series': finalSeriesName,
    'title': finalTitle,
    'producer': producerName,
    'type': cleanVariantData['type'] ?? 'online',
    'size': cleanVariantData['size'],
    'ram': cleanVariantData['ram'],
    'category': modelCategory,
    'summary': _localizedDetail(details, langCode, 'summary') ??
        englishDetails['summary']?.toString() ??
        '',
    'description': _localizedDetail(details, langCode, 'description') ??
        englishDetails['description']?.toString() ??
        '',
    'role': _localizedDetail(details, langCode, 'role') ??
        englishDetails['role']?.toString(),
    'isFullyLocalized': isLocalized,
  };
}

/// Builds one record per variant of a multi-variant series.
///
/// Every record shares the series' scalar metadata (so read-time family
/// grouping still sees `series`, `producer`, `url`, ...) and carries one
/// fully parsed variant. Map-valued series keys are sibling variant
/// entries (or series descriptions) and are deliberately excluded —
/// duplicating them into every record is what made legacy family rows
/// grow quadratically with the variant count.
List<Map<String, dynamic>> _staticParseSeriesVariantRows(
    String seriesName,
    String producerName,
    Map<String, dynamic> cleanSeriesValue,
    String langCode) {
  final variantsMap = Map<String, dynamic>.from(cleanSeriesValue)
    ..remove('series_description')
    ..remove('featureReasoning');

  final seriesDetails =
      _safeStringKeyMap(cleanSeriesValue['series_description']);
  final localizedSeriesSummary =
      _localizedString(seriesDetails, langCode) ?? '';

  final parsedVariants = <Map<String, dynamic>>[];
  for (final variantEntry in variantsMap.entries) {
    final variantKey = variantEntry.key;
    final variantData = variantEntry.value;
    if (variantData is! Map<String, dynamic>) continue;

    final cleanVariantData = _staticSanitizeRawData(variantData);
    final variantId = cleanVariantData['id']?.toString().trim() ?? '';
    if (variantId.isEmpty) continue;

    final descriptionMap = _safeStringKeyMap(cleanVariantData['description']);
    final localizedVariantDescription =
        _localizedString(descriptionMap, langCode) ?? '';
    final bool isVariantLocalized = (_normalizedLangCode(langCode) == 'en') ||
        _hasLocalizedString(descriptionMap, langCode);

    parsedVariants.add({
      ...cleanVariantData,
      'id': variantId,
      'title': cleanVariantData['title'] ?? variantKey,
      'summary': localizedSeriesSummary,
      'description': localizedVariantDescription,
      'isFullyLocalized': isVariantLocalized,
    });
  }

  if (parsedVariants.isEmpty) return const [];

  // Check if any variant indicates this is actually the Lyria series
  // instead of the general Google series.
  final isLyriaSeries =
      parsedVariants.any((v) => '${v['id']}'.toLowerCase().contains('lyria'));

  final seriesMeta = <String, dynamic>{
    for (final entry in cleanSeriesValue.entries)
      if (entry.value is! Map) entry.key: entry.value,
    'series': isLyriaSeries ? 'Lyria' : seriesName,
    'producer': producerName,
  };

  return [
    for (final variant in parsedVariants)
      {...seriesMeta, ...variant}..remove('variants'),
  ];
}

Map<String, dynamic> _staticSanitizeRawData(
    Map<String, dynamic> source) {
  final Map<String, dynamic> cleanMap = Map<String, dynamic>.from(source);

  cleanMap.remove('processing_status');
  cleanMap.remove('last_syncer_run');
  cleanMap.remove('cumulativeFailureCount');

  cleanMap.removeWhere(
      (key, value) => key.endsWith('_source_hash') || key.endsWith('_audit'));

  for (final key in cleanMap.keys.toList()) {
    final value = cleanMap[key];
    if (value is Map) {
      cleanMap[key] =
          _staticSanitizeRawData(Map<String, dynamic>.from(value));
    }
  }

  return cleanMap;
}

String _normalizedLangCode(String langCode) =>
    langCode.split(RegExp(r'[-_]')).first.toLowerCase();

List<String> _languageFallbackKeys(String langCode) {
  final normalized = _normalizedLangCode(langCode);
  final seen = <String>{};
  final result = <String>[
    if (seen.add(normalized)) normalized,
    if (normalized == 'zh' && seen.add('cn')) 'cn',
    if (normalized == 'cn' && seen.add('zh')) 'zh',
    if (seen.add('en')) 'en',
  ];
  return result;
}

Map<String, dynamic> _safeStringKeyMap(dynamic value) {
  if (value is! Map) return {};
  return Map<String, dynamic>.from(value);
}

String? _localizedDetail(
  Map<String, dynamic> details,
  String langCode,
  String field,
) {
  for (final key in _languageFallbackKeys(langCode)) {
    final localizedDetails = _safeStringKeyMap(details[key]);
    final value = localizedDetails[field]?.toString().trim();
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}

bool _hasLocalizedDetail(
  Map<String, dynamic> details,
  String langCode,
  String field,
) {
  final normalized = _normalizedLangCode(langCode);
  final keys = <String>[
    normalized,
    if (normalized == 'zh') 'cn',
    if (normalized == 'cn') 'zh',
  ];

  for (final key in keys.toSet()) {
    final localizedDetails = _safeStringKeyMap(details[key]);
    final value = localizedDetails[field]?.toString().trim();
    if (value != null && value.isNotEmpty) return true;
  }
  return false;
}

String? _localizedString(
  Map<String, dynamic> localizedContainer,
  String langCode,
) {
  for (final key in _languageFallbackKeys(langCode)) {
    final value = localizedContainer[key]?.toString().trim();
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}

bool _hasLocalizedString(
  Map<String, dynamic> localizedContainer,
  String langCode,
) {
  final normalized = _normalizedLangCode(langCode);
  final keys = <String>[
    normalized,
    if (normalized == 'zh') 'cn',
    if (normalized == 'cn') 'zh',
  ];

  for (final key in keys.toSet()) {
    final value = localizedContainer[key]?.toString().trim();
    if (value != null && value.isNotEmpty) return true;
  }
  return false;
}
