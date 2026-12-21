import 'memory_archive.dart';

import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../chat/providers/memory.dart';
import '../../chat/services/firewall.dart';
import '../../l10n/app_localizations.dart';
import '../../sheet.dart';
import '../widgets/panel.dart';

class LegacyRestore extends StatelessWidget {
  const LegacyRestore(this.memory, {super.key});
  final UserMemoryProvider memory;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    final label = tr ? 'Eski hafızayı geri yükle' : 'Restore previous memory';
    return SettingRow(label, () async {
      final ticket = memory.generation;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.isAnonymous) return;
      final name = user.email ?? user.displayName ?? user.uid;
      final ok = await showPreferencePanel<bool>(
        context,
        label,
        (ctx) => Column(
          children: [
            Text(
              tr
                  ? 'Bu cihazdaki eski hafıza ve özel talimatların sahibi bilinmiyor. Yalnızca sana aitse $name hesabına ekle. Başka bir hesaba aktarılamaz.'
                  : 'Previous memory and instructions on this device have no account label. Add them to $name only if they belong to you. Other accounts cannot restore them afterwards.',
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.confirm),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel),
            ),
          ],
        ),
      );
      if (ok != true ||
          !context.mounted ||
          user.uid != FirebaseAuth.instance.currentUser?.uid) {
        return;
      }
      try {
        await memory.restoreLegacy(ticket);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l.requestFailed)));
        }
      }
    }, icon: Icons.restore);
  }
}

class MemoryTools extends StatelessWidget {
  const MemoryTools(this.memory, {super.key});
  final UserMemoryProvider memory;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return SettingGroup([
      SwitchListTile(
        title: Text(l.autoMemory),
        value: memory.automatic,
        onChanged: (v) => memory.configure(auto: v),
      ),
      SwitchListTile(
        title: Text(l.pastMemory),
        value: memory.past,
        onChanged: (v) => memory.configure(history: v),
      ),
      SettingRow(
        l.importMemory,
        () => showPreferencePanel<void>(
          context,
          l.importMemory,
          (_) => _Import(memory),
        ),
        icon: Icons.file_open_outlined,
      ),
      if (memory.memoryList.isNotEmpty) ...[
        SettingRow(l.exportMemory, () async {
          final box = context.findRenderObject() as RenderBox;
          final data = utf8.encode(
            jsonEncode({'version': 1, 'memories': memory.memoryList}),
          );
          await SharePlus.instance.share(
            ShareParams(
              files: [XFile.fromData(data, mimeType: 'application/json')],
              fileNameOverrides: ['Cortex.json'],
              sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
            ),
          );
        }, icon: Icons.ios_share),
        SettingRow(l.clearMemory, () async {
          final ticket = memory.generation;
          final ok = await showPreferencePanel<bool>(
            context,
            l.clearMemory,
            (ctx) => Column(
              children: [
                Text(l.clearMemoryConfirm),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l.delete),
                ),
              ],
            ),
          );
          if (ok == true && ticket == memory.generation) {
            await memory.clearMemory();
          }
        }, icon: Icons.delete_outline),
      ],
    ]);
  }
}

class _Import extends StatefulWidget {
  const _Import(this.memory);
  final UserMemoryProvider memory;
  @override
  State<_Import> createState() => _ImportState();
}

class _ImportState extends State<_Import> {
  final input = TextEditingController();
  final picked = <String>{};
  late final int ticket;
  List<String>? entries;
  String? message;
  String? platform;
  int total = 0;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    ticket = widget.memory.generation;
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final m = widget.memory;
    void preview(String text) {
      try {
        final rows = parseFacts(text)
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        final unique = rows
            .where(
              (s) =>
                  s.length <= 2048 &&
                  !m.memoryList.contains(s) &&
                  PromptFirewall.inspect(s).action == FirewallAction.allow,
            )
            .toSet();
        setState(() {
          total = rows.length;
          entries = unique.take(200).toList();
          picked
            ..clear()
            ..addAll(entries!);
          message = '${l.importMemory}  ${picked.length} / ${rows.length}';
        });
      } catch (_) {
        setState(() => message = l.requestFailed);
      }
    }

