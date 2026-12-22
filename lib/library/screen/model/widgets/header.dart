import 'package:cortex/design.dart';
// lib/library/screen/model/widgets/header.dart

import 'package:cortex/app.dart';
import 'package:cortex/local_media.dart';
import 'package:cortex/performance/file_probe_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import '../../../../../l10n/app_localizations.dart';
import '../../../../../theme.dart';
import '../../../providers/details.dart';

class ModelHeader extends StatelessWidget {
  final ModelDetailProvider provider;

  const ModelHeader({
    super.key,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final model = provider.currentCapabilitiesSource ?? provider.mainModel!;
    final ink = AppColors.primaryColor.inverted;
    final logo =
        CortexDesign.iconSize(MediaQuery.sizeOf(context).width, tier: 3);
    final details = <String>[
      if (model.hasDeclaredSource &&
          model.source.isNotEmpty &&
          model.source != 'user')
        model.source,
      if (provider.displayContext.isNotEmpty)
        '${l.context} · ${provider.displayContext}',
      if (provider.displayModality.isNotEmpty) provider.displayModality,
      if (!model.isServerSide && (model.size ?? 0) > 0)
        '${l.storage} · ${model.size} MB',
      if (!model.isServerSide && (model.ram ?? 0) > 0)
        '${l.ram} · ${model.ramEstimated ? '≈ ' : ''}${model.ram} MB',
      if ((provider.mainModel!.variants?.length ?? 0) > 1)
        '${l.variants} · ${provider.mainModel!.variants!.length}',
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
            height: logo,
            width: logo,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                color: AppColors.secondaryColor,
                borderRadius: BorderRadius.circular(CortexDesign.radius)),
            child: _buildImage(provider.displayImagePath)),
        const SizedBox(width: 16),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(provider.displayTitle,
              style: CortexDesign.typography.headlineLarge
                  ?.copyWith(fontSize: 26, color: ink)),
          if (provider.displayProducer.isNotEmpty &&
              provider.displayProducer != 'Unknown')
            Text(provider.displayProducer,
                style:
                    TextStyle(fontSize: 16, color: ink.withValues(alpha: .7))),
          if (provider.selectedVariant != null &&
              provider.selectedVariant!.displayTitle != provider.displayTitle)
            Text(provider.selectedVariant!.displayTitle,
                style: TextStyle(color: ink, fontWeight: FontWeight.w600)),
        ])),
      ]),
      if (details.isNotEmpty) ...[
        const SizedBox(height: 18),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final detail in details)
            DecoratedBox(
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border)),
                child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    child: Text(detail,
                        style: TextStyle(
                            fontSize: 13,
                            color: ink,
                            fontWeight: FontWeight.w500))))
        ]),
      ],
    ]);
  }

  Widget _buildImage(String imagePath) {
    final svgColorFilter =
        ColorFilter.mode(AppColors.primaryColor.inverted, BlendMode.srcIn);

    final fallbackImage = Padding(
      padding: const EdgeInsets.all(12.0),
      child: SvgPicture.asset(
        'assets/icons/self.svg',
        height: CortexDesign.icon,
        width: CortexDesign.icon,
        fit: BoxFit.contain,
        colorFilter: svgColorFilter,
      ),
    );

    final isAsset = imagePath.startsWith('assets/');
    final localExists =
        !isAsset && !kIsWeb && FileProbeCache.shared.existsSync(imagePath);

    if (imagePath.toLowerCase().endsWith('.svg')) {
      if (isAsset) {
        return Padding(
          padding: const EdgeInsets.all(12.0),
          child: SvgPicture.asset(
            imagePath,
            height: CortexDesign.icon,
            width: CortexDesign.icon,
            fit: BoxFit.contain,
            colorFilter: svgColorFilter,
          ),
        );
      }
      if (localExists) {
        final localSvg = localSvgFile(
          imagePath,
          fit: BoxFit.contain,
          colorFilter: svgColorFilter,
        );
        if (localSvg != null) {
          return Padding(
            padding: const EdgeInsets.all(12.0),
            child: localSvg,
          );
        }
      }
      return fallbackImage;
    }

    final ImageProvider imageProvider;
    if (isAsset) {
      imageProvider = AssetImage(imagePath);
    } else if (localExists) {
      imageProvider = localFileImage(imagePath) ??
          const AssetImage('assets/icons/transparent.png');
    } else {
      imageProvider = const AssetImage('assets/icons/transparent.png');
    }

    return Image(
      image: imageProvider,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallbackImage,
    );
  }
}
