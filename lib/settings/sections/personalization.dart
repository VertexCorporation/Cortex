import 'package:cortex/counted_field.dart';

import 'cortex_editor.dart';

import 'package:cortex/brand/icon.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../chat/providers/memory.dart';
import '../../glass.dart';
import '../../main.dart' show mainScreenKey;
import '../../axon/inbox/logic/manager.dart';
import '../../library/backend/data/service.dart';
import '../../chat/services/database.dart';

import 'package:firebase_auth/firebase_auth.dart';

import 'memory_tools.dart';
import '../../l10n/app_localizations.dart';
import '../../sheet.dart';
import '../../theme.dart';
import '../widgets/panel.dart';

class PersonalizationSection extends StatelessWidget {
  const PersonalizationSection({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final memory = context.watch<UserMemoryProvider>();
    return SettingGroup([
      if (memory.canRestore) LegacyRestore(memory),
      SettingRow(
        l.identity,
        () => showPreferencePanel<void>(
          context,
          l.identity,
          (_) => PersonalProfile(memory),
        ),
        icon: Icons.badge_outlined,
      ),
      SettingRow(
        l.memoryTitle,
        () => showPreferencePanel<void>(
          context,
          l.memoryTitle,
          (_) => _Memories(memory),
        ),
        icon: Icons.psychology_outlined,
        value: memory.memoryList.isEmpty
            ? null
            : memory.memoryList.length.toString(),
      ),
      SettingRow(
        l.prefCustom,
        () => showPreferencePanel<void>(
          context,
          l.prefCustom,
          (_) => _TextEditor(memory, custom: true),
        ),
        icon: Icons.tune_rounded,
      ),
      SettingRow(
        l.prefStyle,
        () => openPreferences(context, PreferencePage.style, l.prefStyle),
        icon: Icons.text_fields_rounded,
      ),
      const CortexSetting(),
    ]);
  }
}

class _Memories extends StatelessWidget {
  const _Memories(this.memory);
  final UserMemoryProvider memory;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: memory,
      builder: (ctx, _) {
        final entries = List<String>.of(memory.memoryList);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.memoryDescription,
              style: TextStyle(color: AppColors.quinaryColor, height: 1.45),
            ),
            const SizedBox(height: 16),
            if (memory.canRestore) LegacyRestore(memory),
            if (entries.isEmpty && !memory.canRestore)
              SettingGroup([
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l.noMemoryYet,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        l.prefExampleMemory,
                        style: TextStyle(color: AppColors.quinaryColor),
                      ),
                    ],
                  ),
                ),
              ])
            else
              SettingGroup([
                for (final entry in entries)
                  SettingRow(
                    entry,
                    value: switch (memory.details(entry)) {
                      final d? => [
                        switch (d['source']) {
                          'chat' => l.memoryChatSource,
                          'import' =>
                            d['platform'] as String? ?? l.memoryImportSource,
                          _ => l.memoryManual,
                        },
                        if (d['updated'] != null || d['created'] != null)
                          (d['updated'] ?? d['created'])
                              .toString()
                              .split('T')
                              .first,
                      ].join(' · '),
                      _ => null,
                    },
                    () => showPreferencePanel<void>(
                      context,
                      l.prefEditMemory,
                      (_) => _TextEditor(memory, original: entry),
                    ),
                    trailing: VertexIcon(
                      Icons.edit_outlined,
                      size: 18,
                      color: AppColors.quinaryColor,
                    ),
                  ),
              ]),
            const SizedBox(height: 12),
            Text(
              [
                memory.memory.length,
                UserMemoryProvider.memoryCharLimit,
              ].join(' / '),
              textAlign: TextAlign.end,
              style: TextStyle(color: AppColors.quinaryColor),
            ),
            if (memory.isMemoryLimitReached)
              Text(l.memoryLimitReached)
            else
              PanelButton(
                l.prefNewMemory,
                () => showPreferencePanel<void>(
                  context,
                  l.prefNewMemory,
                  (_) => _TextEditor(memory),
                ),
              ),
            const SizedBox(height: 14),
            MemoryTools(memory),
          ],
        );
      },
    );
  }
}

