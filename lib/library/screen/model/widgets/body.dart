import 'package:cortex/design.dart';
import 'package:cortex/l10n/app_localizations.dart';
// lib/library/screen/model/widgets/body.dart

import 'package:flutter/material.dart';
import '../../../providers/details.dart';
import 'header.dart';
import 'sections.dart';

/// The main scrollable body of the Model Detail screen.
class BodyContent extends StatelessWidget {
  final ModelDetailProvider provider;
  final ScrollController scrollController;

  const BodyContent({
    super.key,
    required this.provider,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    if (provider.mainModel == null) {
      return Center(
          child: Text(AppLocalizations.of(context)!.errorLoadingMessage));
    }
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = CortexDesign.gutter(width);
    final info =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (provider.displaySummary.trim().isNotEmpty)
        SummarySection(provider: provider),
      if (provider.isCharacterModel) ...[
        const _Spacing(),
        BaseModelSelectionSection(provider: provider)
      ],
      if (provider.displayDescription.trim().isNotEmpty) ...[
        const _Spacing(),
        DescriptionSection(provider: provider)
      ],
    ]);
    final features = FeaturesSection(provider: provider);
    final wide = width >= 840 &&
        provider.parsedFeatures.isNotEmpty &&
        (provider.displaySummary.isNotEmpty ||
            provider.displayDescription.isNotEmpty);
    return SingleChildScrollView(
      key: const ValueKey('model_detail_scroll_view'),
      controller: scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        horizontalPadding, // Left
        MediaQuery.of(context).padding.top, // Top
        horizontalPadding, // Right
        MediaQuery.of(context).size.height * 0.02,
      ),
      child: Center(
          child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxWidth: wide
                      ? CortexDesign.pageWidth
                      : CortexDesign.readingWidth),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ModelHeader(provider: provider),
                    const SizedBox(height: 24),
                    if (wide)
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: info),
                            const SizedBox(width: 20),
                            Expanded(flex: 2, child: features),
                          ])
                    else ...[
                      info,
                      if (provider.parsedFeatures.isNotEmpty) ...[
                        const _Spacing(),
                        features
                      ]
                    ],
                    const SizedBox(height: 84),
                  ]))),
    );
  }
}

/// A simple, consistent spacing widget used between sections.
class _Spacing extends StatelessWidget {
  const _Spacing();

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: MediaQuery.of(context).size.height * 0.015);
  }
}
