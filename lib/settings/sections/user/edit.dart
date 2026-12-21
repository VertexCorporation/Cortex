part of '../user.dart';

/// A self-contained, stateful widget for the "Edit Profile" dialog.
/// It manages its own controllers to prevent lifecycle errors.
class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog();

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shakeController;
  late final TextEditingController _nameController;
  String? _errorText;

  final RegExp _usernameRegExp = RegExp(r'^[a-zA-Z0-9_]{3,20}$');

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    // Initialize the controller here, using context.read for one-time access.
    final initialUsername =
        context.read<SettingsGeneralProvider>().userData?['username']
            as String? ??
        '';
    _nameController = TextEditingController(text: initialUsername);
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleUpdate() async {
    // Before any async gaps, get all necessary providers and localizations.
    final actionProvider = context.read<SettingsActionProvider>();
    final generalProvider = context.read<SettingsGeneralProvider>();
    final appLocalizations = AppLocalizations.of(context)!;
    final navigator = Navigator.of(context);

    final newName = _nameController.text.trim();
    final currentName = generalProvider.userData?['username'] as String? ?? '';

    if (!_usernameRegExp.hasMatch(newName)) {
      setState(() => _errorText = appLocalizations.invalidUsernameCharacters);
      _shakeController.forward(from: 0);
      return;
    }
    if (newName.toLowerCase() == currentName.toLowerCase()) {
      navigator.pop();
      return;
    }

    try {
      await actionProvider.updateUsername(context, newName);
      // Data is refreshed by the provider, but we pop the main screen
      // to ensure the UI fully reflects the changes upon re-entry.
      if (mounted) {
        navigator.pop(); // Pop the dialog
        navigator.pop(); // Pop the SettingsScreen
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString());
      _shakeController.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final busy = context.watch<SettingsActionProvider>().isUpdatingUsername;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShakeWidget(
          controller: _shakeController,
          child: CountedField(
            controller: _nameController,
            limit: 20,
            child: TextField(
              controller: _nameController,
              maxLength: 20,
              enabled: !busy,
              decoration: InputDecoration(
                counterText: '',
                hintText: l.username,
                errorText: _errorText,
              ),
            ),
          ),
        ),
        SheetBusy(busy),
        PanelButton(l.save, busy ? null : _handleUpdate),
      ],
    );
  }
}
