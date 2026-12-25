import 'package:cortex/settings/preferences.dart';
import 'package:cortex/glass.dart';
// lib/chat/widgets/options/panel.dart

import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/messages/options/select.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cortex/navigation.dart';
import 'package:cortex/server/credits.dart';
import 'package:gallery_saver_plus/gallery_saver.dart';
import 'package:pasteboard/pasteboard.dart';

// ignore: depend_on_referenced_packages
import 'package:path/path.dart' as p;

import '../../../library/backend/data/service.dart';
import '../../../library/utils.dart';
import '../../../notifications/introvert.dart';
import 'change.dart';
import 'item.dart';

part 'panel/actions.dart';

enum MessageOption {
  copy,
  report,
  regenerate,
  select,
  stop,
  changeModel,
  edit,
  speak,
  delete,
  branch,
}

const Duration _kShortAnimationDuration = Duration(milliseconds: 100);
const Duration _kLongAnimationDuration = Duration(milliseconds: 200);

class _UIFactors {
  static const double panelWidthFactor = 0.4;
  static const double optionHeightFactor = 0.06;
  static const double marginFactor = 0.04;
  static const double borderRadiusFactor = 0.02;
  static const double horizontalPaddingFactor = 0.04;
  static const double changeModelVerticalPaddingFactor = 0.012;
}

// ===========================================================================
// SECTION: VIEWMODEL LOGIC
// ===========================================================================

class OptionsPanelViewModel {
  final ChatSessionProvider session;
  final ConversationProvider conversation;
  final InternetProvider internet;
  final Message message;
  final ModelService modelService;
  final int totalCredits;

  OptionsPanelViewModel({
    required this.session,
    required this.conversation,
    required this.internet,
    required this.message,
    required this.modelService,
    required this.totalCredits,
  });

  List<MessageOption> get _baseOptions {
    if (message.isUserMessage) {
      return [
        MessageOption.copy,
        MessageOption.edit,
        MessageOption.select,
        MessageOption.speak,
      ];
    } else {
      final options = [
        MessageOption.copy,
        MessageOption.speak,
      ];
      if (!message.isError) {
        options.add(MessageOption.regenerate);
        if (!message.isReported) {
          options.add(MessageOption.report);
        }
      } else {
        options.add(MessageOption.regenerate);
      }
      return options;
    }
  }

  List<MessageOption> getVisibleOptions(BuildContext context) {
    final langCode = Localizations.localeOf(context).languageCode;
    final currentModelId = message.model ?? '';

    // LOGIC UPDATE: Iterate attachments to find user images only.
    final bool conversationHasUserImages = conversation.messages.any((m) {
      return m.isUserMessage &&
          m.attachmentPaths.any((path) => _isImageFile(path));
    });

    final modelSeriesData = ModelDataUtils.findParentSeriesData(currentModelId,
        langCode: langCode, modelService: modelService);
    final currentModel =
        modelService.getPreciseModelData(currentModelId, langCode: langCode);

    final isDynamicContext = session.isDynamicChat;
    final isOfflineModel = modelSeriesData?.isServerSide == false;

    final creditsManager = context.read<CreditsManager>();

    // Under the unified engine premium access is a balance question: any
    // model may be picked while manual model selection is allowed.
    final hasPreditsForPremium =
        session.isUserSubscribed || creditsManager.modelSelectionAllowed;

    // Model choice closes when the balance drops below zero, along with the
    // rest of the `full` band's privileges.
    final canChooseModel = creditsManager.canChooseModel;

    final isCurrentModelPremium = currentModel.isPremium;

    return _baseOptions.where((option) {
      if (conversation.isWaitingForResponse &&
          (option == MessageOption.regenerate ||
              option == MessageOption.changeModel ||
              option == MessageOption.edit)) {
        return false;
      }
      if (option == MessageOption.stop && !message.isThinking) {
        return false;
      }

      if (option == MessageOption.speak) {
        if (message.hasAttachments && message.displayableText.trim().isEmpty) {
          return false;
        }
      }

      if (option == MessageOption.regenerate) {
        if (!isDynamicContext) {
          if (isCurrentModelPremium && !hasPreditsForPremium) return false;
        }
        if (!isOfflineModel && !internet.isConnected) return false;
        if (!isOfflineModel && totalCredits <= 0) return false;
      }

      if (option == MessageOption.changeModel) {
        if (!isOfflineModel && !canChooseModel) return false;
        if (!isOfflineModel && totalCredits <= 0) return false;
        if (!isDynamicContext) {
          if (modelSeriesData != null) {
            final int validExtCount =
                ModelDataUtils.validVariantCountForChangingModel(
              parentSeries: modelSeriesData,
              conversationHasPhoto: conversationHasUserImages,
            );
            if (validExtCount <= 1) return false;
          } else {
            return false;
          }
        }
      }
      return true;
    }).toList();
  }

  bool _isImageFile(String path) {
    final ext = p.extension(path).toLowerCase().replaceAll('.', '');
    return ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'].contains(ext);
  }
}
