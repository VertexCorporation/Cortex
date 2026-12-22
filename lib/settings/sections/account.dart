import 'package:cortex/settings/widgets/account_field.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/settings/widgets/panel.dart';

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../initialization.dart';
import '../../l10n/app_localizations.dart';
import '../../main.dart' show navigatorKey;
import '../../navigation.dart';
import '../../server/user.dart';
import '../../sheet.dart';

/// Only remember identifiers. Authentication is always handled by Firebase.
const _store = FlutterSecureStorage();
const _key = 'cortex.account.identifiers.v1';

class AccountPanel extends StatefulWidget {
  const AccountPanel({super.key});
  @override
  State<AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends State<AccountPanel> {
  final account = FirebaseAuth.instance.currentUser!;
  bool busy = false;
  String? status;
  List<String> emails = [];
  Map<String, dynamic> profiles = {};
  Future<void> persistAccounts() async {
    profiles.removeWhere((id, _) => !emails.contains(id));
    await _store.write(key: '$_key.profiles', value: jsonEncode(profiles));
    await _store.write(key: _key, value: jsonEncode(emails));
  }

  bool get active =>
      mounted && account.uid == FirebaseAuth.instance.currentUser?.uid;
  @override
  void initState() {
    super.initState();
    remember();
  }

  Future<void> remember() async {
    try {
      final existing = List<String>.from(
        jsonDecode(await _store.read(key: _key) ?? '[]'),
      );
      profiles = Map<String, dynamic>.from(
        jsonDecode(await _store.read(key: '$_key.profiles') ?? '{}'),
      );
      if (!active) return;
      final current = FirebaseAuth.instance.currentUser!;
      final email = current.email;
      if (email != null) {
        existing.removeWhere(
          (e) => e != email && profiles[e]?['uid'] == account.uid,
        );
        profiles[email] = {
          'uid': account.uid,
          'name': current.displayName,
          'photo': current.photoURL,
        };
      }
      emails = {?email, ...existing}.take(12).toList();
      await persistAccounts();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => emails = []);
    }
  }

