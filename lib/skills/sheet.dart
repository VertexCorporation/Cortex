import 'package:cortex/brand/icon.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/chat/screen/widgets/bottom/panels/features/button.dart';
import 'package:cortex/design.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/settings/widgets/panel.dart'
    show PanelButton, panelFieldDecoration;
import 'package:cortex/sheet.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import 'github.dart';
import 'scope.dart';
import 'skills.dart';

/// Vertex Design's motion curve. See docs/vertex-style-theme.md.
const _ease = Cubic(.18, .78, .23, 1);

/// Lets the user pick the skill of the open chat. Returns true when one was
/// picked.
Future<bool> showSkillsSheet(BuildContext context, {ValueChanged<ChatInputMode>? onMode}) async {
  final input = context.read<InputProvider>();
  final skill = await showCortexSheet<Object>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SkillsSheet(selected: input.skill, input: input),
  );
  if (!context.mounted) return false;
  if (skill is ChatInputMode) {
    if (onMode != null) {
      onMode(skill);
    } else {
      input.setFeatureMode(input.featureMode == skill ? ChatInputMode.none : skill);
    }
    return true;
  }
  if (skill is! Skill) return false;
  input.selectSkill(skill);
  return true;
}

class SkillsSheet extends StatefulWidget {
  const SkillsSheet({super.key, this.selected, this.input, this.fetchSkill});
  final Skill? selected;

  /// Owns the imported skills. Null in standalone previews.
  final InputProvider? input;

  /// Override for tests; GitHub is used otherwise.
  final Future<Skill> Function(String input)? fetchSkill;

  @override
  State<SkillsSheet> createState() => _SkillsSheetState();
}

