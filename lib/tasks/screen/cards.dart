part of '../screen.dart';

extension _TasksScreenStateCards on _TasksScreenState {
  Widget _buildEmptyState(Color inverted, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          VertexIcon(Icons.checklist_rounded,size:56,color:inverted.withValues(alpha:.25)),
          const SizedBox(height: 18),
          Text(
            l10n.tasksEmptyTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: inverted,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.tasksEmptyBody,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              color: inverted.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 22),
          _addTaskButton(inverted, l10n),
        ],
      ),
    );
  }

  Widget _buildTaskCard(
    CortexTask task,
    Color inverted,
    AppLocalizations l10n,
  ) {
    final dueAt = task.dueAt;
    return AnimatedContainer(
      key: ValueKey(task.id),
      duration: CortexDesign.motion,
      decoration: BoxDecoration(
        color: CortexGlass.fill,
        borderRadius: BorderRadius.circular(CortexDesign.radius),
        border: Border.all(color: CortexGlass.line),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12),
        child: Row(
          children: [
            Semantics(
              button: true,
              checked: task.isDone,
              label: task.title,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _toggle(task),
                child: AnimatedContainer(
                  duration: CortexDesign.motion,
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: task.isDone ? AppColors.action : Colors.transparent,
                    border: Border.all(
                      color: task.isDone
                          ? AppColors.action
                          : inverted.withValues(alpha: 0.28),
                      width: 1.5,
                    ),
                  ),
                  child: task.isDone
                      ? VertexIcon(
                          Icons.check_rounded,
                          size: 17,
                          color: AppColors.action.inverted,
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: CortexDesign.motion,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: inverted.withValues(alpha: task.isDone ? 0.45 : 1),
                      decoration: task.isDone
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                    child: Text(task.title),
                  ),
                  if (dueAt != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      '${MaterialLocalizations.of(context).formatShortDate(dueAt)} · ${TimeOfDay.fromDateTime(dueAt).format(context)}',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: inverted.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.delete,
              onPressed: () => _delete(task),
              icon: SvgPicture.asset(
                'assets/icons/delete.svg',
                width: CortexDesign.iconSmall,
                height: CortexDesign.iconSmall,
                colorFilter: ColorFilter.mode(
                  inverted.withValues(alpha: 0.45),
                  BlendMode.srcIn,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addTaskButton(Color inverted, AppLocalizations l10n) {
    return Material(
      color: inverted,
      borderRadius: BorderRadius.circular(CortexDesign.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(CortexDesign.radius),
        onTap: _addTask,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              VertexIcon(
                Icons.add_rounded,
                size: 19,
                color: AppColors.primaryColor,
              ),
              const SizedBox(width: 8),
              Text(
                l10n.add,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
