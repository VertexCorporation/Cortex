import 'package:cortex/notifications/introvert.dart';

import '../../sheet.dart';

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
  Widget build(BuildContext context) {
    AppColors.watch(context);
    return SettingRow(
      'Cortex',
      () => showCortexSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const _Editor(),
      ),
      leading: LookPreview(
        look: const (eyes: 0, frames: 5, hat: 0, color: 0),
        ink: CortexGlass.ink,
        size: 21,
        smile: true,
        animate: false,
      ),
    );
  }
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
      IntrovertNotificationService.show(
        context,
        AppLocalizations.of(context)!.requestFailed,
        type: NotificationType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final tabs = [l.lookEyes, l.lookFrames, l.lookExtras, l.lookColor];
    final ink = CortexGlass.ink;
    final accent = AppColors.accessory;
    Widget grid(Pref p) => GridView.builder(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(27, 10, 27, 10),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
      ),
      itemCount: p.count,
      itemBuilder: (context, i) {
        final extra = p == Pref.accessory;
        final selected = (extra ? Pref.accessory.value : draft[p]) == i;
        return Semantics(
          selected: selected,
          button: true,
          label:
              '${extra ? l.accessoryColors : tabs[keys.indexOf(p)]} ${i + 1}',
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              color: ink.withValues(alpha: selected ? .1 : .035),
            ),
            child: Material(
              color: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(
                  color: selected ? accent : Colors.transparent,
                  width: 1.7,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: saving
                    ? null
                    : () async {
                        if (!extra) {
                          setState(() => draft[p] = i);
                          return;
                        }
                        try {
                          await Preferences.instance.apply({Pref.accessory: i});
                          if (mounted) setState(() {});
                        } catch (_) {
                          if (context.mounted) {
                            IntrovertNotificationService.show(
                              context,
                              l.requestFailed,
                              type: NotificationType.error,
                            );
                          }
                        }
                      },
                child: FractionallySizedBox(
                  widthFactor: .73,
                  heightFactor: .73,
                  child: LookPreview(
                    accessory: extra ? AppColors.accessoryAt(i) : null,
                    look: extra && draft[Pref.cortexHat] == 0
                        ? variant(Pref.cortexHat, 1)
                        : variant(p, i),
                    size: 90,
                    ink: ink,
                    animate: false,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    return PopScope(
      canPop: !saving,
      child: DefaultTabController(
        length: keys.length,
        child: FractionallySizedBox(
          heightFactor: .89,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const PanelGrip(),
                SheetBusy(saving),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 20, end: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.lookTitle,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.55,
                            color: ink,
                          ),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: accent,
                          textStyle: const TextStyle(
                            fontFamily: "Inter",
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: saving
                            ? null
                            : () => setState(() {
                                for (final key in keys) {
                                  draft[key] = key.initial;
                                }
                              }),
                        child: Text(l.lookReset),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 3,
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
                  splashBorderRadius: BorderRadius.circular(24),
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
                        ListView(
                          key: PageStorageKey(p),
                          children: [
                            if (p == Pref.cortexColor)
                              SettingLabel(l.characterColors, center: true),
                            grid(p),
                            if (p == Pref.cortexColor) ...[
                              SettingLabel(l.accessoryColors, center: true),
                              grid(Pref.accessory),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                  child: PanelButton(
                    AppLocalizations.of(context)!.save,
                    saving ? null : save,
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
