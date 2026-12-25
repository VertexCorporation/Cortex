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

class _Document extends StatefulWidget {
  const _Document({required this.file, required this.share});
  final SpaceFile file;
  final VoidCallback share;
  @override
  State<_Document> createState() => _DocumentState();
}

class _DocumentState extends State<_Document> {
  late final Future<String?> _text = _read();
  Future<String?> _read() async {
    final file = File(widget.file.path);
    if (await file.length() > 10 * 1024 * 1024) return null;
    final ext = widget.file.extension;
    if (ext == '.patch') return file.readAsString();
    if (ext.isEmpty || !DocTextExtractor.supportsOnDevice(ext.substring(1))) {
      return null;
    }
    return DocTextExtractor().extractText(file.path);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final file = widget.file;
    return Scaffold(
      appBar: AppBar(
        title: Text(file.name),
        actions: [
          IconButton(
            icon: const VertexIcon(Icons.ios_share),
            tooltip: l.share,
            onPressed: widget.share,
          ),
        ],
      ),
      body: file.extension == '.pdf'
          ? PdfViewer.file(file.path)
          : FutureBuilder<String?>(
              future: _text,
              builder: (_, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const CortexSkeleton(LoadingLayout.files);
                }
                if (snapshot.data?.trim().isNotEmpty != true) {
                  return Center(
                    child: TextButton.icon(
                      onPressed: widget.share,
                      icon: const VertexIcon(Icons.ios_share),
                      label: Text(l.share),
                    ),
                  );
                }
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: SelectableText(snapshot.data!),
                );
              },
            ),
    );
  }
}
