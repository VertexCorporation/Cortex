part of '../defaults.dart';

Map<String, dynamic>? _formatsDeclaredFormat(String? name) {
  return switch (name?.trim().toLowerCase()) {
    'gemma4' || 'gemma-4' => ModelDefaults._gemma4Format,
    'gemma' => ModelDefaults._gemmaFormat,
    'llama3' || 'llama-3' => ModelDefaults._llama3Format,
    'llama2' || 'llama-2' => ModelDefaults._llama2Format,
    'phi3' || 'phi-3_glm' || 'phi-3' => ModelDefaults._phi3Format,
    'chatml' || 'qwen' => ModelDefaults._chatmlFormat,
    _ => null,
  };
}

Map<String, dynamic> _formatsGetFallbackFormat(String modelId) {
  final id = modelId.toLowerCase();

  if (id.contains('llama-3') || id.contains('llama3')) {
    return ModelDefaults._llama3Format;
  }
  if (id.contains('llama-2') || id.contains('llama2')) {
    return ModelDefaults._llama2Format;
  }
  if (RegExp(r'(?:^|[^a-z0-9])gemma[-_ .]?4(?:$|[-_ ./])').hasMatch(id)) {
    return ModelDefaults._gemma4Format;
  }
  if (id.contains('gemma')) {
    return ModelDefaults._gemmaFormat;
  }
  if (id.contains('phi-3') || id.contains('phi3') ||
      id.contains('phi-4') || id.contains('phi4') ||
      id.contains('glm')) {
    return ModelDefaults._phi3Format;
  }
  // Hermes, Qwen, Next and friends are ChatML-trained; check BEFORE the
  // generic Mistral rule so "Hermes-2-Pro-Mistral" is not mis-detected.
  if (id.contains('hermes') || id.contains('qwen') || id.contains('next')) {
    return ModelDefaults._chatmlFormat;
  }
  if (id.contains('mistral') || id.contains('ministral') ||
      id.contains('magistral') || id.contains('codestral') ||
      id.contains('pixtral') || id.contains('devstral')) {
    return ModelDefaults._llama2Format;
  }

  // Default to ChatML: the safest general template (Qwen, Next, LFM, DeepSeek
  // fine-tunes and most modern small models are trained on it or tolerate it).
  return ModelDefaults._chatmlFormat;
}
