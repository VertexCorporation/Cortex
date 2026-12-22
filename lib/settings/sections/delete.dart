import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../cache.dart';
import '../../chat/services/storage.dart';
import '../../l10n/app_localizations.dart';
import '../../notifications/introvert.dart';
import '../../sheet.dart';
import '../../theme.dart';
import '../providers/general.dart';
import '../services/recent_auth.dart';
import '../services/auth.dart';
import '../providers/actions.dart';
import '../widgets/panel.dart';

class DeleteSection extends StatelessWidget {
  final bool isFromActiveChat;
  const DeleteSection({super.key, this.isFromActiveChat = false});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final general = context.watch<SettingsGeneralProvider>();
    final l = AppLocalizations.of(context)!;
    if (isFromActiveChat) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          l.deleteAllConversationsDisabledInfo,
          style: TextStyle(color: AppColors.quinaryColor),
        ),
      );
    }
    Widget action(bool account) => Material(
      color: const Color(0x18e25353),
      borderRadius: BorderRadius.circular(23),
      clipBehavior: Clip.antiAlias,
      child: SettingRow(
        account ? l.deleteAccount : l.deleteAllConversationsButton,
        () => showPreferencePanel<void>(
          context,
          account ? l.deleteAccount : l.deleteAllConversationsConfirmTitle,
          (_) => _Confirm(account),
        ),
        danger: true,
        icon: account
            ? Icons.person_remove_outlined
            : Icons.delete_outline_rounded,
      ),
    );
    return Column(
      children: [
        action(false),
        if (!general.isAnonymous && general.hasInternet) ...[
          const SizedBox(height: 12),
          action(true),
        ],
      ],
    );
  }
}

class _Confirm extends StatefulWidget {
  const _Confirm(this.account);
  final bool account;
  @override
  State<_Confirm> createState() => _ConfirmState();
}

class _ConfirmState extends State<_Confirm> {
  bool busy = false;
  String word = '';
  String? accountUid;
  @override
  void initState() {
    super.initState();
    if (widget.account) {
      accountUid = context.read<AuthService>().currentUser?.uid;
    }
  }

  String? error;
  Future<void> submit() async {
    if (word.trim() != 'VERTEX' || busy) return;
    final l = AppLocalizations.of(context)!;
    final notifications = context.read<IntrovertNotificationService>();
    setState(() => busy = true);
    try {
      if (widget.account) {
        final uid = accountUid;
        if (uid == null ||
            !await RecentAuth.confirm(context, uid) ||
            !mounted) {
          return;
        }
        await context.read<SettingsActionProvider>().deleteAccount(
          context,
          uid,
        );
        return;
      }
      final any = await ChatStorageService.hasAnyConversations();
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (any) {
        await ChatStorageService.deleteAllConversations();
        CacheService.invalidateConversationCache();
      }
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context);
      notifications.showNotification(
        message: any ? l.allConversationsDeleted : l.noConversationsToDelete,
        type: any ? NotificationType.success : NotificationType.error,
      );
    } catch (_) {
      if (mounted) setState(() => error = l.anErrorOccurred);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetBusy(busy),
        Text(
          widget.account
              ? l.confirmDeleteAccount
              : l.deleteAllConversationsConfirmMessage,
        ),
        const SizedBox(height: 16),
        TextField(
          enabled: !busy,
          autocorrect: false,
          enableSuggestions: false,
          onChanged: (v) => setState(() => word = v),
          decoration: InputDecoration(
            labelText: l.confirmWord,
            errorText: error,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        PanelButton(
          widget.account ? l.deleteAccount : l.deleteAll,
          busy || word.trim() != 'VERTEX' ? null : submit,
          danger: true,
        ),
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
      ],
    );
  }
}
