import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/brand/icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../design.dart';

import '../../glass.dart';
import '../../theme.dart';
import '../../l10n/app_localizations.dart';
import '../../sheet.dart';
import '../preferences.dart';

class SettingGroup extends StatelessWidget {
  const SettingGroup(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    return Material(
      color: CortexGlass.fill,
      borderRadius: BorderRadius.circular(23),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : CortexDesign.motion,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

class SettingLabel extends StatelessWidget {
  const SettingLabel(this.text, {super.key, this.center = false});
  final bool center;
  final String text;
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 23, 12, 8),
      child: Align(
        alignment: center ? Alignment.center : AlignmentDirectional.centerStart,
        child: Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: AppColors.quinaryColor,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

final _categoryIcons = {
  Icons.chat_bubble_outline_rounded: 'chat',
  Icons.help_outline_rounded: 'help',
  Icons.badge_outlined: 'badge',
  Icons.psychology_outlined: 'intelligence',
  Icons.tune_rounded: 'tune',
  Icons.text_fields_rounded: 'text',
  Icons.dark_mode_outlined: 'moon',
  Icons.storage_rounded: 'storage',
  Icons.person_outline_rounded: 'self',
  Icons.alternate_email: 'mail',
  Icons.notifications_outlined: 'bell',
  Icons.lock_outline_rounded: 'lock',
  Icons.logout_rounded: 'exit',
  Icons.translate_rounded: 'world',
  Icons.graphic_eq_rounded: 'voice',
  Icons.person_remove_outlined: 'remove',
  Icons.delete_outline_rounded: 'delete',
  Icons.delete_outline: 'delete',
  Icons.cloud_outlined: 'cloud',
  Icons.help: 'help',
  Icons.article: 'news',
  Icons.privacy_tip: 'shield',
  Icons.redeem: 'star',
};
Widget settingIcon(IconData? icon, Color color, {double size = 21}) {
  final name = _categoryIcons[icon];
  if (name == null) return VertexIcon(icon, color: color, size: size);
  return SvgPicture.asset(
    'assets/icons/on/$name.svg',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}

class SettingRow extends StatelessWidget {
  const SettingRow(
    this.title,
    this.onTap, {
    super.key,
    this.icon,
    this.leading,
    this.verified = false,
    this.value,
    this.trailing,
    this.danger = false,
  });
  final String title;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? leading;
  final bool verified;
  final String? value;
  final Widget? trailing;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final ink = danger
        ? (AppColors.background.computeLuminance() < .45
              ? const Color(0xffff9292)
              : const Color(0xffb52130))
        : CortexGlass.ink;
    return Semantics(
      button: true,
      child: Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          enableFeedback: false,
          onTap: () {
            CortexHaptics.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 53),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  if (leading != null || icon != null) ...[
                    leading ?? settingIcon(icon, ink),
                    const SizedBox(width: 13),
                  ],
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.fade,
                            style: TextStyle(
                              color: ink,
                              fontSize: 16,
                              letterSpacing: -.25,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (verified) ...[
                          const SizedBox(width: 5),
                          VertexIcon(
                            Icons.verified,
                            color: AppColors.action,
                            semanticLabel: AppLocalizations.of(context)!
                                .emailVerified,
                            size: 21,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (value != null) ...[
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        value!,
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.quinaryColor,
                        ),
                      ),
                    ),
                  ],
                  if (trailing != null)
                    trailing!
                  else if (!danger)
                    VertexIcon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppColors.quinaryColor,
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

class PanelButton extends StatelessWidget {
  const PanelButton(this.label, this.tap, {super.key, this.danger = false});
  final String label;
  final VoidCallback? tap;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final color = danger ? const Color(0xffbc2738) : AppColors.action;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: color.computeLuminance() > .179
                ? Colors.black
                : Colors.white,
            minimumSize: const Size(48, 49),
            shape: const StadiumBorder(),
            side: BorderSide.none,
          ),
          onPressed: tap,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

enum PreferencePage { appearance, chat, style, voice, device, privacy }

const _groups = {
  PreferencePage.appearance: [
    Pref.font,
    Pref.leading,
    Pref.accent,
    Pref.wrap,
    Pref.motion,
    Pref.contrast,
  ],
  PreferencePage.chat: [
    Pref.keyboard,
    Pref.enter,
    Pref.times,
    Pref.plain,
    Pref.follow,
    Pref.haptics,
  ],
  PreferencePage.style: [
    Pref.tone,
    Pref.length,
    Pref.emoji,
    Pref.structure,
    Pref.energy,
    Pref.address,
    Pref.replyLanguage,
  ],
  PreferencePage.voice: [Pref.rate, Pref.dictation, Pref.read],
  PreferencePage.device: [Pref.space, Pref.wifi, Pref.confirm],
  PreferencePage.privacy: [Pref.privacy],
};

Future<void> openPreferences(
  BuildContext context,
  PreferencePage page,
  String title, {
  Widget? first,
}) async {
  await showPreferencePanel<void>(context, title, (_) => _Editor(page, first));
}

class _Editor extends StatefulWidget {
  const _Editor(this.page, this.first);
  final PreferencePage page;
  final Widget? first;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final items = _groups[widget.page]!;
  late final values = {for (final p in items) p: p.value};
  bool busy = false;
  int v(Pref p) => values[p] ?? p.value;
  void set(Pref p, int value) async {
    if (busy) return;
    setState(() => values[p] = value);
    if (p == Pref.accent) Preferences.instance.previewAccent(value);
    if (v(Pref.haptics) == 1) CortexHaptics.selectionClick();
    if (p == Pref.accessory) {
      try {
        await Preferences.instance.apply({p: value});
      } catch (_) {
        if (!mounted || v(p) != value) return;
        setState(() => values[p] = p.value);
        IntrovertNotificationService.show(
          context,
          AppLocalizations.of(context)!.requestFailed,
          type: NotificationType.error,
        );
      }
    }
  }

  @override
  void dispose() {
    if (widget.page == PreferencePage.appearance) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Preferences.instance.previewAccent(null);
      });
    }
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await Preferences.instance.apply(values);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => busy = false);
      IntrovertNotificationService.show(
        context,
        AppLocalizations.of(context)!.anErrorOccurred,
        type: NotificationType.error,
      );
    }
  }

  Widget preview(AppLocalizations l) {
    final style = widget.page == PreferencePage.style;
    var sample = [
      l.prefSampleShort,
      l.prefSample,
      l.prefSampleLong,
    ][style ? v(Pref.length) : 1];
    if (style) {
      if (v(Pref.tone) == 0) sample = '${l.prefFormalIntro}\n$sample';
      if (v(Pref.tone) == 2) sample = '${l.prefFriendlyIntro} $sample';
      if (v(Pref.structure) == 2) {
        sample = '• ${sample.replaceAll('. ', '.\n• ')}';
      }
      if (v(Pref.energy) == 2) {
        sample = sample.replaceFirst(RegExp(r'\.$'), '!');
      }
      if (v(Pref.emoji) == 2) sample += ' ✨';
    }
    final color = Preferences.accent(
      CortexGlass.ink,
      v(Pref.accent),
      AppColors.background.computeLuminance() < .45,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: CortexGlass.fill,
        border: Border.all(color: CortexGlass.line),
        borderRadius: BorderRadius.circular(21),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VertexIcon(Icons.auto_awesome_outlined, color: color, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Cortex · ${l.prefPreview}',
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            sample,
            style: TextStyle(
              color: CortexGlass.ink,
              fontSize: const [14.0, 16.0, 18.5][v(Pref.font)],
              height: const [1.20, 1.38, 1.65][v(Pref.leading)],
            ),
          ),
        ],
      ),
    );
  }

