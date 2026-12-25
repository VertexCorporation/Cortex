part of '../documents.dart';

// ---------------------------------------------------------------------
// Document tile
// ---------------------------------------------------------------------

class _DocumentTile extends StatelessWidget {
  final RagDocument document;
  final bool isSelected;
  final bool isIndexing;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _DocumentTile({
    required this.document,
    required this.isSelected,
    required this.isIndexing,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final inverted = AppColors.primaryColor.inverted;
    final ext = _extensionOf(document.filePath);
    final icon = _iconFor(ext);
    final color = inverted;

    final String statusText = switch (document.status) {
      RagDocumentStatus.pending => l10n.ragStatusIndexing,
      RagDocumentStatus.indexed => l10n.ragStatusReady,
      RagDocumentStatus.failed => l10n.ragStatusFailed,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: isSelected
            ? AppColors.primaryColor.withValues(alpha: 0.08)
            : AppColors.primaryColor.withValues(alpha: 0.03),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isSelected
                ? AppColors.primaryColor.withValues(alpha: 0.4)
                : AppColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: VertexIcon(icon, color: color, size: CortexDesign.icon),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OverflowText(
                        text: document.title.isEmpty
                            ? l10n.ragEmptyTitle
                            : document.title,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: inverted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      OverflowText(
                        text: '${_formatBytes(document.sizeBytes)} · $statusText',
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: inverted.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isIndexing || document.status == RagDocumentStatus.pending)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: ActionShimmer(),
                  )
                else if (document.status == RagDocumentStatus.failed)
                  IconButton(
                    onPressed: onTap,
                    tooltip: l10n.ragStatusFailed,
                    icon: SvgPicture.asset(
                      'assets/icons/regenerate.svg',
                      width: CortexDesign.icon,
                      height: CortexDesign.icon,
                      colorFilter: ColorFilter.mode(
                        Colors.redAccent,
                        BlendMode.srcIn,
                      ),
                    ),
                  )
                else if (isSelected)
                  SvgPicture.asset(
                    'assets/icons/checkmark.svg',
                    width: CortexDesign.icon,
                    height: CortexDesign.icon,
                    colorFilter: ColorFilter.mode(
                      AppColors.primaryColor,
                      BlendMode.srcIn,
                    ),
                  )
                else
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: inverted.withValues(alpha: 0.25),
                        width: 2,
                      ),
                    ),
                  ),
                IconButton(
                  onPressed: onDelete,
                  tooltip: l10n.delete,
                  icon: SvgPicture.asset(
                    'assets/icons/delete.svg',
                    width: CortexDesign.icon,
                    height: CortexDesign.icon,
                    colorFilter: ColorFilter.mode(
                      inverted.withValues(alpha: 0.45),
                      BlendMode.srcIn,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _extensionOf(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return '';
    return path.substring(dot + 1).toLowerCase();
  }

  IconData _iconFor(String ext) {
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'doc':
      case 'docx':
        return Icons.description_rounded;
      case 'xls':
      case 'xlsx':
      case 'csv':
      case 'tsv':
        return Icons.table_chart_rounded;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow_rounded;
      case 'txt':
      case 'md':
      case 'rtf':
        return Icons.article_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

// ---------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------

class _EmptyState extends StatelessWidget {
  final Widget icon;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onAction;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final inverted = AppColors.primaryColor.inverted;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: inverted,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: inverted.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(height: 22),
            _StadiumButton(label: actionLabel, onTap: onAction),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Bottom bar (selection + enable/disable)
// ---------------------------------------------------------------------

class _BottomBar extends StatelessWidget {
  final int selectedCount;
  final bool isEnabled;
  final VoidCallback onApply;
  final VoidCallback onDisable;

  const _BottomBar({
    required this.selectedCount,
    required this.isEnabled,
    required this.onApply,
    required this.onDisable,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final inverted = AppColors.primaryColor.inverted;
    final canApply = selectedCount > 0;

    final String label;
    if (isEnabled) {
      label = l10n.ragDisableChat;
    } else {
      label = l10n.ragEnableChat;
    }

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        decoration: BoxDecoration(
          color: AppColors.background,
          border: Border(top: BorderSide(color: AppColors.border, width: 0.6)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                canApply
                    ? l10n.ragSelected(selectedCount)
                    : l10n.ragNoSelectionHint,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: inverted.withValues(alpha: 0.6),
                ),
              ),
            ),
            const SizedBox(width: 12),
            _StadiumButton(
              label: label,
              onTap: isEnabled ? onDisable : (canApply ? onApply : () {}),
              isEnabled: isEnabled || canApply,
              isDestructive: isEnabled,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Shared stadium button
// ---------------------------------------------------------------------

class _StadiumButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool isEnabled;
  final bool isDestructive;

  const _StadiumButton({
    required this.label,
    required this.onTap,
    this.isEnabled = true,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final inverted = AppColors.primaryColor.inverted;

    return Material(
      color: !isEnabled
          ? inverted.withValues(alpha: 0.12)
          : isDestructive
          ? Colors.redAccent.withValues(alpha: 0.15)
          : inverted,
      shape: StadiumBorder(
        side: isDestructive
            ? BorderSide(color: Colors.redAccent.withValues(alpha: 0.6))
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isEnabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: !isEnabled
                  ? inverted.withValues(alpha: 0.4)
                  : isDestructive
                  ? Colors.redAccent
                  : AppColors.primaryColor,
            ),
          ),
        ),
      ),
    );
  }
}
