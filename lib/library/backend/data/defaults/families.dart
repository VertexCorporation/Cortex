part of '../defaults.dart';

String? _detectFamilyIdentity(String value) {
  final text = value.toLowerCase();
  // Match model tokens, not substrings of company names (e.g. mai in domain).
  const names = {
    'gpt[-_ ]?image': 'GPT Image',
    'grok|xai[-_ ]image': 'Grok',
    'minimax|hailuo': 'MiniMax',
    'stable(?:[-_ ](?:diffusion|audio))?': 'Stable',
    'muse': 'Muse',
    'mai': 'MAI',
    'nemotron': 'Nemotron',
    'cosmos': 'Cosmos',
    'nova': 'Nova',
    'llama': 'Llama',
    'phi': 'Phi',
    'qwen': 'Qwen',
    'gemma': 'Gemma',
    'deepseek': 'DeepSeek',
    'gpt[-_ ]oss': 'GPT OSS',
    'whisper': 'Whisper',
    'orpheus': 'Orpheus',
    'hunyuan': 'Hunyuan',
    'm2m100': 'M2M100',
    'resnet': 'ResNet',
    'musicgen': 'MusicGen',
    'bark': 'Bark',
    'aura': 'Aura',
  };
  for (final entry in names.entries) {
    if (RegExp('(?:^|[^a-z0-9])(?:${entry.key})(?=[^a-z]|\$)')
        .hasMatch(text)) {
      return entry.value;
    }
  }
  return null;
}

String _familiesResolveModelFamily(String series, String id,
    [String title = '']) {
  final key = ModelDefaults._familyKey(series);
  // Actual model identity takes precedence over an erroneous provider bucket.
  final identity = _detectFamilyIdentity(id) ?? _detectFamilyIdentity(title);
  if (ModelDefaults._providerFamilies.contains(key)) {
    if (identity != null) return identity;
    // Unknown identities remain individual models, never a provider family.
    final leaf =
        id.split('/').where((p) => p.isNotEmpty).lastOrNull ?? 'Other';
    return ModelDefaults._providerFamilies.contains(ModelDefaults._familyKey(leaf)) ? 'Other' : leaf;
  }
  if (ModelDefaults._familyAliases.containsKey(key)) return ModelDefaults._familyAliases[key]!;
  if (identity != null &&
      ModelDefaults.allowedOnlineFamilies.containsKey(ModelDefaults._familyKey(identity))) {
    return ModelDefaults.allowedOnlineFamilies[ModelDefaults._familyKey(identity)]!;
  }
  return series;
}

String _familiesOfflineModelFamily(Map<String, dynamic> model, String series) {
  final id = '${model['id'] ?? ''}';
  // Legacy curated IDs also belong to a base family (jannano128k -> Jan).
  if (RegExp(r'(?:^|[^a-z])jan(?:[-_ ]?nano|(?=[^a-z]|$))',
          caseSensitive: false)
      .hasMatch(id)) {
    return 'Jan';
  }
  if (id.toLowerCase().contains('supernova')) return 'SuperNova';
  if (RegExp(r'(?:^|[^a-z])zeta(?=[^a-z]|$)', caseSensitive: false)
      .hasMatch(id)) {
    return 'Zeta';
  }
  // Priority matters: Llama-Nemotron is Nemotron; Qwen-Next remains Qwen.
  const names = [
    'glm',
    'kimi',
    'granite',
    'ministral',
    'magistral',
    'devstral',
    'codestral',
    'pixtral',
    'hermes',
    'lfm',
    'nemotron',
    'tinyllama',
    'gemma',
    'llama',
    'qwen',
    'next',
    'deepseek',
    'mixtral',
    'mistral',
    'phi',
    'command',
    'aya'
  ];
  for (final name in names) {
    if (RegExp('(?:^|[^a-z])$name(?=[^a-z]|\$)', caseSensitive: false)
        .hasMatch(id)) {
      return ModelDefaults.allowedOnlineFamilies[name] ?? (name == 'next' ? 'Next' : 'Aya');
    }
  }
  if (id.toLowerCase().contains('gpt-oss')) return 'ChatGPT';
  return series;
}

List<Map<String, dynamic>> _familiesNormalizeModelFamilies(
    List<Map<String, dynamic>> models) {
  final untouched = <Map<String, dynamic>>[];
  final groups = <String, Map<String, dynamic>>{};
  for (final model in models) {
    final id = '${model['id']}';
    if (model['category'] == 'self' ||
        model['category'] == 'roleplay' ||
        model['type'] == 'roleplay' ||
        id.startsWith('self_') ||
        id.startsWith('local_') ||
        id.startsWith('cortex/')) {
      untouched.add(model);
      continue;
    }
    final series = (model['series'] ?? model['title'] ?? id).toString();
    final variants = model['variants'];
    final entries = variants is Map && variants.isNotEmpty
        ? variants.values.whereType<Map>()
        : [model];
    for (final entry in entries) {
      final variant = <String, dynamic>{
        ...model,
        ...Map<String, dynamic>.from(entry)
      }..remove('variants');
      final variantId = '${variant['id']}';
      final offline = variant['type'] == 'offline';
      final resolved =
          ModelDefaults.resolveModelFamily(series, variantId, '${variant['title'] ?? ''}');
      final name = offline
          ? ModelDefaults.offlineModelFamily(variant, series)
          : ModelDefaults.allowedOnlineFamilies[ModelDefaults._familyKey(resolved)];
      if (name == null) continue;
      variant['series'] = name;
      final groupKey =
          '${ModelDefaults._familyKey(name)}:${offline ? 'offline' : 'online'}';
      final group = groups.putIfAbsent(
          groupKey,
          () => {
                ...variant,
                'id':
                    '${name.toLowerCase().replaceAll(' ', '-')}${offline ? '-offline' : ''}',
                'series': name,
                'title': name,
                'variants': <String, dynamic>{},
              });
      group.remove('details');
      (group['variants'] as Map<String, dynamic>)[variantId] = variant;
      if (group['id'] == variantId) group['id'] = '${group['id']}-family';
    }
  }
  return [...untouched, ...groups.values];
}
