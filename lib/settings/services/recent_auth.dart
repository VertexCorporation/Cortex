import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../sheet.dart';
import '../widgets/panel.dart';

/// Keep the UID selected before confirmation through the whole operation.
class RecentAuth {
  static Future<bool> confirm(BuildContext context, String? expectedUid) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != expectedUid || user.isAnonymous) {
      throw FirebaseAuthException(code: 'user-mismatch');
    }
    bool active() =>
        context.mounted && FirebaseAuth.instance.currentUser?.uid == user.uid;
    final providers = user.providerData.map((e) => e.providerId).toSet();
    if (providers.contains('password') && user.email != null) {
      final l = AppLocalizations.of(context)!;
      final credential = await showPreferencePanel<AuthCredential>(
        context,
        l.verifyAgain,
        (_) => PasswordChallenge(user.email!),
      );
      if (credential == null || !active()) return false;
      await user.reauthenticateWithCredential(credential);
    } else if (providers.contains('google.com')) {
      await user.reauthenticateWithProvider(
        GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}),
      );
    } else if (providers.contains('apple.com')) {
      await user.reauthenticateWithProvider(AppleAuthProvider());
    } else {
      throw FirebaseAuthException(code: 'requires-recent-login');
    }
    if (!active()) return false;
    await user.getIdToken(true);
    return active();
  }
}

class PasswordChallenge extends StatefulWidget {
  const PasswordChallenge(this.email, {super.key});
  final String email;
  @override
  State<PasswordChallenge> createState() => _PasswordChallengeState();
}

class _PasswordChallengeState extends State<PasswordChallenge> {
  final password = TextEditingController();
  @override
  void dispose() {
    password.clear();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: password,
          autofocus: true,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          enableIMEPersonalizedLearning: false,
          decoration: InputDecoration(labelText: l.password),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: password,
          builder: (ctx, v, _) => PanelButton(
            l.confirm,
            v.text.isEmpty
                ? null
                : () {
                    if (ModalRoute.of(context)?.isCurrent != true) return;
                    final credential = EmailAuthProvider.credential(
                      email: widget.email,
                      password: password.text,
                    );
                    password.clear();
                    Navigator.pop(context, credential);
                  },
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
      ],
    );
  }
}
