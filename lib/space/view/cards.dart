part of '../view.dart';

class _Surface extends StatelessWidget {
  const _Surface({required this.child, this.outlined = true});
  final Widget child;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(28);
    return GlassClip(
      radius: radius,
      child: Material(
        color: CortexGlass.fill,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: outlined
              ? BorderSide(color: CortexGlass.line)
              : BorderSide.none,
        ),
        child: child,
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.file,
    required this.starred,
    required this.open,
    required this.options,
  });
  final SpaceFile file;
  final bool starred;
  final VoidCallback open, options;

  @override
  Widget build(BuildContext context) {
    final ink = CortexGlass.ink;
    final icon = file.audio
        ? Icons.music_note_outlined
        : file.video
        ? Icons.play_circle_outline
        : file.extension == '.html'
        ? Icons.language
        : Icons.description_outlined;
    final preview = Center(
      child: VertexIcon(
        icon,
        size: 28,
        color: AppColors.currentTheme == 'light'
            ? const Color(0xFF476290)
            : const Color(0xFFB5C8F2),
      ),
    );
    return Material(
      color: CortexGlass.fill,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: CortexGlass.line),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (file.image)
            Image.file(
              File(file.path),
              fit: BoxFit.cover,
              cacheWidth: 480,
              errorBuilder: (_, _, _) => preview,
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: file.video ? VideoCard(path: file.path) : preview,
                ),
                Divider(height: 1, color: CortexGlass.line),
                Padding(
                  padding: const EdgeInsets.all(11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OverflowText(
                        text: file.name,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 15,
                          color: ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      OverflowText(
                        text: file.extension.isEmpty
                            ? AppLocalizations.of(context)!.actionFile
                            : file.extension.substring(1).toUpperCase(),
                        maxLines: 1,
                        style: TextStyle(
                          color: ink.withValues(alpha: .68),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          Positioned.fill(
            child: Semantics(
              label: file.name,
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: open,
                onLongPress: options,
              ),
            ),
          ),
          if (starred)
            const PositionedDirectional(
              start: 9,
              top: 9,
              child: IgnorePointer(
                child: CircleAvatar(
                  radius: 13,
                  backgroundColor: Colors.black54,
                  child: VertexIcon(
                    Icons.star_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          PositionedDirectional(
            end: 0,
            top: 0,
            child: IconButton(
              tooltip: AppLocalizations.of(context)!.spaceMore,
              onPressed: options,
              icon: CircleAvatar(
                radius: 13,
                backgroundColor: file.image
                    ? Colors.black45
                    : Colors.transparent,
                child: VertexIcon(
                  Icons.more_horiz,
                  color: file.image ? Colors.white : ink,
                  size: 19,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
