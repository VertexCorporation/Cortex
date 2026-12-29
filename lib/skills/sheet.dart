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

import 'scope.dart';
import 'skills.dart';

/// Vertex Design's motion curve. See docs/vertex-style-theme.md.
const _ease = Cubic(.18, .78, .23, 1);

/// Lets the user pick the skill of the open chat. Returns true when one was
/// picked.
Future<bool> showSkillsSheet(BuildContext context) async {
  final input = context.read<InputProvider>();
  final skill = await showCortexSheet<Skill>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SkillsSheet(selected: input.skill),
  );
  if (skill == null) return false;
  input.selectSkill(skill);
  return true;
}

class SkillsSheet extends StatefulWidget {
  const SkillsSheet({super.key, this.selected});
  final Skill? selected;

  @override
  State<SkillsSheet> createState() => _SkillsSheetState();
}

class _SkillsSheetState extends State<SkillsSheet> {
  final _search = TextEditingController();
  Skill? _open;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final l = AppLocalizations.of(context)!;
    final open = _open;
    return PopScope(
      canPop: open == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _open = null);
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
          child: open == null ? _list(l) : _details(l, open),
        ),
      ),
    );
  }

  Widget _list(AppLocalizations l) {
    final query = _search.text.trim().toLowerCase();
    bool matches(Skill skill) =>
        query.isEmpty ||
        skill.title(l).toLowerCase().contains(query) ||
        skill.description(l).toLowerCase().contains(query);
    final found = Skill.values.where(matches).toList();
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
          Expanded(
            child: found.isEmpty
                ? Center(child: Text(l.skillsEmpty, style: _quiet))
                : ListView(
                    padding: const EdgeInsets.only(bottom: 8),
                    children: [
                      for (final category in SkillCategory.values)
                        if (found.any((s) => s.category == category)) ...[
                          if (category != found.first.category)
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
                              skillCategoryTitle(category, l),
                              style: _quiet,
                            ),
                          ),
                          for (final skill in found.where(
                            (s) => s.category == category,
                          ))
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
        ],
      ),
    );
  }

  Widget _details(AppLocalizations l, Skill skill) => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => setState(() => _open = null),
              icon: VertexIcon(Icons.arrow_back, color: CortexGlass.ink),
            ),
            Expanded(child: Text(skill.title(l), style: _heading)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          skill.description(l),
          style: _body.copyWith(color: CortexGlass.ink.withValues(alpha: .7)),
        ),
        const SizedBox(height: 18),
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
                Text(l.skillsExample, style: _quiet),
                const SizedBox(height: 4),
                Text(skill.example(l), style: _body),
              ],
            ),
          ),
        ),
        PanelButton(l.pluginsUse, () => Navigator.pop(context, skill)),
      ],
    ),
  );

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
