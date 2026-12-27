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

part 'panel/editor.dart';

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
  Icons.shield_outlined: 'shield',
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

InputDecoration panelFieldDecoration(BuildContext context, {
  bool invalid = false,
}) {
  final error = Theme.of(context).colorScheme.error;
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(20),
    borderSide: BorderSide(color: color),
  );
  return InputDecoration(
    counterText: '',
    filled: true,
    fillColor: CortexGlass.panel,
    hintStyle: TextStyle(color: CortexGlass.ink.withValues(alpha: .65)),
    border: border(CortexGlass.line),
    enabledBorder: border(invalid ? error : CortexGlass.line),
    focusedBorder: border(invalid ? error : AppColors.action),
    errorBorder: border(error),
    focusedErrorBorder: border(error),
  );
}

/// Paint the new selection before the panel closes. A back gesture
/// cancels the delayed pop and cannot dismiss the route underneath.
class ChoiceRows extends StatefulWidget {
  const ChoiceRows({super.key, required this.initial, required this.builder});
  final String initial;
  final Widget Function(String, ValueChanged<String>) builder;
  @override
  State<ChoiceRows> createState() => _ChoiceRowsState();
}

class _ChoiceRowsState extends State<ChoiceRows> {
  String? pending;
  Future<void> select(String value) async {
    if (pending != null) return;
    if (value != widget.initial && !MediaQuery.disableAnimationsOf(context)) {
      setState(() => pending = value);
      await Future<void>.delayed(const Duration(milliseconds: 130));
    }
    if (mounted && ModalRoute.isCurrentOf(context) == true) {
      Navigator.pop(context, value);
    } else if (mounted) {
      setState(() => pending = null);
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(pending ?? widget.initial, select);
}

class SelectionTick extends StatelessWidget {
  const SelectionTick({super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero : const Duration(milliseconds: 130),
    builder: (_, value, child) => Opacity(opacity: value, child: child),
    child: VertexIcon(Icons.check, color: AppColors.action),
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
  const PanelButton(this.label, this.tap, {super.key, this.danger = false, this.top = 18});
  final double top;
  final String label;
  final VoidCallback? tap;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final color = danger ? const Color(0xffbc2738) : AppColors.action;
    return Padding(
      padding: EdgeInsets.only(top: top),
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
