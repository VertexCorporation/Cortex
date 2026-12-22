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
    Icons.alternate_email: 'assets/icons/mention.svg',
    Icons.calendar_today_outlined: 'assets/icons/off/calendar.svg',
    Icons.person_outline: 'assets/icons/off/self.svg',
    Icons.person_add_outlined: 'assets/icons/addperson.svg',
    Icons.person_remove_outlined: 'assets/icons/removeperson.svg',
    Icons.badge_outlined: 'assets/icons/off/self.svg',
    Icons.photo_library_outlined: 'assets/icons/gallery.svg',
    Icons.camera_alt_outlined: 'assets/icons/camera.svg',
    Icons.delete_outline: 'assets/icons/delete.svg',
    Icons.link: 'assets/icons/link.svg',
    Icons.link_off: 'assets/icons/unlink.svg',
    Icons.extension_outlined: 'assets/icons/off/plugins.svg',
    Icons.more_horiz: 'assets/icons/more.svg',
    Icons.more_vert: 'assets/icons/more.svg',
    Icons.more_horiz_rounded: 'assets/icons/more.svg',
    Icons.more_vert_rounded: 'assets/icons/more.svg',
    Icons.open_in_new: 'assets/icons/expand.svg',
    Icons.content_paste_rounded: 'assets/icons/paste.svg',
    Icons.copy_rounded: 'assets/icons/copy.svg',
    Icons.download_outlined: 'assets/icons/download.svg',
    Icons.touch_app: 'assets/icons/select.svg',
    Icons.pause_circle_outline: 'assets/icons/pause.svg',
    Icons.pause: 'assets/icons/pause.svg',
    Icons.pause_rounded: 'assets/icons/pause.svg',
    Icons.auto_fix_normal: 'assets/icons/sparkle.svg',
    Icons.undo: 'assets/icons/undo.svg',
    Icons.replay_10: 'assets/icons/replayten.svg',
    Icons.forward_10: 'assets/icons/forwardten.svg',
    Icons.color_lens_outlined: 'assets/icons/theme.svg',
    Icons.gesture: 'assets/icons/edit.svg',
    Icons.restore: 'assets/icons/regenerate.svg',
    Icons.file_open_outlined: 'assets/icons/folder.svg',
    Icons.slideshow_rounded: 'assets/icons/video.svg',
    Icons.wifi_off_rounded: 'assets/icons/offline.svg',
    Icons.theater_comedy_rounded: 'assets/icons/off/ghost.svg',
    Icons.table_chart_rounded: 'assets/icons/chart.svg',
    Icons.build_rounded: 'assets/icons/settings.svg',
    Icons.bolt: 'assets/icons/bolt.svg',
    Icons.aspect_ratio: 'assets/icons/expand.svg',
    Icons.token: 'assets/icons/variant.svg',
    Icons.help: 'assets/icons/help.svg',
    Icons.help_outline_rounded: 'assets/icons/help.svg',
    Icons.info_outline: 'assets/icons/info.svg',
    Icons.logout_rounded: 'assets/icons/logout.svg',
    Icons.chat_bubble_outline_rounded: 'assets/icons/chat.svg',
    Icons.forum_rounded: 'assets/icons/chat.svg',
    Icons.circle_rounded: 'assets/icons/dot.svg',
    Icons.remove_circle_outline: 'assets/icons/remove.svg',
    Icons.crop_square: 'assets/icons/square.svg',
    Icons.text_fields_rounded: 'assets/icons/text.svg',
    Icons.content_cut: 'assets/icons/cut.svg',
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
    Icons.verified: 'assets/icons/on/verified.svg',
    Icons.arrow_back_ios_new: 'assets/icons/arrov.svg',
    Icons.call: 'assets/icons/phone.svg',
    Icons.call_end: 'assets/icons/phone.svg',
    Icons.cameraswitch_outlined: 'assets/icons/regenerate.svg',
    Icons.cloud_done: 'assets/icons/on/cloud.svg',
    Icons.cloud_off: 'assets/icons/cloud.svg',
    Icons.cloud_outlined: 'assets/icons/cloud.svg',
    Icons.cloud_queue: 'assets/icons/cloud.svg',
    Icons.delete_forever: 'assets/icons/delete.svg',
    Icons.error_outline: 'assets/icons/warning.svg',
    Icons.folder: 'assets/icons/on/folder.svg',
    Icons.folder_outlined: 'assets/icons/off/folder.svg',
    Icons.graphic_eq: 'assets/icons/voice.svg',
    Icons.image_outlined: 'assets/icons/gallery.svg',
    Icons.info_outline_rounded: 'assets/icons/info.svg',
    Icons.insert_drive_file_outlined: 'assets/icons/text.svg',
    Icons.memory_outlined: 'assets/icons/intelligence.svg',
    Icons.person_off: 'assets/icons/removeperson.svg',
    Icons.phone_android: 'assets/icons/mobile.svg',
    Icons.sync: 'assets/icons/regenerate.svg',
    Icons.sync_rounded: 'assets/icons/regenerate.svg',
    Icons.videocam_outlined: 'assets/icons/video.svg',
    Icons.wifi_off: 'assets/icons/offline.svg',
    Icons.push_pin: 'assets/icons/on/pushpin.svg',
    Icons.push_pin_outlined: 'assets/icons/off/pushpin.svg',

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
    Icons.email: 'assets/icons/off/mail.svg',
    Icons.mail_outline: 'assets/icons/off/mail.svg',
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
    Icons.lock: 'assets/icons/off/lock.svg',
    Icons.lock_outline: 'assets/icons/off/lock.svg',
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
    Icons.person_outline_rounded: 'assets/icons/off/self.svg',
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
    final optical =
        path.endsWith('/search.svg') ||
            path.endsWith('/mail.svg') ||
            path.endsWith('/lock.svg')
        ? side * .90
        : side <= 18
        ? side
        : side * .86;
    return Center(
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox.square(
        dimension: side,
        child: Center(
          child: RotatedBox(
            quarterTurns:
                icon == Icons.more_vert || icon == Icons.more_vert_rounded
                ? 1
                : turns,
            child: SvgPicture.asset(
              path,
              width: optical,
              height: optical,
              semanticsLabel: semanticLabel,
              excludeFromSemantics: semanticLabel == null,
              colorFilter: ColorFilter.mode(
                tint.withValues(alpha: tint.a * (theme.opacity ?? 1)),
                BlendMode.srcIn,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