  List<String>? options(Pref p, AppLocalizations l) => switch (p) {
    Pref.font => [l.prefSmall, l.prefNormal, l.prefLarge],
    Pref.leading => [l.prefCompact, l.prefNormal, l.prefWide],
    Pref.tone => [l.prefFormal, l.prefNatural, l.prefFriendly],
    Pref.length => [l.prefBrief, l.prefBalanced, l.prefDetailed],
    Pref.emoji => [l.prefNever, l.prefAuto, l.prefOften],
    Pref.structure => [l.prefLess, l.prefAuto, l.prefOften],
    Pref.energy => [l.prefLess, l.prefNormal, l.prefMore],
    Pref.address => [l.prefAuto, l.prefInformal, l.prefPolite],
    Pref.rate => ['0.8×', '1×', '1.2×'],
    Pref.space => [l.spaceSuggested, l.spaceFavorites, l.prefAll],
    Pref.replyLanguage ||
    Pref.dictation => [l.prefAuto, ...languageNames.skip(1)],
    Pref.accessory => List.generate(
      p.count,
      (i) => '${l.accessoryColors} ${i + 1}',
    ),
    Pref.accent => [
      l.prefNeutral,
      l.prefBlue,
      l.prefGreen,
      l.prefPurple,
      l.prefOrange,
    ],
    _ => null,
  };

