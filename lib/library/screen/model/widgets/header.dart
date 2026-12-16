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
    final localizations = AppLocalizations.of(context)!;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final mainModel = provider.mainModel!;
    final capabilitiesSource = provider.currentCapabilitiesSource ?? mainModel;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(CortexDesign.visualWidth(screenWidth) * 0.04),
                color: AppColors.secondaryColor,
              ),
              child: _buildImage(provider.displayImagePath),
            ),
          ),
        ),
        SizedBox(width: CortexDesign.visualWidth(screenWidth) * 0.05),
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                provider.displayTitle,
                style: TextStyle(
                  color: AppColors.primaryColor.inverted,
                  fontSize: CortexDesign.visualWidth(screenWidth) * 0.06,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: CortexDesign.visualWidth(screenWidth) * 0.01),
              Text(
                provider.displayProducer,
                style: TextStyle(
                  color: AppColors.quinaryColor,
                  fontSize: CortexDesign.visualWidth(screenWidth) * 0.04,
                ),
              ),
              SizedBox(height: CortexDesign.visualWidth(screenWidth) * 0.02),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, animation) =>
                    FadeTransition(opacity: animation, child: child),
                child: Column(
                  key: ValueKey(provider.selectedBaseModelId ?? 'local'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!capabilitiesSource.isServerSide) ...[
                      _InfoRow(
                        label: localizations.storage,
                        value: capabilitiesSource.size != null
                            ? '${capabilitiesSource.size} MB'
                            : localizations.notAvailable,
                        iconPath: 'assets/icons/storage.svg',
                      ),
                      SizedBox(height: CortexDesign.visualWidth(screenWidth) * 0.02),
                      _InfoRow(
                        label: localizations.ram,
                        value: capabilitiesSource.ram != null
                            ? '${capabilitiesSource.ram} MB'
                            : localizations.notAvailable,
                        iconPath: 'assets/icons/intelligence.svg',
                      ),
                    ] else ...[
                      _InfoRow(
                        label: localizations.modality,
                        value: provider.displayModality,
                        iconPath: 'assets/icons/transition.svg',
                      ),
                      SizedBox(height: CortexDesign.visualWidth(screenWidth) * 0.02),
                      _InfoRow(
                        label: localizations.context,
                        value: provider.displayContext,
                        iconPath: 'assets/icons/context.svg',
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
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

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final String iconPath;

  const _InfoRow({
    required this.label,
    required this.value,
    required this.iconPath,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    return Row(
      children: [
        SvgPicture.asset(
          iconPath,
          width: CortexDesign.icon,
          height: CortexDesign.icon,
          colorFilter:
              ColorFilter.mode(AppColors.quinaryColor, BlendMode.srcIn),
        ),
        SizedBox(width: CortexDesign.visualWidth(screenWidth) * 0.02),
        Expanded(
          child: Text(
            '$label: $value',
            style: TextStyle(
              color: AppColors.quinaryColor,
              fontSize: CortexDesign.visualWidth(screenWidth) * 0.04,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ],
    );
  }
}