class _SkillsSheetState extends State<SkillsSheet> {
  final _search = TextEditingController();
  final _link = TextEditingController();
  Skill? _open;
  bool _importing = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _search.dispose();
    _link.dispose();
    super.dispose();
  }

  void _back() {
    FocusScope.of(context).unfocus();
    setState(() {
      if (_importing) {
        _importing = false;
        _error = null;
      } else {
        _open = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final l = AppLocalizations.of(context)!;
    final open = _open;
    return PopScope(
      canPop: open == null && !_importing && !_busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_busy) _back();
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          4,
          18,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: AnimatedSize(
          alignment: Alignment.bottomCenter,
          duration: CortexMotion.of(context, CortexMotion.expansion),
          curve: _ease,
          child: AnimatedSwitcher(
            duration: CortexMotion.of(context, CortexMotion.crossFade),
            child: KeyedSubtree(
              key: ValueKey((_importing, open)),
              child: _importing
              ? _import(l)
              : open == null
              ? _list(l)
              : _details(l, open),
            ),
          ),
        ),
      ),
    );
  }

  Widget _list(AppLocalizations l) {
    final query = _search.text.trim().toLowerCase();
    bool matches(Skill skill) =>
        query.isEmpty ||
        skill.title(l).toLowerCase().contains(query) ||
        skill.description(l).toLowerCase().contains(query) ||
        skill.instruction.toLowerCase().contains(query);
    final modes = [
      (ChatInputMode.study, l.featureStudyTitle, l.featureStudyDescription, 'study'),
      (ChatInputMode.quiz, l.featureQuizzesTitle, l.featureQuizzesDescription, 'test'),
    ].where((m) => '${m.$2} ${m.$3}'.toLowerCase().contains(query)).toList();
    final custom = widget.input?.customSkills ?? const <Skill>[];
    final found = Skill.values.where(matches).toList();
    final foundCustom = custom.where(matches).toList();
    final groups = <(SkillCategory, List<Skill>)>[
      for (final category in SkillCategory.values)
        if (category == SkillCategory.custom)
          (category, foundCustom)
        else
          (category, found.where((s) => s.category == category).toList()),
    ].where((group) => group.$2.isNotEmpty ||
        (group.$1 == SkillCategory.learning && modes.isNotEmpty)).toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.skillsTitle, style: _heading),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: panelFieldDecoration(
              context,
            ).copyWith(hintText: l.skillsSearch),
          ),
          const SizedBox(height: 10),
          // Leave the results viewport usable with long translations and
          // large text. Clearing the query restores the import action.
          if (query.isEmpty)
            FeaturesSheetButton(
              key: const ValueKey('skills-import'),
              iconPath: 'assets/icons/world.svg',
              title: l.skillsAddFromGithub,
              description: l.skillsGithubLink,
              onTap: () {
                FocusScope.of(context).unfocus();
                setState(() {
                  _importing = true;
                  _error = null;
                });
              },
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: CortexMotion.of(context, CortexMotion.crossFade),
              child: KeyedSubtree(
                key: ValueKey(query),
                child: groups.isEmpty && modes.isEmpty
                ? Center(child: Text(l.skillsEmpty, style: _quiet))
                : ListView(
                    padding: const EdgeInsets.only(bottom: 8),
                    children: [
                      for (var i = 0; i < groups.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 25,
                            thickness: 1,
                            color: CortexGlass.line,
                          )
                        else
                          const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                          child: Text(
                            skillCategoryTitle(groups[i].$1, l),
                            style: _quiet,
                          ),
                        ),
                        if (groups[i].$1 == SkillCategory.learning)
                          for (final mode in modes)
                            FeaturesSheetButton(
                              iconPath: 'assets/icons/${mode.$4}.svg',
                              title: mode.$2,
                              description: mode.$3,
                              isSelected: widget.input?.featureMode == mode.$1,
                              onTap: () => Navigator.pop(context, mode.$1),
                            ),
                        for (final skill in groups[i].$2)
                          FeaturesSheetButton(
                            key: ValueKey(skill),
                            iconPath: skill.iconPath,
                            title: skill.title(l),
                            description: skill.description(l),
                            isSelected: skill == widget.selected,
                            onTap: () {
                              FocusScope.of(context).unfocus();
                              setState(() => _open = skill);
                            },
                          ),
                      ],
                    ],
                  ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _details(AppLocalizations l, Skill skill) =>
      SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: _busy ? null : _back,
                  icon: VertexIcon(Icons.arrow_back, color: CortexGlass.ink),
                ),
                Expanded(child: Text(skill.title(l), style: _heading)),
              ],
            ),
            const SizedBox(height: 8),
            if (skill.description(l).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  skill.description(l),
                  style: _body.copyWith(
                    color: CortexGlass.ink.withValues(alpha: .7),
                  ),
                ),
              ),
            if (skill.source case final source? when source.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  shortSkillSource(source),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _quiet,
                ),
              )
            else
              const SizedBox(height: 10),
            DecoratedBox(
              decoration: BoxDecoration(
                color: CortexGlass.raised,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: CortexGlass.line),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      skill.custom ? l.skillsInstructions : l.skillsExample,
                      style: _quiet,
                    ),
                    const SizedBox(height: 4),
                    if (skill.custom)
                      SelectableText(skill.instruction, style: _body)
                    else
                      Text(skill.example(l), style: _body),
                  ],
                ),
              ),
            ),
            PanelButton(l.pluginsUse, () => Navigator.pop(context, skill)),
            if (skill.custom)
              PanelButton(
                l.remove,
                _busy ? null : () => _remove(l, skill),
                danger: true,
                top: 10,
              ),
          ],
        ),
      );

  Widget _import(AppLocalizations l) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .7,
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: _busy ? null : _back,
                icon: VertexIcon(Icons.arrow_back, color: CortexGlass.ink),
              ),
              Expanded(
                child: Text(l.skillsAddFromGithub, style: _heading),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l.skillsGithubHelp,
            style: _body.copyWith(color: CortexGlass.ink.withValues(alpha: .7)),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _link,
            enabled: !_busy,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.go,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
              setState(() {});
            },
            onSubmitted: (_) {
              if (!_busy && _link.text.trim().isNotEmpty) _submit(l);
            },
            decoration: panelFieldDecoration(context).copyWith(
              hintText: 'https://github.com/owner/repo',
              errorText: _error,
              errorMaxLines: 3,
            ),
          ),
          SheetBusy(_busy),
          PanelButton(
            l.skillsGithubAdd,
            _busy || _link.text.trim().isEmpty ? null : () => _submit(l),
          ),
        ],
      ),
    ),
  );

  Future<void> _submit(AppLocalizations l) async {
    if (_busy) return;
    final link = _link.text.trim();
    if (link.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final skill = await (widget.fetchSkill ?? SkillImporter().fetch)(link);
      if (!mounted) return;
      try {
        await widget.input?.addCustomSkill(skill);
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = l.skillsGithubLimit;
        });
        return;
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _importing = false;
        _link.clear();
        _open = skill;
      });
    } on SkillImportException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (e.code) {
          SkillImportError.invalidLink => l.skillsGithubInvalid,
          SkillImportError.notFound => l.skillsGithubNotFound,
          SkillImportError.tooLarge => l.skillsGithubTooLarge,
          SkillImportError.rejected => l.skillsGithubRejected,
          SkillImportError.unavailable => l.skillsGithubOffline,
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = l.skillsGithubOffline;
      });
    }
  }

  Future<void> _remove(AppLocalizations l, Skill skill) async {
    final input = widget.input;
    if (input == null || _busy) return;
    final yes = await showPreferencePanel<bool>(
      context,
      l.skillsDeleteConfirm,
      (sheet) => PanelButton(
        AppLocalizations.of(sheet)!.remove,
        () => Navigator.pop(sheet, true),
        danger: true,
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await input.removeCustomSkill(skill);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = l.anErrorOccurred;
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _open = null;
    });
  }

  /// Tight tracking breaks joined scripts, so they keep the default.
  TextStyle get _heading => CortexDesign.typography.headlineSmall!.copyWith(
    color: CortexGlass.ink,
    letterSpacing:
        const {
          'ar',
          'hi',
        }.contains(Localizations.localeOf(context).languageCode)
        ? 0
        : null,
  );

  TextStyle get _body => CortexDesign.typography.bodyLarge!.copyWith(
    color: CortexGlass.ink,
    fontWeight: FontWeight.w400,
  );

  TextStyle get _quiet => CortexDesign.typography.labelLarge!.copyWith(
    color: CortexGlass.ink.withValues(alpha: .6),
    fontWeight: FontWeight.w500,
  );
}

/// Shows the active skill above the message field, inverted like every
/// selected pill in Vertex Design.
class SkillChip extends StatelessWidget {
  const SkillChip({super.key, required this.model});

  final ModelEntity? model;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final input = context.watch<InputProvider>();
    final skill = input.skill;
    if (skill == null || !skillsFit(input.featureMode, model)) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context)!;
    final paper = AppColors.primaryColor;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        child: InputChip(
          avatar: SvgPicture.asset(
            skill.iconPath,
            colorFilter: ColorFilter.mode(paper, BlendMode.srcIn),
          ),
          label: Text(skill.title(l), overflow: TextOverflow.ellipsis),
          labelStyle: TextStyle(
            color: paper,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          backgroundColor: CortexGlass.ink,
          side: BorderSide.none,
          shape: const StadiumBorder(),
          onPressed: () => showSkillsSheet(context),
          deleteIcon: VertexIcon(
            Icons.close_rounded,
            size: CortexDesign.iconSmall,
            color: paper,
          ),
          deleteButtonTooltipMessage: l.remove,
          onDeleted: () => input.selectSkill(null),
        ),
      ),
    );
  }
}
