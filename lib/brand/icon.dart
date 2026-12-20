import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Retain IconTheme and semantics for controls that accept an IconData.
/// Source https://design.vertexishere.com/js/vertex-icons.js
class VertexIcon extends Icon {
  const VertexIcon(
    super.icon, {
    super.key,
    super.color,
    super.size,
    super.semanticLabel,
    super.textDirection,
  });
  static final assets = <IconData, String>{
    Icons.add: 'assets/icons/plus.svg',
    Icons.add_rounded: 'assets/icons/plus.svg',
    Icons.arrow_back: 'assets/icons/arrov.svg',
    Icons.arrow_back_ios_new_rounded: 'assets/icons/arrov.svg',
    Icons.arrow_back_rounded: 'assets/icons/arrov.svg',
    Icons.arrow_forward_ios: 'assets/icons/arrov.svg',
    Icons.arrow_forward_rounded: 'assets/icons/arrov.svg',
    Icons.chevron_right_rounded: 'assets/icons/arrov.svg',
    Icons.keyboard_arrow_down: 'assets/icons/arrov.svg',
    Icons.keyboard_arrow_down_rounded: 'assets/icons/arrov.svg',
    Icons.keyboard_arrow_up_rounded: 'assets/icons/arrov.svg',
    Icons.article: 'assets/icons/news.svg',
    Icons.article_rounded: 'assets/icons/news.svg',
    Icons.auto_awesome_outlined: 'assets/icons/sparkle.svg',
    Icons.auto_awesome_rounded: 'assets/icons/sparkle.svg',
    Icons.auto_fix_high_rounded: 'assets/icons/sparkle.svg',
    Icons.bolt_rounded: 'assets/icons/bolt.svg',
    Icons.offline_bolt_outlined: 'assets/icons/bolt.svg',
    Icons.broken_image: 'assets/icons/warning.svg',
    Icons.broken_image_rounded: 'assets/icons/warning.svg',
    Icons.error_rounded: 'assets/icons/warning.svg',
    Icons.image_not_supported_rounded: 'assets/icons/warning.svg',
    Icons.info_rounded: 'assets/icons/warning.svg',
    Icons.camera_alt_rounded: 'assets/icons/camera.svg',
    Icons.close: 'assets/icons/x.svg',
    Icons.close_rounded: 'assets/icons/x.svg',
    Icons.cancel: 'assets/icons/x.svg',
    Icons.card_giftcard_rounded: 'assets/icons/gift.svg',
    Icons.redeem: 'assets/icons/gift.svg',
    Icons.check: 'assets/icons/on/checkmark.svg',
    Icons.check_rounded: 'assets/icons/on/checkmark.svg',
    Icons.check_circle: 'assets/icons/on/checkmark.svg',
    Icons.check_circle_rounded: 'assets/icons/on/checkmark.svg',
    Icons.verified: 'assets/icons/on/checkmark.svg',
    Icons.checklist_rounded: 'assets/icons/off/tasks.svg',
    Icons.code_rounded: 'assets/icons/code.svg',
    Icons.data_object_rounded: 'assets/icons/code.svg',
    Icons.dark_mode_outlined: 'assets/icons/moon.svg',
    Icons.delete_outline_rounded: 'assets/icons/delete.svg',
    Icons.delete_sweep_outlined: 'assets/icons/delete.svg',
    Icons.description_outlined: 'assets/icons/attachment.svg',
    Icons.description_rounded: 'assets/icons/attachment.svg',
    Icons.insert_drive_file_rounded: 'assets/icons/attachment.svg',
    Icons.picture_as_pdf_rounded: 'assets/icons/attachment.svg',
    Icons.text_snippet_rounded: 'assets/icons/attachment.svg',
    Icons.select_all_rounded: 'assets/icons/select.svg',
    Icons.deselect_rounded: 'assets/icons/select.svg',
    Icons.download_rounded: 'assets/icons/download.svg',
    Icons.edit_outlined: 'assets/icons/edit.svg',
    Icons.email: 'assets/icons/mail.svg',
    Icons.mail_outline: 'assets/icons/mail.svg',
    Icons.explore: 'assets/icons/compass.svg',
    Icons.graphic_eq_rounded: 'assets/icons/voice.svg',
    Icons.headphones_rounded: 'assets/icons/headphones.svg',
    Icons.hearing_rounded: 'assets/icons/headphones.svg',
    Icons.hourglass_full_rounded: 'assets/icons/clock.svg',
    Icons.image_search_rounded: 'assets/icons/gallery.svg',
    Icons.ios_share: 'assets/icons/share.svg',
    Icons.ios_share_rounded: 'assets/icons/share.svg',
    Icons.share_rounded: 'assets/icons/share.svg',
    Icons.language: 'assets/icons/world.svg',
    Icons.lock: 'assets/icons/lock.svg',
    Icons.lock_outline: 'assets/icons/lock.svg',
    Icons.lock_outline_rounded: 'assets/icons/lockreset.svg',
    Icons.memory: 'assets/icons/intelligence.svg',
    Icons.smart_toy_outlined: 'assets/icons/intelligence.svg',
    Icons.smart_toy_rounded: 'assets/icons/intelligence.svg',
    Icons.mic_off_rounded: 'assets/icons/mute.svg',
    Icons.mic_rounded: 'assets/icons/microphone.svg',
    Icons.movie_creation_rounded: 'assets/icons/video.svg',
    Icons.videocam_rounded: 'assets/icons/video.svg',
    Icons.music_note_outlined: 'assets/icons/music.svg',
    Icons.notifications_outlined: 'assets/icons/bell.svg',
    Icons.person: 'assets/icons/self.svg',
    Icons.person_outline_rounded: 'assets/icons/self.svg',
    Icons.person_rounded: 'assets/icons/self.svg',
    Icons.play_arrow: 'assets/icons/play.svg',
    Icons.play_arrow_rounded: 'assets/icons/play.svg',
    Icons.play_circle_fill_rounded: 'assets/icons/play.svg',
    Icons.play_circle_outline: 'assets/icons/play.svg',
    Icons.privacy_tip: 'assets/icons/shield.svg',
    Icons.psychology_outlined: 'assets/icons/context.svg',
    Icons.refresh_rounded: 'assets/icons/regenerate.svg',
    Icons.search: 'assets/icons/search.svg',
    Icons.search_rounded: 'assets/icons/search.svg',
    Icons.send_rounded: 'assets/icons/arrow.svg',
    Icons.star_outline_rounded: 'assets/icons/off/star.svg',
    Icons.star_rounded: 'assets/icons/on/star.svg',
    Icons.storage_rounded: 'assets/icons/storage.svg',
    Icons.terminal_rounded: 'assets/icons/terminal.svg',
    Icons.translate_rounded: 'assets/icons/language.svg',
    Icons.tune_rounded: 'assets/icons/settings.svg',
    Icons.visibility: 'assets/icons/eye.svg',
    Icons.visibility_outlined: 'assets/icons/eye.svg',
    Icons.visibility_off: 'assets/icons/hidden.svg',
    Icons.visibility_off_outlined: 'assets/icons/hidden.svg',
    Icons.volume_up_rounded: 'assets/icons/volume.svg',
    Icons.workspace_premium_rounded: 'assets/icons/features.svg',
  };
  @override
  Widget build(BuildContext context) {
    final path = assets[icon];
    if (path == null) return super.build(context);
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? 24;
    final tint =
        color ??
        theme.color ??
        DefaultTextStyle.of(context).style.color ??
        Colors.black;
    final rtl =
        (textDirection ?? Directionality.of(context)) == TextDirection.rtl;
    final turns = switch (icon) {
      Icons.arrow_back ||
      Icons.arrow_back_ios_new_rounded ||
      Icons.arrow_back_rounded => rtl ? 3 : 1,
      Icons.arrow_forward_ios ||
      Icons.arrow_forward_rounded ||
      Icons.chevron_right_rounded => rtl ? 1 : 3,
      Icons.keyboard_arrow_up_rounded => 2,
      _ => 0,
    };
    return RotatedBox(
      quarterTurns: turns,
      child: SvgPicture.asset(
        path,
        width: side,
        height: side,
        semanticsLabel: semanticLabel,
        excludeFromSemantics: semanticLabel == null,
        colorFilter: ColorFilter.mode(
          tint.withValues(alpha: tint.a * (theme.opacity ?? 1)),
          BlendMode.srcIn,
        ),
      ),
    );
  }
}