  Widget field(Pref p, String label, AppLocalizations l) {
    final names = options(p, l);
    if (names == null) {
      final hint = p == Pref.enter
          ? l.prefEnterHint
          : p == Pref.read
          ? l.prefAutoVoiceHint
          : p == Pref.wifi
          ? l.prefDownloadHint
          : null;
      return SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        title: Text(
          label,
          style: TextStyle(color: CortexGlass.ink, fontSize: 15),
        ),
        subtitle: hint == null
            ? null
            : Text(
                hint,
                style: TextStyle(color: AppColors.quinaryColor, fontSize: 13),
              ),
        value: v(p) == 1,
        onChanged: (on) => set(p, on ? 1 : 0),
      );
    }
    final selected = v(p);
    final compact =
        MediaQuery.textScalerOf(context).scale(14) <= 16 &&
        MediaQuery.sizeOf(context).width >= 360 &&
        names.every((s) => s.length <= 10);
    if (p == Pref.accent || p == Pref.accessory) {
      final dark = AppColors.background.computeLuminance() < .45;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingLabel(label),
          Wrap(
            spacing: 6,
            children: [
              for (var j = 0; j < names.length; j++)
                Semantics(
                  selected: selected == j,
                  label: names[j],
                  button: true,
                  child: InkResponse(
                    containedInkWell: true,
                    customBorder: const CircleBorder(),
                    onTap: () => set(p, j),
                    child: SizedBox.square(
                      dimension: 48,
                      child: Center(
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p == Pref.accessory
                                ? AppColors.accessoryAt(j)
                                : Preferences.accent(CortexGlass.ink, j, dark),
                          ),
                          child: AnimatedOpacity(
                            opacity: selected == j ? 1 : 0,
                            duration: const Duration(milliseconds: 180),
                            child: VertexIcon(
                              Icons.check_rounded,
                              color: dark ? Colors.black : Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
    }
    if (names.length > 3 || !compact) {
      return SettingRow(label, () async {
        final result = await showPreferencePanel<int>(
          context,
          label,
          (ctx) => SettingGroup([
            for (var i = 0; i < names.length; i++)
              SettingRow(
                names[i],
                () => Navigator.pop(ctx, i),
                trailing: i == selected
                    ? VertexIcon(Icons.check, color: AppColors.accessory)
                    : const SizedBox.shrink(),
              ),
          ]),
        );
        if (mounted && result != null) set(p, result);
      }, value: names[selected]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingLabel(label),
        Material(
          color: CortexGlass.fill,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (var j = 0; j < names.length; j++)
                  Expanded(
                    child: Semantics(
                      selected: j == selected,
                      button: true,
                      child: InkWell(
                        onTap: () => set(p, j),
                        borderRadius: BorderRadius.circular(21),
                        child: AnimatedContainer(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 11,
                          ),
                          constraints: const BoxConstraints(minHeight: 42),
                          decoration: BoxDecoration(
                            color: j == selected
                                ? CortexGlass.line
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(21),
                          ),
                          child: Text(
                            names[j],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: j == selected
                                  ? CortexGlass.ink
                                  : AppColors.quinaryColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final l = AppLocalizations.of(context)!;
    final labels = {
      Pref.font: l.prefFont,
      Pref.leading: l.prefLeading,
      Pref.wrap: l.prefWrap,
      Pref.accent: l.prefAccent,
      Pref.accessory: l.accessoryColors,
      Pref.motion: l.prefMotion,
      Pref.contrast: l.prefContrast,
      Pref.keyboard: l.prefKeyboard,
      Pref.enter: l.prefEnter,
      Pref.times: l.prefTimes,
      Pref.plain: l.prefPlain,
      Pref.follow: l.prefFollow,
      Pref.haptics: l.prefHaptics,
      Pref.tone: l.prefTone,
      Pref.length: l.prefLength,
      Pref.emoji: l.prefEmoji,
      Pref.structure: l.prefStructure,
      Pref.energy: l.prefEnergy,
      Pref.address: l.prefAddress,
      Pref.replyLanguage: l.prefReplyLanguage,
      Pref.rate: l.prefRate,
      Pref.dictation: l.prefDictation,
      Pref.read: l.prefRead,
      Pref.wifi: l.prefWifi,
      Pref.confirm: l.prefConfirm,
      Pref.space: l.prefSpace,
      Pref.privacy: l.prefPrivacy,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.page == PreferencePage.style ||
            widget.page == PreferencePage.appearance)
          CortexSwap(
            child: KeyedSubtree(
              key: ValueKey(values.entries.map((e) => e.value).join(',')),
              child: preview(l),
            ),
          ),
        if (widget.first != null) SettingGroup([widget.first!]),
        for (final p in items.where((p) => p.count > 2))
          field(p, labels[p]!, l),
        if (items.any((p) => p.count == 2)) ...[
          const SizedBox(height: 14),
          SettingGroup([
            for (final p in items.where((p) => p.count == 2))
              field(p, labels[p]!, l),
          ]),
        ],
        SheetBusy(busy),
        PanelButton(l.save, busy ? null : save),
        TextButton(
          onPressed: busy
              ? null
              : () => setState(() {
                  for (final p in items) {
                    values[p] = p.initial;
                    if (p == Pref.accent) {
                      Preferences.instance.previewAccent(p.initial);
                    }
                  }
                }),
          child: Text(
            l.prefReset,
            style: TextStyle(color: AppColors.quinaryColor),
          ),
        ),
      ],
    );
  }
}
