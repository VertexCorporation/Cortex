part of '../tiles.dart';

class _VideoAttachmentCard extends StatefulWidget {
  final String path;
  final double width;
  final double height;
  final double borderRadius;
  final bool isTablet;
  final double screenWidth;

  const _VideoAttachmentCard({
    required this.path,
    required this.width,
    required this.height,
    required this.borderRadius,
    required this.isTablet,
    required this.screenWidth,
  });

  @override
  State<_VideoAttachmentCard> createState() => _VideoAttachmentCardState();
}

class _VideoAttachmentCardState extends State<_VideoAttachmentCard> {
  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(widget.borderRadius);

    return Material(
      color: Colors.transparent,
      borderRadius: borderRadius,
      clipBehavior: Clip.hardEdge, // PERFORMANCE: hardEdge avoids saveLayer
      child: InkWell(
        borderRadius: borderRadius,
        onTap: () => Navigator.push(context, VideoViewer.route(widget.path)),
        child: Ink(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: AppColors.tertiaryColor.withValues(alpha: 0.2),
            borderRadius: borderRadius,
            border: Border.all(
              color: AppColors.primaryColor.inverted.withValues(alpha: 0.01),
              width: 1,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: borderRadius,
                child: ArtVideoPreview(path: widget.path),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.06),
                        Colors.black.withValues(alpha: 0.2),
                      ],
                    ),
                  ),
                ),
              ),
              Center(
                child: VertexIcon(
                  Icons.play_arrow_rounded,
                  size: CortexDesign.icon,
                  color: AppColors.action,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
