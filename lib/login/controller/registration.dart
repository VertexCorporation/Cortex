part of '../controller.dart';

extension _LoginControllerRegistration on LoginController {
  Future<void> _registrationSubmitRegister(
    BuildContext context,
    String username,
    String email,
    String password,
  ) async {
    if (_isLoading) return;

    _clearServerErrors();
    _setLoading(true);

    final result = await _backendService.registerWithEmail(
      context: context,
      username: username,
      email: email,
      password: password,
    );

    if (!(context.mounted)) return;
    final l10n = AppLocalizations.of(context)!;

    switch (result) {
      case RegistrationSuccess():
        AnalyticsService().logRegisterSuccess('email');
        await _finish(context);
        break;
      case RegistrationUsernameTaken():
        onRejected?.call();
        _registerUsernameError = l10n.usernameTaken;
        registerUsernameShakeController.forward(from: 0);
        _setLoading(false);
        break;
      case RegistrationInvalidUsername():
        onRejected?.call();
        _registerUsernameError = l10n.invalidUsernameFormat;
        registerUsernameShakeController.forward(from: 0);
        _setLoading(false);
        break;
      case RegistrationEmailInUse():
        onRejected?.call();
        _registerEmailError = l10n.emailAlreadyInUse;
        registerEmailShakeController.forward(from: 0);
        _setLoading(false);
        break;
      case RegistrationWeakPassword():
        onRejected?.call();
        _registerPasswordError = l10n.weakPassword;
        registerPasswordShakeController.forward(from: 0);
        _setLoading(false);
        break;
      case RegistrationNetworkError():
        _registerPasswordError = l10n.noInternetConnection;
        onRejected?.call();
        _setLoading(false);
        break;
      case RegistrationUnknownError():
        _registerPasswordError = l10n.authError;
        onRejected?.call();
        AnalyticsService().logRegisterFailure('email', 'unknown_error');
        _setLoading(false);
        break;
    }
  }

  Future<void> _registrationSubmitUpgrade(
    BuildContext context,
    String username,
    String email,
    String password,
  ) async {
    if (_isLoading) return;

    _clearServerErrors();
    _setLoading(true);

    final result = await _backendService.linkAnonymousWithEmail(
      context: context,
      username: username,
      email: email,
      password: password,
    );

    if (!(context.mounted)) return;
    final l10n = AppLocalizations.of(context)!;

    switch (result) {
      case RegistrationSuccess():
        CacheService.invalidate(CacheKey.settingsUserData);

        if (context.mounted) {
          await context.read<SettingsGeneralProvider>().refreshData();
        }

        if (context.mounted) {
          await _finish(context);
          _notificationService.showNotification(
            message: l10n.accountLinkedSuccess,
            type: NotificationType.success,
          );
        }
        _setLoading(false); // Here we DO unblock because we popped the dialog, we didn't navigate to a new screen.
        break;
      case RegistrationUsernameTaken():
        onRejected?.call();
        _registerUsernameError = l10n.usernameTaken;
        registerUsernameShakeController.forward(from: 0);
        _setLoading(false);
        break;
      case RegistrationInvalidUsername():
        onRejected?.call();
        _registerUsernameError = l10n.invalidUsernameFormat;
        registerUsernameShakeController.forward(from: 0);
        _setLoading(false);
        break;
      case RegistrationEmailInUse():
        onRejected?.call();
        _registerEmailError = l10n.emailAlreadyInUse;
        registerEmailShakeController.forward(from: 0);
        _setLoading(false);
        break;
      case RegistrationWeakPassword():
        onRejected?.call();
        _registerPasswordError = l10n.weakPassword;
        registerPasswordShakeController.forward(from: 0);
        _setLoading(false);
        break;
      case RegistrationNetworkError():
        _registerPasswordError = l10n.noInternetConnection;
        onRejected?.call();
        _setLoading(false);
        break;
      case RegistrationUnknownError():
        _registerPasswordError = l10n.authError;
        onRejected?.call();
        _setLoading(false);
        break;
    }
  }
}
