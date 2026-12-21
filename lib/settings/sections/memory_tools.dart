import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../brand/icon.dart';
import '../../theme.dart';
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
        icon: Icons.download_outlined,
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
  late final int ticket;
  @override
  void initState() {
    super.initState();
    ticket = widget.memory.generation;
  }

  bool busy = false, copied = false;
  String? message;
  List<String> rows = [];
  int skipped = 0;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void updateRows(String raw) => setState(() {
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    message = null;
    try {
      inspect(raw);
    } on FormatException {
      rows = [];
      skipped = 0;
      message = raw.length > 12000
          ? (tr
                ? 'Lütfen metni 12.000 karakterin altına indir.'
                : 'Shorten the text to 12,000 characters.')
          : tr
          ? 'Her satıra bir bilgi yapıştır.'
          : 'Paste one fact per line.';
    }
  });

  void inspect(String raw) {
    if (raw.length > 12000) throw const FormatException();
    final existing = widget.memory.memoryList.toSet();
    final unique = <String>{};
    var count = 0;
    final bullet = RegExp(r'^\s*(?:[-*•]|\d+[.)])\s+');
    for (final s
        in const LineSplitter()
            .convert(raw)
            .where((s) => !s.trimLeft().startsWith('```'))
            .map((line) => line.replaceFirst(bullet, ''))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)) {
      count++;
      if (!existing.contains(s) &&
          s.length <= UserMemoryProvider.memoryCharLimit &&
          PromptFirewall.inspect(s).action == FirewallAction.allow) {
        unique.add(s);
      }
    }
    rows = unique.toList();
    skipped = count - rows.length;
  }

  Future<void> save() async {
    final m = widget.memory;
    final l = AppLocalizations.of(context)!;
    if (ticket != m.generation || !m.ready) {
      setState(() => message = l.requestFailed);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    try {
      final n = await m.importLines(rows);
      if (!mounted) return;
      if (ticket != m.generation) throw StateError('Account changed');
      setState(() {
        message = '${l.memoryAccepted}  $n / $skipped';
        input.clear();
        rows = [];
        skipped = 0;
      });
    } catch (_) {
      if (mounted) setState(() => message = l.requestFailed);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    final m = widget.memory;
    final budget =
        (UserMemoryProvider.memoryCharLimit -
                m.memory.length -
                (m.memory.isEmpty ? 0 : 1))
            .clamp(0, UserMemoryProvider.memoryCharLimit);
    final used = rows.join('\n').length;
    final prompt = tr
        ? 'Benimle ilgili hatırladığın kalıcı bilgileri, hedeflerimi, projelerimi ve yanıt tercihlerini önem sırasına göre özetle. Yalnızca sana söylediğim bilgileri kullan. Tahminleri, hassas verileri ve gizli anahtarları çıkar. Birinci tekil şahısla, başlıksız, her satırda tek bilgi olacak şekilde en fazla $budget karakter düz metin yaz. Hiçbir şey hatırlamıyorsan bunu belirt.'
        : 'Summarize what you remember about my long-term goals, projects, background and response preferences, most important first. Only include facts I shared. Omit guesses, sensitive data and secrets. Write in the first person, one fact per line, plain text without headings, up to $budget characters. Say if you remember nothing.';
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: MediaQuery.sizeOf(context).height * .65,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetBusy(busy),
          Text(
            tr
                ? '1. Bu istemi diğer yapay zekâya gönder'
                : '1. Send this prompt to your other AI',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          SettingGroup([
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: SelectableText(
                prompt,
                style: const TextStyle(height: 1.4, fontSize: 14),
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.action,
                iconColor: AppColors.action,
              ),
              onPressed: budget == 0
                  ? null
                  : () async {
                      try {
                        await Clipboard.setData(ClipboardData(text: prompt));
                        if (mounted) setState(() => copied = true);
                      } catch (_) {
                        if (mounted) setState(() => message = l.requestFailed);
                      }
                    },
              icon: VertexIcon(
                copied ? Icons.check : Icons.copy_rounded,
                size: 18,
              ),
              label: Text(copied ? (tr ? 'Kopyalandı' : 'Copied') : l.copy),
            ),
          ]),
          const SizedBox(height: 22),
          Text(
            tr
                ? '2. Yanıtı yapıştır ve gözden geçir'
                : '2. Paste and review the reply',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Stack(
            children: [
              TextField(
                controller: input,
                enabled: !busy,
                minLines: 4,
                maxLines: 8,
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 56),
                  hintText: tr
                      ? 'Saklamak istemediğin satırları sil.'
                      : 'Remove any lines you don’t want to keep.',
                ),
                onChanged: updateRows,
              ),
              Positioned(
                right: 8,
                bottom: 4,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.action,
                    iconColor: AppColors.action,
                  ),
                  icon: const VertexIcon(Icons.download_rounded, size: 17),
                  label: Text(
                    MaterialLocalizations.of(context).pasteButtonLabel,
                  ),
                  onPressed: busy
                      ? null
                      : () async {
                          try {
                            final text = (await Clipboard.getData(
                              Clipboard.kTextPlain,
                            ))?.text;
                            if (!mounted ||
                                busy ||
                                text == null ||
                                text.isEmpty) {
                              return;
                            }
                            final selection = input.selection;
                            final next = selection.isValid
                                ? input.text.replaceRange(
                                    selection.start,
                                    selection.end,
                                    text,
                                  )
                                : input.text + text;
                            input.value = TextEditingValue(
                              text: next,
                              selection: TextSelection.collapsed(
                                offset: selection.isValid
                                    ? selection.start + text.length
                                    : next.length,
                              ),
                            );
                            updateRows(next);
                          } catch (_) {
                            if (mounted) {
                              setState(() => message = l.requestFailed);
                            }
                          }
                        },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tr
                ? '${rows.length} bilgi · $used / $budget karakter'
                : '${rows.length} facts · $used / $budget characters',
          ),
          if (skipped > 0)
            Text(
              tr
                  ? '$skipped satır tekrarlı, çok uzun veya güvenlik filtresine takıldı.'
                  : '$skipped duplicate, oversized or unsafe lines excluded.',
            ),
          if (used > budget || budget == 0) Text(l.memoryLimitReached),
          if (message != null)
            Semantics(liveRegion: true, child: Text(message!)),
          PanelButton(
            l.save,
            busy || rows.isEmpty || used > budget || rows.length > 200
                ? null
                : save,
          ),
          if (rows.length > 200)
            Text(
              tr
                  ? 'Tek seferde en fazla 200 bilgi ekleyebilirsin.'
                  : 'Import up to 200 facts at a time.',
            ),
        ],
      ),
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
