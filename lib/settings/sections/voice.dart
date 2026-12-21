import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// lib/settings/sections/voice.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../chat/services/tts_remote.dart';
import '../../chat/services/voice_catalog.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../widgets/panel.dart';
import '../../sheet.dart';

/// Lets the user choose which voice Cortex speaks with in voice mode.
///
/// Keep the device rate and dictation controls available even if the
/// network voice catalog is still loading or cannot be reached.
class VoiceSection extends StatelessWidget {
  const VoiceSection({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    context.watch<ThemeProvider>();
    final catalog = context.watch<VoiceCatalogProvider>();
    final localizations = AppLocalizations.of(context)!;

    final currentName =
        catalog.selectedVoice?.name ?? localizations.voiceDefaultOption;
    return SettingRow(
      localizations.prefVoice,
      () => openPreferences(
        context,
        PreferencePage.voice,
        localizations.prefVoice,
        first: Builder(
          builder: (ctx) {
            final voices = ctx.watch<VoiceCatalogProvider>();

            return SettingRow(
              localizations.voiceSelection,
              () => _showVoiceSelectionDialog(ctx),
              value:
                  voices.selectedVoice?.name ??
                  localizations.voiceDefaultOption,
            );
          },
        ),
      ),
      icon: Icons.graphic_eq_rounded,
      value: currentName,
    );
  }

  Future<void> _showVoiceSelectionDialog(BuildContext context) async {
    final catalog = context.read<VoiceCatalogProvider>();
    final localizations = AppLocalizations.of(context)!;

    catalog.load(force: true);
    await showPreferencePanel<void>(
      context,
      localizations.voiceSelection,
      (dialogContext) => ListenableBuilder(
        listenable: catalog,
        builder: (_, _) => _VoiceSelectionDialog(
          catalog: catalog,
          localizations: localizations,
        ),
      ),
    );
  }
}

/// One row in the dialog: either a group heading or a voice.
class _Entry {
  const _Entry.header(this.header) : voice = null;
  const _Entry.voice(this.voice) : header = null;

  final String? header;
  final CortexVoice? voice;

  bool get isHeader => header != null;
}

class _VoiceSelectionDialog extends StatefulWidget {
  const _VoiceSelectionDialog({
    required this.catalog,
    required this.localizations,
  });

  final VoiceCatalogProvider catalog;
  final AppLocalizations localizations;

  @override
  State<_VoiceSelectionDialog> createState() => _VoiceSelectionDialogState();
}

class _VoiceSelectionDialogState extends State<_VoiceSelectionDialog> {
  /// Which row is currently fetching or playing its sample. Only one at a time
  /// — overlapping samples are unlistenable and each one costs credits.
  String? _previewingId;
  int _request = 0;

  @override
  void dispose() {
    // Leaving the dialog mid-sample should stop it, not let it play on over
    // whatever the user opened next.
    RemoteTtsService.instance.stop();
    super.dispose();
  }

  Future<void> _preview(String voiceId) async {
    final request = ++_request;
    if (_previewingId != null) {
      await RemoteTtsService.instance.stop();
      if (!mounted || request != _request) return;
      if (_previewingId == voiceId) {
        if (mounted) setState(() => _previewingId = null);
        return;
      }
    }

    setState(() => _previewingId = voiceId);

    final audio = await RemoteTtsService.instance.synthesize(
      widget.localizations.voicePreviewText,
      voiceId: voiceId,
    );

    if (!mounted || request != _request) return;
    if (audio == null || !await RemoteTtsService.instance.play(audio)) {
      if (!mounted || request != _request) return;
      setState(() => _previewingId = null);
      IntrovertNotificationService.show(
        context,
        widget.localizations.voicePreviewFailed,
        type: NotificationType.error,
      );
      return;
    }

    if (mounted && request == _request && _previewingId == voiceId) {
      setState(() => _previewingId = null);
    }
  }

