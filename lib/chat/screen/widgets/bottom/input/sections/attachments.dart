part of '../sections.dart';

// --- Multi-File Attachment Preview ---
class AttachmentPreviewSection extends StatelessWidget {
  final double screenWidth;
  final bool isTablet;

  const AttachmentPreviewSection({
    super.key,
    required this.screenWidth,
    required this.isTablet,
  });

  @override
  Widget build(BuildContext context) {
    final inputProvider = context.watch<InputProvider>();
    final attachments = inputProvider.attachments;
    final bool isDesktop = screenWidth >= 800;

    final double itemSize =
        isDesktop ? 80.0 : (isTablet ? screenWidth * 0.15 : screenWidth * 0.20);
    final double padding =
        isDesktop ? 12.0 : (isTablet ? screenWidth * 0.02 : 12.0);

    return AttachmentListWithFog(
      attachments: attachments,
      itemSize: itemSize,
      padding: padding,
      onRemove: (index) {
        inputProvider.removeAttachmentAt(index);
      },
    );
  }
}

class AttachmentListWithFog extends StatefulWidget {
  final List<InputAttachment> attachments;
  final double itemSize;
  final double padding;
  final Function(int) onRemove;

  const AttachmentListWithFog({
    super.key,
    required this.attachments,
    required this.itemSize,
    required this.padding,
    required this.onRemove,
  });

  @override
  State<AttachmentListWithFog> createState() => _AttachmentListWithFogState();
}

class _AttachmentListWithFogState extends State<AttachmentListWithFog>
    with TickerProviderStateMixin {
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();
  final ScrollController _scrollController = ScrollController();
  late List<InputAttachment> _displayedItems;
  AnimationController? _syncController;

  @override
  void initState() {
    super.initState();
    _displayedItems = List.from(widget.attachments);
  }

  @override
  void didUpdateWidget(AttachmentListWithFog oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncList();
  }

  void _syncList() {
    final newItems = widget.attachments;

    if (newItems.length > _displayedItems.length) {
      for (int i = 0; i < newItems.length; i++) {
        if (i >= _displayedItems.length || newItems[i] != _displayedItems[i]) {
          _displayedItems.insert(i, newItems[i]);
          _listKey.currentState?.insertItem(i);

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _scrollController.animateTo(
                _scrollController.position.maxScrollExtent,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          });

          if (newItems.length == _displayedItems.length) break;
        }
      }
    } else if (newItems.length < _displayedItems.length) {
      for (int i = 0; i < _displayedItems.length; i++) {
        if (i >= newItems.length || _displayedItems[i] != newItems[i]) {
          final removedItem = _displayedItems[i];
          _displayedItems.removeAt(i);
          _listKey.currentState?.removeItem(
            i,
            (context, animation) =>
                _buildItem(removedItem, animation, i, isRemoving: true),
            duration: const Duration(milliseconds: 300),
          );

          _syncController?.dispose();
          _syncController = AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 300),
          )
            ..addListener(() {
              if (mounted) {
                try {
                  context.read<ScrollService>().updateButtonVisibility();
                } catch (_) {}
              }
            })
            ..forward();

          if (newItems.length == _displayedItems.length) break;
          i--;
        }
      }
    }
  }

  @override
  void dispose() {
    _syncController?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildItem(
    InputAttachment attachment,
    Animation<double> animation,
    int index, {
    bool isRemoving = false,
  }) {
    return FadeTransition(
      opacity: animation,
      child: SizeTransition(
        sizeFactor: animation,
        axis: Axis.horizontal,
        child: Padding(
          padding: const EdgeInsets.only(right: 12.0),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AttachmentItem(attachment: attachment, size: widget.itemSize),
              if (!isRemoving)
                Positioned(
                  top: 2,
                  right: -6,
                  child: GestureDetector(
                    onTap: () => widget.onRemove(index),
                    child: Container(
                      padding: const EdgeInsets.all(4.0),
                      decoration: const BoxDecoration(
                        color: Colors.black87,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black38,
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          )
                        ],
                      ),
                      child: const VertexIcon(
                        Icons.close_rounded,
                        size: CortexDesign.icon,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        height: widget.attachments.isNotEmpty
            ? widget.itemSize + (widget.padding * 2)
            : 0,
        width: double.infinity,
        child: widget.attachments.isNotEmpty
            ? ScrollFogHorizontal(
                scrollController: _scrollController,
                child: AnimatedList(
                  key: _listKey,
                  controller: _scrollController,
                  clipBehavior: Clip.none,
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.padding,
                    vertical: widget.padding,
                  ),
                  initialItemCount: _displayedItems.length,
                  itemBuilder: (context, index, animation) {
                    if (index >= _displayedItems.length) {
                      return const SizedBox.shrink();
                    }
                    return _buildItem(_displayedItems[index], animation, index);
                  },
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}

// --- Attachment Item ---
class AttachmentItem extends StatelessWidget {
  final InputAttachment attachment;
  final double size;

  const AttachmentItem({
    super.key,
    required this.attachment,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    if (attachment.type == AttachmentType.image) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8.0),
        child: Image(
          image: attachment.displayImage,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (ctx, err, stack) => VertexIcon(
              size: CortexDesign.icon,
              Icons.broken_image,
              color: AppColors.tertiaryColor),
        ),
      );
    } else {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.tertiaryColor.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            VertexIcon(
              _getFileIcon(attachment.extension),
              size: CortexDesign.icon,
              color: AppColors.primaryColor.inverted,
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: OverflowText(
                text: attachment.extension.replaceAll('.', '').toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryColor.inverted,
                ),
                maxLines: 1,
              ),
            )
          ],
        ),
      );
    }
  }

  IconData _getFileIcon(String ext) {
    switch (ext) {
      case '.pdf':
        return Icons.picture_as_pdf_rounded;
      case '.doc':
      case '.docx':
        return Icons.description_rounded;
      case '.xls':
      case '.xlsx':
      case '.csv':
        return Icons.table_chart_rounded;
      case '.txt':
      case '.md':
        return Icons.text_snippet_rounded;
      case '.json':
      case '.xml':
      case '.html':
      case '.dart':
      case '.js':
      case '.py':
        return Icons.code_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }
}
