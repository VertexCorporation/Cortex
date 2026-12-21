import '../../app.dart';

import 'package:flutter/material.dart';

import '../../brand/look.dart';
import '../../glass.dart';
import '../../theme.dart';
import '../../l10n/app_localizations.dart';
import '../preferences.dart';
import '../widgets/panel.dart';

class CortexSetting extends StatelessWidget {
  const CortexSetting({super.key});
  @override
  Widget build(BuildContext context) => SettingRow(
    'Cortex',
    () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const _Editor(),
      ),
    ),
    leading: LookPreview(
      look: const (eyes: 0, frames: 5, hat: 0, color: 0),
      ink: CortexGlass.ink,
      size: 25,
      smile: true,
      animate: false,
    ),
  );
}

class _Editor extends StatefulWidget {
  const _Editor();
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  static const keys = [
    Pref.cortexEyes,
    Pref.cortexFrames,
    Pref.cortexHat,
    Pref.cortexColor,
  ];
  late final draft = {for (final p in keys) p: p.value};
  bool saving = false;
  CortexLook variant([Pref? key, int index = 0]) {
    int get(Pref p) => key == p ? index : draft[p]!;
    return (
      eyes: get(keys[0]),
      frames: get(keys[1]),
      hat: get(keys[2]),
      color: get(keys[3]),
    );
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
      await Preferences.instance.apply(draft);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.requestFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    final tabs = tr
        ? ['Gözler', 'Gözlük', 'Aksesuar', 'Renk']
        : ['Eyes', 'Glasses', 'Extras', 'Color'];
    final ink = CortexGlass.ink;
    final accent = AppColors.action;
    return PopScope(
      canPop: !saving,
      child: DefaultTabController(
        length: keys.length,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        onPressed: saving
                            ? null
                            : () => Navigator.maybePop(context),
                        icon: const BackButtonIcon(),
                        tooltip: MaterialLocalizations.of(context)
                            .backButtonTooltip,
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: saving
                            ? null
                            : () => setState(() {
                                for (final p in keys) {
                                  draft[p] = 0;
                                }
                              }),
                        child: Text(
                          tr ? 'Sıfırla' : 'Reset',
                          style: TextStyle(color: ink),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: accent.inverted,
                        ),
                        onPressed: saving ? null : save,
                        tooltip: AppLocalizations.of(context)!.save,
                        icon: const Icon(Icons.check_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 300,
                        maxHeight: 300,
                      ),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: LookPreview(
                          look: variant(),
                          ink: ink,
                          size: 300,
                        ),
                      ),
                    ),
                  ),
                ),
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.center,
                  labelColor: ink,
                  indicatorColor: accent,
                  dividerColor: ink.withValues(alpha: .1),
                  tabs: [for (final name in tabs) Tab(text: name)],
                ),
                Expanded(
                  flex: 5,
                  child: TabBarView(
                    children: [
                      for (final p in keys)
                        GridView.builder(
                          key: PageStorageKey(p),
                          padding: const EdgeInsets.all(16),
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 145,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                              ),
                          itemCount: p.count,
                          itemBuilder: (context, i) {
                            final selected = draft[p] == i;
                            return Semantics(
                              selected: selected,
                              button: true,
                              label: '${tabs[keys.indexOf(p)]} ${i + 1}',
                              child: Material(
                                color: ink.withValues(
                                  alpha: selected ? .10 : .035,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(22),
                                  side: BorderSide(
                                    color: selected
                                        ? accent
                                        : Colors.transparent,
                                    width: 1.7,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: saving
                                      ? null
                                      : () => setState(() => draft[p] = i),
                                  child: FractionallySizedBox(
                                    widthFactor: .73,
                                    heightFactor: .73,
                                    child: LookPreview(
                                      look: variant(p, i),
                                      size: 90,
                                      ink: ink,
                                      animate: false,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
