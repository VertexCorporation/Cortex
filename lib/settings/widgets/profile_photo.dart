import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../brand/icon.dart';
import '../../glass.dart';

class ProfilePhoto extends StatelessWidget {
  const ProfilePhoto({
    super.key,
    required this.url,
    required this.size,
    this.fallback,
    this.loading = false,
  });
  final Widget? fallback;
  final bool loading;
  final String? url;
  final double size;
  @override
  Widget build(BuildContext context) {
    final placeholder =
        fallback ??
        ColoredBox(
          color: CortexGlass.fill,
          child: Center(
            child: VertexIcon(Icons.person_outline, size: size * .48),
          ),
        );
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: AnimatedSwitcher(
          duration: profileFade(context),
          child: loading
              ? const ProfileShimmer()
              : url?.startsWith('https://') != true
              ? placeholder
              : Image.network(
                  url!,
                  key: ValueKey(url),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => placeholder,
                  frameBuilder: (context, child, frame, sync) =>
                      AnimatedSwitcher(
                        duration: profileFade(context),
                        child: frame == null ? const ProfileShimmer() : child,
                      ),
                ),
        ),
      ),
    );
  }
}

Duration profileFade(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 160);

class ProfileShimmer extends StatelessWidget {
  const ProfileShimmer({super.key});
  @override
  Widget build(BuildContext context) => Shimmer.fromColors(
    enabled: !MediaQuery.disableAnimationsOf(context),
    baseColor: CortexGlass.ink.withValues(alpha: .08),
    highlightColor: CortexGlass.ink.withValues(alpha: .19),
    child: const ColoredBox(color: Colors.white, child: SizedBox.expand()),
  );
}
