import 'package:cortex/brand/icon.dart';

import 'dart:async';

import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/chat/providers/memory.dart';
import 'package:cortex/chat/services/voice.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/notifications/call_policy.dart';
import 'package:cortex/notifications/preferences.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'voice.dart' show voiceAllowanceExhausted;

/// Mounted only while the composer can offer voice mode.
class CallInvitation extends StatefulWidget {
  const CallInvitation({
    super.key,
    required this.child,
    required this.answer,
    required this.available,
  });
  final Widget child;
  final Future<void> Function(String) answer;
  final bool available;
  @override
  State<CallInvitation> createState() => _CallInvitationState();
}

class _CallInvitationState extends State<CallInvitation>
    with WidgetsBindingObserver {
  Timer? timer;
  DialogRoute<bool>? invitation;
  bool checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    schedule();
  }

  void schedule() {
    timer?.cancel();
    timer = Timer(const Duration(seconds: 30), check);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    timer?.cancel();
    if (state == AppLifecycleState.resumed) {
      schedule();
    } else {
      dismiss();
    }
  }

  void dismiss() {
    final route = invitation;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (invitation != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => dismiss());
    }
    super.dispose();
  }

  bool get foreground =>
      mounted &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  bool ready(String uid) {
    if (!foreground ||
        !widget.available ||
        !TickerMode.valuesOf(context).enabled ||
        ModalRoute.of(context)?.isCurrent != true ||
        FirebaseAuth.instance.currentUser?.uid != uid ||
        !context.read<InternetProvider>().isConnected ||
        !Pref.read.enabled ||
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
        FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<EditableText>() !=
            null) {
      return false;
    }
    final input = context.read<InputProvider>();
    final chat = context.read<ConversationProvider>();
    final voice = context.read<VoiceService>();
    return !input.isEditingMode &&
        !input.isVoiceRecording &&
        !input.isVoiceModeActive &&
        !input.hasAttachments &&
        !chat.isWaitingForResponse &&
        chat.messages.isEmpty &&
        !voice.isSessionActive &&
        voice.state == VoiceState.idle &&
        !voiceAllowanceExhausted(voice, context.read<UserProvider?>());
  }

  Future<void> check() async {
    if (checking || !foreground) return;
    checking = true;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      final calls = CallPolicy(await SharedPreferences.getInstance(), uid);
      if (!calls.due(DateTime.now()) || !ready(uid)) return;
      final notice = await NoticePolicy.read(uid);
      final now = DateTime.now();
      if (!notice.permits(now) || !ready(uid) || !await calls.reserve(now)) {
        return;
      }
      if (!mounted || !ready(uid) || !calls.enabled) return;
      final route = DialogRoute<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const IncomingCallScreen(),
      );
      invitation = route;
      final timeout = Timer(const Duration(seconds: 25), dismiss);
      final auth = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user?.uid != uid) dismiss();
      });
      bool accepted = false;
      try {
        accepted =
            await Navigator.of(context, rootNavigator: true).push(route) ==
            true;
      } finally {
        timeout.cancel();
        invitation = null;
        await auth.cancel();
      }
      if (!mounted ||
          !accepted ||
          !ready(uid) ||
          !calls.enabled ||
          !notice.permits(DateTime.now())) {
        return;
      }
      final l = AppLocalizations.of(context)!;
      final memory = context.read<UserMemoryProvider?>();
      // Select a topic locally. Never read private memory entries out loud.
      final goals =
          memory?.profile.elementAtOrNull(3)?.trim().isNotEmpty == true;
      await widget.answer(goals ? l.callGoals : l.callHello);
    } catch (error) {
      debugPrint('Cortex call unavailable: ${error.runtimeType}');
    } finally {
      checking = false;
      if (foreground) schedule();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class IncomingCallScreen extends StatelessWidget {
  const IncomingCallScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    Widget action(bool accept, String label) => Flexible(
      child: TextButton(
        onPressed: () => Navigator.of(context).pop(accept),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: accept
                  ? const Color(0xff147745)
                  : const Color(0xffc32c39),
              child: VertexIcon(
                accept ? Icons.call : Icons.call_end,
                size: 30,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            ),
          ],
        ),
      ),
    );
    return Dialog.fullscreen(
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/cortexlogo.png',
                        width: 96,
                        height: 96,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Cortex',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      Text(l.callIncoming),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      action(false, l.callDecline),
                      action(true, l.callAnswer),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