  /// Groups the catalog by gender, keeping the catalog's own order inside each
  /// group. A group with nothing in it contributes no heading, so a catalog
  /// that labels nothing still reads as a plain list.
  List<_Entry> _entriesFor(List<CortexVoice> voices) {
    final entries = <_Entry>[];
    final groups = <VoiceGender, String?>{
      VoiceGender.female: widget.localizations.voiceFemale,
      VoiceGender.male: widget.localizations.voiceMale,
      VoiceGender.unspecified: null,
    };

    for (final entry in groups.entries) {
      final inGroup = voices.where((v) => v.gender == entry.key).toList();
      if (inGroup.isEmpty) continue;
      final heading = entry.value;
      // Only label the ungrouped remainder when there is something to
      // distinguish it from.
      if (heading != null) entries.add(_Entry.header(heading));
      entries.addAll(inGroup.map(_Entry.voice));
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final catalog = widget.catalog;
    final l = widget.localizations;
    final voices = catalog.voices;
    if (catalog.isLoading) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: CircularProgressIndicator(semanticsLabel: l.surfaceLoading),
        ),
      );
    }
    final status = switch (catalog.error) {
      VoiceLoadError.network => l.errorNetwork,
      VoiceLoadError.server => l.errorLoadingMessage,
      null => l.voicesEmpty,
    };
    final retry = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(status, textAlign: TextAlign.center),
        ),
        TextButton(
          onPressed: () => catalog.load(force: true),
          child: Text(l.retry),
        ),
      ],
    );
    if (voices.isEmpty) return retry;
    final entries = _entriesFor(voices);
    final selectedId = widget.catalog.effectiveVoiceId;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: screenHeight * .64),
      child: ListView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.only(bottom: screenHeight * 0.012),
        itemCount: entries.length + (catalog.error == null ? 0 : 1),
        itemBuilder: (context, index) {
          if (catalog.error != null && index == 0) return retry;
          final entry = entries[catalog.error == null ? index : index - 1];

          if (entry.isHeader) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                screenWidth * 0.05,
                screenHeight * 0.016,
                screenWidth * 0.05,
                screenHeight * 0.006,
              ),
              child: Text(
                entry.header!,
                style: TextStyle(
                  color: AppColors.quinaryColor,
                  fontSize: screenWidth * 0.032,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            );
          }

          final voice = entry.voice!;
          final isSelected = voice.id == selectedId;
          final isPreviewing = _previewingId == voice.id;

          return InkWell(
            onTap: () async {
              CortexHaptics.selectionClick();
              if (!await widget.catalog.select(voice.id)) {
                if (context.mounted) {
                  IntrovertNotificationService.show(
                    context,
                    l.requestFailed,
                    type: NotificationType.error,
                  );
                }
                return;
              }
              if (context.mounted) Navigator.of(context).pop();
            },
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: screenWidth * 0.05,
                vertical: screenHeight * 0.015,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          voice.name,
                          style: TextStyle(
                            color: AppColors.primaryColor.inverted,
                            fontSize: screenWidth * 0.042,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                        if (voice.description != null) ...[
                          SizedBox(height: screenHeight * 0.004),
                          Text(
                            voice.description!,
                            style: TextStyle(
                              color: AppColors.quinaryColor,
                              fontSize: screenWidth * 0.033,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: widget.localizations.voicePreview,
                    onPressed: () {
                      CortexHaptics.lightImpact();
                      _preview(voice.id);
                    },
                    icon: isPreviewing
                        ? SizedBox(
                            width: screenWidth * 0.045,
                            height: screenWidth * 0.045,
                            child: ActionShimmer(
                              color: AppColors.primaryColor.inverted,
                            ),
                          )
                        : VertexIcon(
                            Icons.play_circle_outline,
                            color: AppColors.primaryColor.inverted,
                            size: CortexDesign.icon,
                          ),
                  ),
                  if (isSelected)
                    VertexIcon(
                      Icons.check,
                      color: AppColors.primaryColor.inverted,
                      size: CortexDesign.icon,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