class _TextEditor extends StatefulWidget {
  const _TextEditor(this.memory, {this.original, this.custom = false});
  final UserMemoryProvider memory;
  final String? original;
  final bool custom;

  @override
  State<_TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<_TextEditor> {
  late final controller = TextEditingController(
    text: widget.custom ? widget.memory.customInstruction : widget.original,
  );
  bool saving = false;
  String? error;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> openOrigin(String id) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final language = Localizations.localeOf(context).languageCode;
    final service = context.read<ModelService>();
    final label = AppLocalizations.of(context)!.requestFailed;
    try {
      final db = await DbHelper().db;
      final rows = await db.query(
        'conversations',
        columns: ['id'],
        where: 'id = ? AND ownerUid = ?',
        whereArgs: [id, uid],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Unavailable');
      final manager = await ConversationManager.fromId(
        id,
        langCode: language,
        modelService: service,
      );
      if (manager == null) throw StateError('Unavailable');
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != uid) return;
      Navigator.popUntil(context, (route) => route.isFirst);
      await mainScreenKey.currentState?.openConversation(manager);
    } catch (_) {
      if (mounted) setState(() => error = label);
    }
  }

  Future<void> submit({bool remove = false}) async {
    if (saving) return;
    final l = AppLocalizations.of(context)!;
    final memory = widget.memory;
    final value = controller.text.trim();
    if (!remove && !widget.custom && value.isEmpty) return;
    setState(() => saving = true);
    try {
      if (widget.custom) {
        await memory.updateCustomInstruction(value);
      } else {
        // A reply may have added a memory while the editor was open.
        final entries = List.of(memory.memoryList);
        final index = widget.original == null
            ? -1
            : entries.indexOf(widget.original!);
        if (widget.original != null && index < 0) {
          throw StateError('Memory changed');
        }
        if (remove) {
          await memory.removeMemory(index);
        } else {
          if (index < 0) {
            entries.add(value);
          } else {
            entries[index] = value;
          }
          if (entries.join('\n').length > UserMemoryProvider.memoryCharLimit) {
            setState(() {
              error = l.memoryLimitReached;
              saving = false;
            });
            return;
          }
          if (index < 0) {
            await memory.addMemory(value);
          } else {
            await memory.editMemory(index, value);
          }
        }
      }
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = l.anErrorOccurred;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.custom ? l.prefInstructionsHint : l.prefMemoryHint,
          style: TextStyle(color: AppColors.quinaryColor),
        ),
        const SizedBox(height: 12),
        if (widget.original != null &&
            widget.memory.details(widget.original!)?['chat'] is String)
          TextButton.icon(
            onPressed: () =>
                openOrigin(widget.memory.details(widget.original!)!['chat']),
            label: Text(l.memoryChatSource),
            icon: const VertexIcon(Icons.open_in_new),
          ),
        CountedField(
          controller: controller,
          limit: widget.custom ? null : UserMemoryProvider.memoryCharLimit,
          child: TextField(
            controller: controller,
            minLines: 4,
            maxLines: 8,
            maxLength: widget.custom
                ? null
                : UserMemoryProvider.memoryCharLimit,
            onChanged: (_) => setState(() => error = null),
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: Theme.of(context).inputDecorationTheme.fillColor,
              errorText: error,
              hintText: widget.custom
                  ? l.prefExampleCustom
                  : l.prefExampleMemory,
              hintMaxLines: 4,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide(color: CortexGlass.line),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide(color: AppColors.action),
              ),
            ),
          ),
        ),
        PanelButton(
          l.save,
          saving || (!widget.custom && controller.text.trim().isEmpty)
              ? null
              : () => submit(),
        ),
        if (widget.original != null)
          TextButton(
            onPressed: saving ? null : () => submit(remove: true),
            child: Text(
              l.delete,
              style: TextStyle(color: AppColors.septenaryColor),
            ),
          ),
      ],
    );
  }
}
