import 'package:cortex/design.dart';
// cards.dart

import 'dart:async';
import 'dart:io';
import 'package:cortex/app.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart'; // Added import
import 'package:flutter_svg/svg.dart';
import 'package:path/path.dart' as path;
import 'package:cortex/l10n/app_localizations.dart';
import '../../../../internet.dart';
import '../../../../overflow.dart';
import '../../../../theme.dart';
import '../../../backend/data/entity.dart';
import '../../../backend/download/download.dart';
import '../../../backend/utils.dart';
import 'cancel.dart';
import 'sheet.dart';
import '../../../../server/user.dart';

/// This widget is now a cleaner, more focused component.
/// It primarily accepts a single [ModelEntity] for its static data,
/// which significantly reduces the number of constructor parameters ("prop drilling").
/// Live state (like download status) and callbacks are still passed in separately.
class ModelTile extends StatefulWidget {
  const ModelTile({
    super.key,
    required this.model,
    required this.isLastInColumn,
    required this.isSeeAll,
    required this.isDownloaded,
    this.manager,
    required this.compatibilityStatus,
    required this.onTileTap,
    required this.onRemoveRequested,
    required this.onChatPressed,
    required this.onDownloadPressed,
    required this.onCancelDownload,
    required this.onResumeDownload,
  });

  // --- The main data source is now the entity ---
  final ModelEntity model;

  // Live state and layout properties remain separate for clarity.
  final bool isLastInColumn;
  final bool isSeeAll;
  final bool isDownloaded;
  final DownloadManager? manager;
  final CompatibilityStatus compatibilityStatus;

  // Callbacks remain unchanged.
  final VoidCallback onTileTap;
  final Future<void> Function() onRemoveRequested;
  final VoidCallback onChatPressed;
  final VoidCallback onDownloadPressed;
  final VoidCallback onCancelDownload;
  final VoidCallback onResumeDownload;

  @override
  State<ModelTile> createState() => _ModelTileState();
}