    return Column(
      children: [
        SheetBusy(busy),
        if (entries == null) ...[
          Wrap(
            spacing: 8,
            children: [
              for (final name in ['Cortex', 'ChatGPT', 'Claude'])
                ChoiceChip(
                  label: Text(name),
                  selected: platform == name,
                  onSelected: (yes) =>
                      setState(() => platform = yes ? name : null),
                ),
            ],
          ),
          Text(
            Localizations.localeOf(context).languageCode == 'tr'
                ? 'TXT, Markdown, hafıza JSON dosyası veya memories.json içeren ZIP (32 MB). Yalnızca sohbet içeren arşivler desteklenmez.'
                : 'TXT, Markdown, memory JSON or a ZIP containing memories.json (32 MB). Chat-only archives are unsupported.',
          ),
          TextField(
            controller: input,
            minLines: 3,
            maxLines: 8,
            decoration: InputDecoration(hintText: l.pasteMemory),
          ),
          TextButton(
            onPressed: () async {
              try {
                final file = (await FilePicker.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: ['json', 'txt', 'md', 'zip'],
                ))?.files.single;
                if (file == null) return;
                final zip = file.name.toLowerCase().endsWith('.zip');
                if (file.size > (zip ? 32000000 : 1000000)) {
                  throw const FormatException();
                }
                final source = File(file.path!);
                final text = zip
                    ? await readMemoryZip(await source.readAsBytes())
                    : await source.readAsString();
                if (mounted) preview(text);
              } catch (_) {
                if (mounted) setState(() => message = l.requestFailed);
              }
            },
            child: Text(l.pickFile),
          ),
          FilledButton(
            onPressed: () => preview(input.text),
            child: Text(l.importMemory),
          ),
        ] else ...[
          for (final text in entries!)
            CheckboxListTile(
              title: Text(text),
              value: picked.contains(text),
              onChanged: busy
                  ? null
                  : (v) => setState(() {
                      if (v == true) {
                        picked.add(text);
                      } else {
                        picked.remove(text);
                      }
                    }),
            ),
          TextButton(
            onPressed: busy
                ? null
                : () => setState(() {
                    entries = null;
                    message = null;
                  }),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: busy || picked.isEmpty
                ? null
                : () async {
                    setState(() => busy = true);
                    final before = m.memoryList.length;
                    try {
                      for (final e in picked) {
                        if (ticket != m.generation) return;
                        await m.addMemory(
                          e,
                          source: 'import',
                          platform: platform,
                        );
                      }
                      final n = m.memoryList.length - before;
                      if (mounted) {
                        setState(() {
                          message = '${l.memoryAccepted}  $n / ${total - n}';
                          entries = null;
                          input.clear();
                        });
                      }
                    } catch (_) {
                      if (mounted) setState(() => message = l.requestFailed);
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
            child: Text(l.save),
          ),
        ],
        if (message != null) Text(message!),
      ],
    );
  }
}

class PersonalProfile extends StatefulWidget {
  const PersonalProfile(this.memory, {super.key});
  final UserMemoryProvider memory;
  @override
  State<PersonalProfile> createState() => _ProfileState();
}

class _ProfileState extends State<PersonalProfile> {
  late final values = List.of(widget.memory.profile);
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final labels = [l.nameLabel, l.jobLabel, l.interestLabel, l.goalLabel];
    return Column(
      children: [
        for (var i = 0; i < 4; i++)
          TextFormField(
            initialValue: values[i],
            maxLength: 160,
            decoration: InputDecoration(labelText: labels[i]),
            onChanged: (v) => values[i] = v.trim(),
          ),
        FilledButton(
          onPressed: () async {
            await widget.memory.configure(values: values);
            if (context.mounted) Navigator.pop(context);
          },
          child: Text(l.save),
        ),
      ],
    );
  }
}
