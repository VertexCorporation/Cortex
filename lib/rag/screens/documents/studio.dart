part of '../documents.dart';

enum _StudyOutput { audioLesson, podcast, presentation }

class _LearningStudioCard extends StatelessWidget {
  const _LearningStudioCard({
    required this.selectedCount,
    required this.onChoose,
  });

  final int selectedCount;
  final ValueChanged<_StudyOutput> onChoose;

  @override
  Widget build(BuildContext context) {
    final isTurkish = Localizations.localeOf(context).languageCode == 'tr';
    final text = AppColors.primaryColor.inverted;
    final accent = AppColors.primaryColor;
    final enabled = selectedCount > 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VertexIcon(Icons.auto_awesome_rounded, color: accent, size: 21),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  isTurkish
                      ? 'Cortex Öğrenme Stüdyosu'
                      : 'Cortex Learning Studio',
                  style: TextStyle(
                    color: text,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (enabled)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    isTurkish
                        ? '$selectedCount kaynak'
                        : '$selectedCount sources',
                    style: TextStyle(color: accent, fontSize: 11),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isTurkish
                ? 'Seçtiğin güvenilir belgelerden dinlenebilir ders, podcast veya sunum hazırla.'
                : 'Turn trusted documents you choose into a listenable lesson, podcast, or presentation.',
            style: TextStyle(
              color: text.withValues(alpha: 0.72),
              height: 1.4,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 13),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StudioAction(
                icon: Icons.headphones_rounded,
                label: isTurkish ? 'Sesli ders' : 'Audio lesson',
                enabled: enabled,
                onTap: () => onChoose(_StudyOutput.audioLesson),
              ),
              _StudioAction(
                icon: Icons.graphic_eq_rounded,
                label: 'Podcast',
                enabled: enabled,
                onTap: () => onChoose(_StudyOutput.podcast),
              ),
              _StudioAction(
                icon: Icons.slideshow_rounded,
                label: isTurkish ? 'Sunum' : 'Slides',
                enabled: enabled,
                onTap: () => onChoose(_StudyOutput.presentation),
              ),
            ],
          ),
          if (!enabled) ...[
            const SizedBox(height: 9),
            Text(
              isTurkish
                  ? 'Önce aşağıdan en az bir belge seç.'
                  : 'Select at least one document below to get started.',
              style: TextStyle(
                color: text.withValues(alpha: 0.54),
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StudioAction extends StatelessWidget {
  const _StudioAction({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.primaryColor.inverted;
    return Material(
      color: color.withValues(alpha: enabled ? 0.08 : 0.035),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              VertexIcon(
                icon,
                size: 16,
                color: color.withValues(alpha: enabled ? 1 : 0.4),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: color.withValues(alpha: enabled ? 1 : 0.4),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
