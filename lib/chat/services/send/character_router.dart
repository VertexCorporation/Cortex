import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:flutter/foundation.dart';

/// Resolves only the backing model. Character metadata stays with the caller.
class CharacterRouter {
  CharacterRouter(this._modelService);

  final ModelService _modelService;

  static bool isCharacterModel(ModelEntity model, String modelId) {
    return (model.category == 'roleplay' || model.category == 'self') &&
        modelId != 'cortex/auto';
  }

  bool _isGroqOrDynamicBase(ModelEntity model) {
    final id = model.id.toLowerCase();
    final source = model.source.toLowerCase();
    return id == 'cortex/auto' ||
        id == 'dynamic' ||
        source == 'groq' ||
        source == 'manual';
  }

  bool _isUsableCharacterBase(ModelEntity model) {
    final category = model.category.toLowerCase();
    return model.isServerSide &&
        model.source.toLowerCase() == 'openrouter' &&
        category != 'roleplay' &&
        category != 'self' &&
        category != 'image' &&
        category != 'video' &&
        category != 'audio' &&
        model.outputs['text'] == true;
  }

  ModelEntity? _findOpenRouterCharacterBase(String langCode) {
    final allModels = _modelService.getCachedModelsSync();

    for (final model in allModels) {
      if (model.variants?.isNotEmpty ?? false) {
        for (final entry in model.variants!.entries) {
          final variantData = entry.value;
          if (variantData is! Map<String, dynamic>) continue;

          final variantId = variantData['id']?.toString() ?? entry.key;
          if (variantId.toLowerCase().contains('guard')) continue;

          final tier = variantData['tier']?.toString().toLowerCase() ?? 'free';
          if (tier == 'premium' || tier == 'plus' || tier == 'pro') continue;

          final source =
              variantData['source']?.toString().toLowerCase() ??
              model.source.toLowerCase();
          if (source != 'openrouter') continue;

          final outputs = Map<String, dynamic>.from(
            variantData['outputs'] as Map? ?? model.outputs,
          );
          if (outputs['text'] != true) continue;

          final precise = _modelService.getPreciseModelData(
            variantId,
            langCode: langCode,
          );
          if (_isUsableCharacterBase(precise)) return precise;
        }
        continue;
      }

      if (_isUsableCharacterBase(model) &&
          !model.id.toLowerCase().contains('guard')) {
        final tier = model.tier.toLowerCase();
        if (tier == 'premium' || tier == 'plus' || tier == 'pro') continue;
        return model;
      }
    }

    for (final model in allModels) {
      if (_isUsableCharacterBase(model)) return model;
    }

    return null;
  }

  ModelEntity resolve({
    required ModelEntity characterModel,
    required String langCode,
  }) {
    var baseModelId = characterModel.baseModelId;
    if (baseModelId == null ||
        baseModelId.isEmpty ||
        baseModelId == 'dynamic') {
      baseModelId = 'cortex/auto';
    }

    final baseModel = _modelService.getPreciseModelData(
      baseModelId,
      langCode: langCode,
    );

    if (!_isGroqOrDynamicBase(baseModel)) {
      return baseModel;
    }

    final openRouterBase = _findOpenRouterCharacterBase(langCode);
    if (openRouterBase != null) {
      debugPrint(
        "[SendService] Character base '${baseModel.id}' uses ${baseModel.source}. Routing character request through OpenRouter model '${openRouterBase.id}'.",
      );
      return openRouterBase;
    }

    return baseModel.copyWith(source: 'openrouter');
  }
}
