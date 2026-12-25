part of '../new.dart';

extension _ModelCreationProviderSave on ModelCreationProvider {
  Future<bool> _saveSaveRoleplayModel(BuildContext context) async {
    if (!isCreateSaveEnabled) return false;

    _isSaving = true;
    _publishChanges();

    final localizations = AppLocalizations.of(context)!;
    final notificationService =
        Provider.of<IntrovertNotificationService>(context, listen: false);
    final internetService = InternetService();
    final user = _auth.currentUser;

    if (!internetService.currentStatus || user == null) {
      notificationService.showNotification(
          message: localizations.noInternetConnection,
          type: NotificationType.error);
      _isSaving = false;
      _publishChanges();
      return false;
    }

    final modelId = 'self_${user.uid}_${DateTime.now().millisecondsSinceEpoch}';
    final imageForModeration = _pickedImage;
    bool serverAuthorized = false;

    try {
      final base64Image = await _imageFileToBase64(imageForModeration);
      await _authorizeServerModelCreation(
        modelType: 'roleplay',
        name: nameController.text.trim(),
        summary: summaryController.text.trim(),
        description: modelExplanationController.text.trim(),
        prompt: aiPromptController.text.trim(),
        base64Image: base64Image,
        clientModelId: modelId,
      );
      serverAuthorized = true;

      String? permanentImagePath;
      if (imageForModeration != null) {
        try {
          final appDocsDir = await getApplicationDocumentsDirectory();
          final userModelsDir =
              Directory(p.join(appDocsDir.path, 'user_models', modelId));

          if (!await userModelsDir.exists()) {
            await userModelsDir.create(recursive: true);
          }
          final fileName = p.basename(imageForModeration.path);
          final permanentFile = await imageForModeration
              .copy(p.join(userModelsDir.path, fileName));
          permanentImagePath = permanentFile.path;
        } catch (e) {
          permanentImagePath = imageForModeration.path;
        }
      }

      final Map<String, dynamic> modelData = {
        'id': modelId,
        'title': nameController.text.trim(),
        'summary': summaryController.text.trim(),
        'description': modelExplanationController.text.trim(),
        'role': aiPromptController.text.trim(),
        'baseModelId': _selectedBaseModelId,
        'imagePath': permanentImagePath,
        'type': 'roleplay',
        'category': 'self',
        'producer': '_USER_',
        'createdAt': DateTime.now().toIso8601String(),
      };

      await _dbHelper.insert(
        'models',
        {
          'id': modelId,
          'producer': modelData['producer'],
          'title': modelData['title'],
          'is_server_side': 0,
          'type': modelData['type'],
          'raw_json': json.encode(modelData),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
        userId: user.uid,
      );

      _modelService.addModelToEntityCache(
          ModelEntity.fromMap(modelData, localizations.localeName));
      notificationService.showNotification(
          message: localizations.modelCreatedSuccess,
          type: NotificationType.success);
      clearCreateForm();

      return true;
    } catch (e) {
      if (serverAuthorized) {
        await _rollbackServerModelCreation('roleplay');
      }
      if (e is FirebaseFunctionsException) {
        final errorMessage = _modelCreationErrorMessage(e, localizations);
        if (e.code == 'permission-denied') {
          nameShakeController.forward(from: 0.0);
        }
        notificationService.showNotification(
            message: errorMessage, type: NotificationType.error);
        return false;
      }
      notificationService.showNotification(
          message: localizations.errorCreatingModel,
          type: NotificationType.error);
      return false;
    } finally {
      _isSaving = false;
      _publishChanges();
    }
  }

  Future<bool> _saveSaveOfflineModel(BuildContext context) async {
    if (!isAddSaveEnabled) return false;

    final localizations = AppLocalizations.of(context)!;
    final notificationService =
        Provider.of<IntrovertNotificationService>(context, listen: false);
    final internetService = InternetService();
    final user = _auth.currentUser;

    if (user == null) return false;

    if (!internetService.currentStatus) {
      notificationService.showNotification(
          message: localizations.noInternetConnection,
          type: NotificationType.error);
      return false;
    }

    if (_subscriptionTier != SubscriptionTier.ultra) {
      notificationService.showNotification(
          message: localizations.ultraFeatureOnly,
          type: NotificationType.error);
      return false;
    }

    _isSaving = true;
    _publishChanges();

    bool serverAuthorized = false;

    try {
      final modelId =
          'local_${user.uid}_${DateTime.now().millisecondsSinceEpoch}';
      final imageForModeration = _pickedImage;
      final base64Image = await _imageFileToBase64(imageForModeration);

      await _authorizeServerModelCreation(
        modelType: 'offline',
        name: nameController.text.trim(),
        summary: summaryController.text.trim(),
        description: modelExplanationController.text.trim(),
        base64Image: base64Image,
        clientModelId: modelId,
      );
      serverAuthorized = true;

      final appDocsDir = await getApplicationDocumentsDirectory();
      final userModelsDir =
          Directory(p.join(appDocsDir.path, 'user_models', modelId));
      await userModelsDir.create(recursive: true);

      final ggufFileName = p.basename(_ggufFile!.path);
      final permanentGgufFile =
          await _ggufFile!.copy(p.join(userModelsDir.path, ggufFileName));

      String? permanentImagePath;
      if (imageForModeration != null) {
        final imageFileName = p.basename(imageForModeration.path);
        final permanentImageFile = await imageForModeration
            .copy(p.join(userModelsDir.path, imageFileName));
        permanentImagePath = permanentImageFile.path;
      }

      final Map<String, dynamic> modelData = {
        'id': modelId,
        'title': nameController.text.trim(),
        'summary': summaryController.text.trim(),
        'description': modelExplanationController.text.trim(),
        'imagePath': permanentImagePath,
        'ggufPath': permanentGgufFile.path,
        'type': 'offline',
        'category': 'self',
        'producer': '_USER_',
        'createdAt': DateTime.now().toIso8601String(),
      };

      await _dbHelper.insert(
        'models',
        {
          'id': modelId,
          'producer': modelData['producer'],
          'title': modelData['title'],
          'is_server_side': 0,
          'type': modelData['type'],
          'raw_json': json.encode(modelData),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
        userId: user.uid,
      );

      _modelService.addModelToEntityCache(
          ModelEntity.fromMap(modelData, localizations.localeName));
      notificationService.showNotification(
          message: localizations.modelCreatedSuccess,
          type: NotificationType.success);
      clearAddForm();
      return true;
    } catch (e) {
      if (serverAuthorized) {
        await _rollbackServerModelCreation('offline');
      }
      if (e is FirebaseFunctionsException) {
        notificationService.showNotification(
            message: _modelCreationErrorMessage(e, localizations),
            type: NotificationType.error);
        return false;
      }
      notificationService.showNotification(
          message: localizations.errorCreatingModel,
          type: NotificationType.error);
      return false;
    } finally {
      _isSaving = false;
      _publishChanges();
    }
  }
}
