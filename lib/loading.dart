import 'l10n/app_localizations.dart';

import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import 'glass.dart';

enum LoadingLayout { plugins, picker, files, tasks, grid, rows }

/// One shimmer per viewport. Keep the placeholder out of focus and scroll order.
class CortexSkeleton extends StatelessWidget {
  final LoadingLayout layout;
  final int columns;
  final bool showHeader;
  const CortexSkeleton(this.layout, {super.key, this.columns = 2, this.showHeader = true});
  @override
  Widget build(BuildContext context) {
    final compact = layout == LoadingLayout.picker;
    final plugins = layout == LoadingLayout.plugins;
    final tasks = layout == LoadingLayout.tasks;
    final files = layout == LoadingLayout.files;
    final grid = layout == LoadingLayout.grid || files;
    final count = plugins || grid ? columns : 1;
    final ink = CortexGlass.ink;
    Widget bar(double? w, double h, [double r = 6]) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(r),
      ),
    );
    Widget cell(int i) => grid
        ? AspectRatio(aspectRatio: 1, child: bar(null, 100, 16))
        : Row(
            crossAxisAlignment: plugins
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              if (tasks)
                bar(21, 21, 20)
              else
                bar(compact ? 32 : 36, compact ? 32 : 36, 10),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(
                      widthFactor: i.isEven ? .72 : .55,
                      child: bar(null, 13),
                    ),
                    if (!compact) ...[const SizedBox(height: 9), bar(null, 10)],
                    if (plugins) ...[
                      const SizedBox(height: 5),
                      FractionallySizedBox(
                        widthFactor: .8,
                        child: bar(null, 10),
                      ),
                    ],
                  ],
                ),
              ),
              if (!compact) ...[const SizedBox(width: 6), bar(12, 12)],
            ],
          );
    if (compact) {
      // Leave 24 on both sides of three 32-high rows with two 16-high gaps.
      // The keyboard may cap the panel height. Only show whole rows.
      return LayoutBuilder(
        builder: (context, bounds) {
          final rows = bounds.maxHeight >= 144 ? 3 : bounds.maxHeight >= 96 ? 2 : 1;
          return SizedBox(
            height: 48.0 * rows + 32,
            child: _shimmer(
              context,
              ink,
              Padding(
                padding: EdgeInsets.symmetric(horizontal: showHeader ? 16 : 0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < rows; i++) ...[
                      if (i > 0) const SizedBox(height: 16),
                      cell(i),
                    ],
                  ],
                ),
              ),
              scroll: false,
            ),
          );
        },
      );
    }
    final shape = Padding(
      padding: EdgeInsets.fromLTRB(showHeader ? 16 : 0, tasks ? 86 : 10, showHeader ? 16 : 0, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (plugins && showHeader) ...[
            Row(
              children: [
                for (int i = 0; i < 4; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: bar(null, 34, 20),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 28),
            bar(112, 18),
            const SizedBox(height: 24),
          ],
          if (tasks) ...[bar(null, 72, 20), const SizedBox(height: 24)],
          for (var i = 0; i < 12; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: files ? 14 : plugins ? 36 : 20,
              ),
              child: Row(
                children: [
                  for (int j = 0; j < count; j++) ...[
                    if (j > 0) SizedBox(width: files ? 14 : 20),
                    Expanded(child: cell(i + j)),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
    return _shimmer(context, ink, shape);
  }

  Widget _shimmer(BuildContext context, Color ink, Widget shape, {bool scroll = true}) {
    final base = ink.withValues(alpha: .075);
    final content = MediaQuery.disableAnimationsOf(context)
        ? ColorFiltered(
            colorFilter: ColorFilter.mode(base, BlendMode.srcIn),
            child: shape,
          )
        : Shimmer.fromColors(
            baseColor: base,
            highlightColor: ink.withValues(alpha: .18),
            child: shape,
          );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: scroll
            ? SingleChildScrollView(
                primary: false,
                physics: const NeverScrollableScrollPhysics(),
                child: content,
              )
            : content,
      ),
    );
  }
}

/// Compact placeholder for an action whose control stays in the layout.
class ActionShimmer extends StatelessWidget {
  const ActionShimmer({super.key, this.color, this.preview = false});
  final Color? color;
  final bool preview;
  @override
  Widget build(BuildContext context) {
    final ink = color ?? IconTheme.of(context).color ?? CortexGlass.ink;
    final shape = preview
        ? AspectRatio(
            aspectRatio: 16 / 9,
            child: ColoredBox(color: ink),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
    return Semantics(
      label: AppLocalizations.of(context)?.surfaceLoading,
      child: MediaQuery.disableAnimationsOf(context)
          ? Opacity(opacity: .5, child: shape)
          : Shimmer.fromColors(
              baseColor: ink.withValues(alpha: preview ? .08 : .28),
              highlightColor: ink.withValues(alpha: preview ? .2 : 1),
              child: shape,
            ),
    );
  }
}
