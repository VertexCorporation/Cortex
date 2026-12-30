import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/library/backend/data/entity.dart';

/// Whether a skill can shape the reply. Media generation, characters and the
/// study and quiz modes follow their own instructions.
bool skillsFit(ChatInputMode mode, ModelEntity? model) =>
    skillsFitMode(mode) && skillsFitModel(model);

bool skillsFitMode(ChatInputMode mode) => const {
  ChatInputMode.none,
  ChatInputMode.offline,
  ChatInputMode.featureReasoning,
}.contains(mode);

bool skillsFitModel(ModelEntity? model) =>
    model == null ||
    model.id == 'cortex/auto' ||
    !const {
      'image',
      'video',
      'audio',
      'roleplay',
      'self',
    }.contains(model.category);
