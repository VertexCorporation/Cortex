import 'package:cortex/brand/icon.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../chat/providers/memory.dart';
import '../../glass.dart';
import '../../l10n/app_localizations.dart';
import '../../sheet.dart';
import '../../theme.dart';
import '../widgets/panel.dart';

class PersonalizationSection extends StatelessWidget {
  const PersonalizationSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final memory = context.watch<UserMemoryProvider>();
    return SettingGroup([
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
    ]);
  }
}

class _Memories extends StatelessWidget {
  const _Memories(this.memory);
  final UserMemoryProvider memory;

  @override
  Widget build(BuildContext context) {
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
            if (entries.isEmpty)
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
    final l = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.custom ? l.prefInstructionsHint : l.prefMemoryHint,
          style: TextStyle(color: AppColors.quinaryColor),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: controller,
          minLines: 4,
          maxLines: 8,
          maxLength: widget.custom ? null : UserMemoryProvider.memoryCharLimit,
          onChanged: (_) => setState(() => error = null),
          decoration: InputDecoration(
            filled: true,
            fillColor: CortexGlass.fill,
            errorText: error,
            hintText: widget.custom ? l.prefExampleCustom : l.prefExampleMemory,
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