class _ModelTileState extends State<ModelTile> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.manager?.addListener(_onDownloadStateChanged);
    if (widget.manager?.isDownloading ?? false) {
      _startTimer();
    }
  }

  @override
  void dispose() {
    widget.manager?.removeListener(_onDownloadStateChanged);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(ModelTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.manager != widget.manager) {
      oldWidget.manager?.removeListener(_onDownloadStateChanged);
      widget.manager?.addListener(_onDownloadStateChanged);
      if (widget.manager?.isDownloading ?? false) {
        if (_timer == null || !_timer!.isActive) _startTimer();
      } else {
        _stopTimer();
      }
    }
  }

  void _onDownloadStateChanged() {
    if (mounted) {
      final manager = widget.manager;
      if (manager == null) return;

      if (manager.isDownloading && (_timer == null || !_timer!.isActive)) {
        _startTimer();
      } else if (!manager.isDownloading && _timer != null) {
        _stopTimer();
      }
      setState(() {});
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (mounted) {
        setState(() {});
      } else {
        timer.cancel();
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final double w = CortexDesign.visualWidth(MediaQuery.sizeOf(context).width);

    // Logic now uses the entity's properties for clarity.
    final bool canLongPress = widget.model.isCustomModel || widget.isDownloaded;
    final Widget finalImageWidget = _buildImage(w);

    final gestureDetector = RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(
              duration: const Duration(milliseconds: 200)),
          (instance) => instance.onLongPress = canLongPress
              ? () {
                  HapticFeedback.lightImpact();
                  widget.onRemoveRequested();
                }
              : null,
        ),
      },
      child: _content(context, w, loc, finalImageWidget),
    );

    // The tile lives in a fixed per-card height slot (see
    // ModelsBackendUtils.calculateCategoryHeight). Clamp text scaling so
    // enlarged system fonts cannot push the tile past that slot; titles
    // already fade on a single line, and detail screens keep scaling freely.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: w * .008, horizontal: w * .005),
        child: Column(
          children: [
            gestureDetector,
            if (!widget.isLastInColumn) SizedBox(height: w * .01)
          ],
        ),
      ),
    );
  }

  /// Resolves the display title for models:
  /// - For media categories (image, audio, video): use series name
  /// - For offline series with variants: use series name
  /// - For everything else: use displayTitle
  String _resolveDisplayTitle(ModelEntity model) {
    final isMediaCategory = model.category == 'image' ||
        model.category == 'audio' ||
        model.category == 'video';
    final isOfflineSeries =
        !model.isServerSide && (model.variants?.isNotEmpty ?? false);

    if ((isMediaCategory || isOfflineSeries) &&
        model.series != null &&
        model.series!.isNotEmpty) {
      return model.series!;
    }
    return model.displayTitle;
  }

  Widget _buildButton(BuildContext context, double w, AppLocalizations loc) {
    const double radiusFactor = .08;
    final double h = CortexDesign.control;
    final double btnW = w * .25;
    final BorderRadius br = BorderRadius.circular(w * radiusFactor);
    final manager = widget.manager;

    final connection = context.watch<InternetProvider>();
    final local = !widget.model.isServerSide &&
        (widget.isDownloaded || (manager?.isDownloaded ?? false));
    if (connection.maintenanceOffline && !local) {
      return SizedBox(
        width: btnW, height: h,
        child: ElevatedButton(
          onPressed: null,
          style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(loc.modelMaintenance)),
        ),
      );
    }

    if (manager?.isDownloading ?? false) {
      return AnimatedCancelButton(
        key: ValueKey('cancel-${widget.model.id}'),
        onPressed: widget.onCancelDownload,
        width: btnW,
        height: h,
        borderRadius: w * radiusFactor,
        borderColor: AppColors.primaryColor.inverted,
        text: loc.cancel,
        fontSize: 14,
      );
    }

    if (manager?.isPaused ?? false) {
      return SizedBox(
        key: ValueKey('resume-${widget.model.id}'),
        width: btnW,
        height: h,
        child: ElevatedButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            widget.onResumeDownload();
          },
          style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3B82F6),
              shape: RoundedRectangleBorder(borderRadius: br),
              padding: EdgeInsets.zero),
          child:
              FittedBox(child: Text(loc.resume, style: _boldWhite(context, w))),
        ),
      );
    }

    // Logic uses the entity's properties for clarity.
    final bool showChatButton =
        (widget.isDownloaded || (manager?.isDownloaded ?? false)) ||
            widget.model.isCustomModel ||
            widget.model.isServerSide;
    if (showChatButton) {
      Widget chatBtn = ElevatedButton(
        onPressed: () {
          HapticFeedback.lightImpact();
          // Check Premium Access
          final isOnlineOrRP =
              widget.model.isServerSide || widget.model.category == 'roleplay';
          if (widget.model.isPremium || isOnlineOrRP) {
            final userProvider =
                Provider.of<UserProvider>(context, listen: false);
            if (!userProvider.subscription.isActive) {
              showPremiumBottomSheet(context);
              return;
            }
          }
          widget.onChatPressed();
        },
        style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF3B82F6),
            shape: RoundedRectangleBorder(borderRadius: br),
            padding: EdgeInsets.zero),
        child: FittedBox(
          child: Text(loc.chat, style: _boldWhite(context, w)),
        ),
      );

      return SizedBox(
        key: ValueKey('chat-${widget.model.id}'),
        width: btnW,
        height: h,
        child: chatBtn,
      );
    }

    final bool hasInternet = connection.isConnected;

    final bool isCompatible =
        widget.compatibilityStatus == CompatibilityStatus.compatible;
    bool isButtonEnabled;
    String buttonText;
    double fontSize = w * .035;

    // Use entity property 'isServerSide'.
    if (!widget.model.isServerSide && !hasInternet) {
      buttonText = loc.noInternetConnection;
      isButtonEnabled = false;
      fontSize = w * .028;
    } else if (isCompatible) {
      buttonText = loc.download;
      isButtonEnabled = true;
    } else {
      buttonText =
          (widget.compatibilityStatus == CompatibilityStatus.insufficientRAM
              ? loc.insufficientRAM
              : loc.insufficientStorage);
      isButtonEnabled = false;
      fontSize = w * .025;
    }

    return SizedBox(
      width: btnW,
      height: h,
      child: ElevatedButton(
        onPressed: isButtonEnabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onDownloadPressed();
              }
            : null,
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color>((s) =>
              s.contains(WidgetState.disabled)
                  ? AppColors.quaternaryColor
                  : AppColors.primaryColor.inverted),
          foregroundColor: WidgetStateProperty.resolveWith<Color>((s) =>
              s.contains(WidgetState.disabled)
                  ? AppColors.tertiaryColor
                  : AppColors.primaryColor),
          shape: WidgetStateProperty.all<RoundedRectangleBorder>(
              RoundedRectangleBorder(borderRadius: br)),
          padding: WidgetStateProperty.all<EdgeInsets>(EdgeInsets.zero),
        ),
        child: FittedBox(
            child: Text(buttonText,
                style: TextStyle(
                    fontSize: fontSize, fontWeight: FontWeight.bold))),
      ),
    );
  }

  /// It now passes the entire, type-safe [ModelEntity] to the helper function.
  /// It trusts that `widget.model.imagePath` is the definitive, correct path
  /// and no longer needs to perform any complex lookups.
  Widget _buildImage(double w) {
    // Use the pre-resolved path directly from the entity.
    // Provide a fallback just in case, for ultimate safety.
    final String resolvedImagePath =
        widget.model.imagePath ?? 'assets/icons/self.svg';

    final String variant = path.extension(resolvedImagePath).toLowerCase();
    final bool isFramedType = (variant == '.svg' || variant == '.png');
    double imgW = w * .14;
    double imgH = imgW;
    final Widget fallbackImage = _fallback(imgW, imgH);
    Widget imageContent;

    if (resolvedImagePath.endsWith('self.svg')) {
      // The framed container below adds w * .012 padding per side; keep the
      // fallback inside the padded frame instead of bleeding past it.
      imageContent = _fallback(imgW - w * .024, imgH - w * .024);
    } else {
      if (variant == '.svg') {
        imageContent = SvgPicture.asset(
            height: CortexDesign.icon,
            width: CortexDesign.icon,
            resolvedImagePath,
            fit: BoxFit.contain,
            colorFilter: ColorFilter.mode(
                AppColors.primaryColor.inverted, BlendMode.srcIn),
            placeholderBuilder: (_) => fallbackImage);
      } else {
        ImageProvider provider = resolvedImagePath.startsWith('assets/')
            ? AssetImage(resolvedImagePath)
            : FileImage(File(resolvedImagePath));

        // PERF: Prevent GC Jank. Constrain the decoded image size in RAM.
        // Without this, scrolling past a 4K custom model image would stutter.
        // Multiply by 3 to keep it sharp on high-DPI Retina screens.
        final int cacheSize = (imgW * 3).toInt().clamp(100, 300);
        provider = ResizeImage(provider, width: cacheSize, height: cacheSize);

        imageContent = Image(
            image: provider,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallbackImage);
      }
    }

    if (isFramedType) {
      imageContent = Container(
          width: imgW,
          height: imgH,
          // Width-relative: keeps the framed image inside the per-card height
          // slot (calculateCategoryHeight) on narrow screens, where a fixed
          // 6 px pad made the tile taller than its budget.
          padding: EdgeInsets.all(w * .012),
          decoration: BoxDecoration(
              color: AppColors.secondaryColor,
              borderRadius: BorderRadius.circular(w * .03)),
          child: imageContent);
    } else {
      imageContent = Container(
          width: imgW,
          height: imgH,
          clipBehavior: Clip.antiAlias,
          decoration:
              BoxDecoration(borderRadius: BorderRadius.circular(w * .03)),
          child: imageContent);
    }

    return imageContent;
  }

  Widget _fallback(double w, double h) => Container(
      width: w,
      height: h,
      color: AppColors.secondaryColor,
      child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: SvgPicture.asset(
              height: CortexDesign.icon,
              width: CortexDesign.icon,
              'assets/icons/self.svg',
              colorFilter: ColorFilter.mode(
                  AppColors.primaryColor.inverted, BlendMode.srcIn))));

  Widget _content(
      BuildContext context, double w, AppLocalizations loc, Widget img) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTileTap();
      },
      child: AnimatedContainer(
        padding: EdgeInsets.all(widget.isSeeAll ? w * .01 : w * .005),
        duration: const Duration(seconds: 1),
        child: Row(
          crossAxisAlignment: MediaQuery.sizeOf(context).width >= 600 ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            img,
            SizedBox(width: w * .014),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OverflowText(
                    // Use series name for models with series names: image, audio, video categories,
                    // and offline series models (which have variants).
                    text: _resolveDisplayTitle(widget.model),
                    style: TextStyle(
                        color: AppColors.primaryColor.inverted,
                        fontSize: 16,
                        fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: w * .005),
                  OverflowText(
                    text: widget.model.displaySummary.trim().isNotEmpty
                        ? widget.model.displaySummary
                        : (widget.model.variants?.isNotEmpty == true
                            ? loc.defaultSeriesDescription(
                                widget.model.displayTitle)
                            : loc.defaultModelDescription(
                                widget.model.displayTitle)),
                    maxLines: 2,
                    fadeLength: 6,
                    style: TextStyle(
                        color: AppColors.primaryColor.inverted
                            .withValues(alpha: .5),
                        fontSize: 12),
                  ),
                ],
              ),
            ),
            SizedBox(width: w * .01),
            _rightColumn(context, w, loc),
          ],
        ),
      ),
    );
  }

  Widget _rightColumn(BuildContext context, double w, AppLocalizations loc) {
    final tablet = MediaQuery.sizeOf(context).width >= 600;
    if (tablet && !(widget.manager?.isDownloading ?? false) && !(widget.manager?.isPaused ?? false)) {
      return SizedBox(width: 112, height: CortexDesign.control, child: _fade(_buildButton(context, w, loc)));
    }
    return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
              width: w * .2,
              height: w * .04,
              child: Center(child: _buildDownloadStatusText(loc, w))),
          SizedBox(height: w * .005),
          SizedBox(
              width: tablet ? 112 : w * .2,
              height: tablet ? CortexDesign.control : w * .09,
              child: _fade(_buildButton(context, w, loc))),
        ]);
  }

  Widget _buildDownloadStatusText(AppLocalizations loc, double w) {
    final manager = widget.manager;
    if (manager == null) return const SizedBox.shrink();
    if (manager.isDownloading) {
      final String text = manager.progress >= 95
          ? loc.finalPreparation
          : loc.downloaded(manager.progress.toStringAsFixed(0));
      return _fade(Text(text,
          textAlign: TextAlign.center,
          style: TextStyle(
              color: AppColors.primaryColor.inverted, fontSize: w * .03)));
    } else if (manager.isPaused) {
      return _fade(Text(loc.downloadPaused,
          style: TextStyle(
              color: AppColors.primaryColor.inverted, fontSize: w * .03)));
    }
    return const SizedBox.shrink();
  }

  Widget _fade(Widget child) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
      child: child);

  TextStyle _boldWhite(BuildContext ctx, double w) =>
      TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold);
}