  Future<void> run(Future<void> Function() work) async {
    if (busy || !active) return;
    final l = AppLocalizations.of(context)!;
    setState(() {
      busy = true;
      status = null;
    });
    try {
      await work();
      if (active) {
        await account.reload();
        if (mounted && active) {
          await remember();
          if (!mounted || !active) return;
          await context.read<UserProvider>().fetchInitialData(
            FirebaseAuth.instance.currentUser!,
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      status = e.code == 'requires-recent-login'
          ? l.verifyAgain
          : e.code == 'invalid-email'
          ? l.invalidEmail
          : l.requestFailed;
    } catch (_) {
      status = l.requestFailed;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  final input = TextEditingController();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> edit(bool email) async {
    final l = AppLocalizations.of(context)!;
    String value = (email ? account.email : account.displayName) ?? '';
    input.text = value;
    final result = await showPreferencePanel<String>(
      context,
      email ? l.email : l.displayName,
      (ctx) => Column(
        children: [
          AccountField(
            controller: input,
            label: email ? l.email : l.displayName,
            kind: email ? AccountFieldKind.email : AccountFieldKind.text,
            enabled: true,
            autofocus: true,
            maxLength: email ? 254 : 60,
            changed: () => value = input.text.trim(),
          ),
          PanelButton(l.save, () {
            if (value.isNotEmpty) Navigator.pop(ctx, value);
          }),
        ],
      ),
    );

    if (result == null || !active) return;
    if (email) {
      try {
        await account.verifyBeforeUpdateEmail(result);
      } on FirebaseAuthException catch (e) {
        if (e.code != 'requires-recent-login' || !mounted || !active) rethrow;
        final methods = account.providerData.map((p) => p.providerId).toSet();
        final currentEmail = account.email;
        if (methods.contains('password') && currentEmail != null) {
          String secret = '';
          final ok = await showPreferencePanel<bool>(
            context,
            l.verifyAgain,
            (ctx) => Column(
              children: [
                TextField(
                  autofocus: true,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: InputDecoration(labelText: l.password),
                  onChanged: (text) => secret = text,
                ),
                PanelButton(l.confirm, () => Navigator.pop(ctx, true)),
              ],
            ),
          );
          if (ok != true || !active) return;
          await account.reauthenticateWithCredential(
            EmailAuthProvider.credential(email: currentEmail, password: secret),
          );
        } else if (methods.contains('google.com') ||
            methods.contains('apple.com')) {
          await account.reauthenticateWithProvider(
            methods.contains('google.com')
                ? GoogleAuthProvider()
                : AppleAuthProvider(),
          );
        } else {
          rethrow;
        }
        if (!active) return;
        await account.verifyBeforeUpdateEmail(result);
      }
      status = l.pleaseCheckYourEmail;
    } else {
      await account.updateDisplayName(result);
    }
  }

  Future<void> picture(ImageSource? source) async {
    String? encoded;
    if (source != null) {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (file == null || !active) return;
      final bytes = await file.readAsBytes();
      if (!mounted || !active) return;
      final l = AppLocalizations.of(context)!;
      double zoom = 1;
      var position = const Offset(.5, .5);
      final accepted = await showPreferencePanel<bool>(
        context,
        l.photoSource,
        (ctx) => StatefulBuilder(
          builder: (ctx, refresh) => Column(
            children: [
              LayoutBuilder(
                builder: (context, c) {
                  final size = math.min(240.0, c.maxWidth);
                  return GestureDetector(
                    onPanUpdate: (details) => refresh(() {
                      position = Offset(
                        (position.dx - details.delta.dx / size).clamp(0, 1),
                        (position.dy - details.delta.dy / size).clamp(0, 1),
                      );
                    }),
                    child: ClipOval(
                      child: SizedBox.square(
                        dimension: size,
                        child: Transform.scale(
                          scale: zoom,
                          alignment: Alignment(
                            position.dx * 2 - 1,
                            position.dy * 2 - 1,
                          ),
                          child: Image.memory(
                            bytes,
                            fit: BoxFit.cover,
                            alignment: Alignment(
                              position.dx * 2 - 1,
                              position.dy * 2 - 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              Slider(
                value: zoom,
                min: 1,
                max: 3,
                onChanged: (v) => refresh(() => zoom = v),
              ),
              PanelButton(l.save, () => Navigator.pop(ctx, true)),
            ],
          ),
        ),
      );
      if (accepted != true || !active) return;
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          final recorder = ui.PictureRecorder();
          final side = math.min(image.width, image.height) / zoom;
          Canvas(recorder).drawImageRect(
            image,
            Rect.fromCenter(
              center: Offset(
                side / 2 + (image.width - side) * position.dx,
                side / 2 + (image.height - side) * position.dy,
              ),
              width: side,
              height: side,
            ),
            const Rect.fromLTWH(0, 0, 256, 256),
            Paint()..filterQuality = FilterQuality.high,
          );
          final pic = recorder.endRecording();
          final scaled = await pic.toImage(256, 256);
          pic.dispose();
          try {
            encoded = base64Encode(
              (await scaled.toByteData(format: ui.ImageByteFormat.png))!.buffer
                  .asUint8List(),
            );
          } finally {
            scaled.dispose();
          }
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    }
    if (!mounted || !active) return;
    if (source == null) {
      final l = AppLocalizations.of(context)!;
      final yes = await showPreferencePanel<bool>(
        context,
        l.removePhotoTitle,
        (ctx) => PanelButton(l.remove, () => Navigator.pop(ctx, true)),
      );
      if (yes != true || !active) return;
    }
    await FirebaseFunctions.instanceFor(region: 'europe-west1')
        .httpsCallable('updateCortexAvatar')
        .call({'png': encoded, 'uid': account.uid});
  }

  Future<void> switchTo(String? email) async {
    final l = AppLocalizations.of(context)!;
    final yes = await showPreferencePanel<bool>(
      context,
      l.switchUser,
      (ctx) => Column(
        children: [
          Text(l.logoutConfirmationTitle),
          PanelButton(l.confirm, () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (yes != true || !mounted || !active) return;
    final init = context.read<AppInitializer>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    await init.signOut();
    final ctx = navigatorKey.currentContext;
    if (ctx != null &&
        ctx.mounted &&
        FirebaseAuth.instance.currentUser?.isAnonymous != false) {
      await openLoginSheet(ctx, email: email);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !active) return const SizedBox.shrink();
    String methodName(String id) => switch (id) {
      'google.com' => 'Google',
      'apple.com' => 'Apple',
      'password' => l.password,
      _ => id,
    };
    final methods = user.providerData.map((p) => p.providerId).toSet();
    final created = user.metadata.creationTime?.toLocal();
    return AbsorbPointer(
      absorbing: busy,
      child: Column(
        children: [
          SheetBusy(busy),
          if (status != null) Text(status!),
          CircleAvatar(
            radius: 36,
            foregroundImage: user.photoURL == null
                ? null
                : NetworkImage(user.photoURL!),
            child: const VertexIcon(Icons.person_outline),
          ),
          Wrap(
            children: [
              IconButton(
                tooltip: l.actionGallery,
                onPressed: () => run(() => picture(ImageSource.gallery)),
                icon: const VertexIcon(Icons.photo_library_outlined),
              ),
              IconButton(
                tooltip: l.actionCamera,
                onPressed: () => run(() => picture(ImageSource.camera)),
                icon: const VertexIcon(Icons.camera_alt_outlined),
              ),
              if (user.photoURL != null)
                IconButton(
                  tooltip: l.remove,
                  onPressed: () => run(() => picture(null)),
                  icon: const VertexIcon(Icons.delete_outline),
                ),
            ],
          ),
          ListTile(
            leading: const VertexIcon(Icons.person_outline, size: 20),
            title: Text(l.displayName),
            subtitle: Text(user.displayName ?? '—'),
            onTap: () => run(() => edit(false)),
          ),
          ListTile(
            leading: const VertexIcon(Icons.mail_outline, size: 20),
            title: Text(l.email),
            subtitle: Text(user.email ?? '—'),
            onTap: () => run(() => edit(true)),
          ),
          if (created != null)
            ListTile(
              leading: const VertexIcon(
                Icons.calendar_today_outlined,
                size: 20,
              ),
              title: Text(l.createdOn),
              subtitle: Text(
                MaterialLocalizations.of(context).formatFullDate(created),
              ),
            ),
          const SizedBox(height: 20),
          Text(l.loginMethods),
          for (final id in {
            'google.com',
            'apple.com',
            ...methods.where((id) => id != 'password'),
            if (methods.contains('password')) 'password',
          })
            ListTile(
              title: Text(methodName(id)),
              trailing: IconButton(
                icon: VertexIcon(
                  methods.contains(id) ? Icons.link_off : Icons.link,
                ),
                onPressed: methods.contains(id) && methods.length < 2
                    ? null
                    : () => run(() async {
                        if (methods.contains(id)) {
                          final ok = await showPreferencePanel<bool>(
                            context,
                            methodName(id),
                            (ctx) => Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  l.unlinkExplanation(
                                    methodName(id),
                                    methods
                                        .where((m) => m != id)
                                        .map(methodName)
                                        .join(', '),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                PanelButton(
                                  l.remove,
                                  () => Navigator.pop(ctx, true),
                                ),
                              ],
                            ),
                          );
                          if (ok == true && active) {
                            await user.reload();
                            final current = FirebaseAuth.instance.currentUser;
                            if (active &&
                                current != null &&
                                current.uid == user.uid &&
                                current.providerData
                                    .map((p) => p.providerId)
                                    .toSet()
                                    .containsAll(methods) &&
                                methods.length > 1) {
                              await current.unlink(id);
                            } else if (active) {
                              status = l.requestFailed;
                            }
                          }
                        } else {
                          await user.linkWithProvider(
                            id == 'google.com'
                                ? GoogleAuthProvider()
                                : AppleAuthProvider(),
                          );
                        }
                      }),
              ),
            ),
          const SizedBox(height: 20),
          Text(l.switchUser),
          for (final email in emails)
            ListTile(
              leading: CircleAvatar(
                foregroundImage: switch (profiles[email]?['photo']) {
                  final String url when url.startsWith('https://') =>
                    NetworkImage(url),
                  _ => null,
                },
                child: const VertexIcon(Icons.person_outline),
              ),
              title: Text(profiles[email]?['name'] as String? ?? email),
              subtitle: profiles[email]?['name'] == null ? null : Text(email),
              onTap: email == user.email ? null : () => switchTo(email),
              trailing: email == user.email
                  ? const VertexIcon(Icons.check)
                  : IconButton(
                      icon: const VertexIcon(Icons.close),
                      onPressed: () async {
                        setState(() => emails.remove(email));
                        await persistAccounts();
                      },
                    ),
            ),
          ListTile(
            leading: const VertexIcon(Icons.person_add_outlined),
            title: Text(l.add),
            onTap: () => switchTo(null),
          ),
        ],
      ),
    );
  }
}
