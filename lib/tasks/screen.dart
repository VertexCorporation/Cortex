import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/notifications/extrovert/service.dart';
import 'package:cortex/tasks/service.dart';
import 'package:cortex/tasks/task.dart';
import 'package:cortex/app.dart';
import 'package:cortex/appbar.dart';
import 'package:cortex/design.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import 'capacity.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final _service = TaskService();
  List<CortexTask> _tasks = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final tasks = await _service.load();
    if (!mounted) return;
    setState(() {
      _tasks = tasks;
      _loading = false;
    });
  }

  Future<void> _persist() => _service.save(_tasks);

  bool _mutating = false;

  Future<void> _mutate(Future<void> Function() change) async {
    if (_loading || _mutating) return;
    _mutating = true;
    try {
      await change();
    } finally {
      _mutating = false;
    }
  }

  Future<void> _addTask() => _mutate(_create);

  Future<void> _create() async {
    if (!allowNewTask(context, _tasks)) return;
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    DateTime? reminder;
    final title = await showCortexDialog<String>(
      context: context,
      builder: (dialogContext) => KeyboardInset(
        smoothJumps: true,
        child: StatefulBuilder(
        builder: (context, refresh) {
          final textColor = AppColors.primaryColor.inverted;
          final accent = AppColors.action;
          return Dialog(
            backgroundColor: CortexGlass.dialog,
            elevation: 0,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 20,
            ),
            shape: CortexGlass.shape,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: VertexIcon(
                            Icons.checklist_rounded,
                            color: accent,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.taskNewTitle,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: controller,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (value) =>
                          Navigator.pop(dialogContext, value),
                      style: TextStyle(color: textColor, fontFamily: 'Inter'),
                      decoration: InputDecoration(
                        hintText: l10n.taskInputHint,
                        filled: true,
                        fillColor: Theme.of(context)
                            .inputDecorationTheme
                            .fillColor,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            CortexDesign.radius,
                          ),
                          borderSide: BorderSide(color: CortexGlass.line),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            CortexDesign.radius,
                          ),
                          borderSide: BorderSide(color: accent, width: 1.4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: accent),
                        onPressed: () async {
                          final now = DateTime.now();
                          final date = await showDatePicker(
                            context: dialogContext,
                            initialDate: now,
                            firstDate: now,
                            lastDate: now.add(const Duration(days: 3650)),
                          );
                          if (date == null || !dialogContext.mounted) return;
                          final time = await showTimePicker(
                            context: dialogContext,
                            initialTime: TimeOfDay.fromDateTime(now),
                          );
                          if (time == null || !dialogContext.mounted) return;
                          refresh(
                            () => reminder = DateTime(
                              date.year,
                              date.month,
                              date.day,
                              time.hour,
                              time.minute,
                            ),
                          );
                        },
                        icon: const VertexIcon(
                          Icons.notifications_outlined,
                          size: 19,
                        ),
                        label: Text(
                          reminder == null
                              ? l10n.taskReminderAdd
                              : '${MaterialLocalizations.of(context).formatShortDate(reminder!)} · ${TimeOfDay.fromDateTime(reminder!).format(context)}',
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text(l10n.cancel),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: accent.inverted,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                CortexDesign.radius,
                              ),
                            ),
                          ),
                          onPressed: () =>
                              Navigator.pop(dialogContext, controller.text),
                          child: Text(l10n.add),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      ),
    );
    controller.dispose();
    final cleanTitle = title?.trim() ?? '';
    if (cleanTitle.isEmpty || !mounted || !allowNewTask(context, _tasks)) return;

    int? notificationId;
    var reminderScheduled = false;
    var reminderMayBeDelayed = false;
    if (reminder != null && reminder!.isAfter(DateTime.now())) {
      final notifications = context.read<ExtrovertNotificationService>();
      final allowed = await notifications.requestTaskReminderPermission();
      notificationId = DateTime.now().microsecondsSinceEpoch & 0x7fffffff;
      if (allowed) {
        try {
          reminderScheduled = await notifications.scheduleTaskReminder(
            notificationId: notificationId,
            title: cleanTitle,
            scheduledAt: reminder!,
          );

          reminderMayBeDelayed = !await notifications
              .canScheduleTaskReminderExactly();
        } catch (_) {
          notificationId = null;
        }
      }
    }

    if (!mounted) return;
    setState(
      () => _tasks = [
        CortexTask(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: cleanTitle,
          dueAt: reminder,
          notificationId: notificationId,
        ),
        ..._tasks,
      ],
    );
    await _persist();
    if (reminder != null && !reminderScheduled && mounted) {
      IntrovertNotificationService.show(
        context,
        l10n.taskReminderPermissionNeeded,
        type: NotificationType.warning,
      );
    } else if (reminderMayBeDelayed && mounted) {
      IntrovertNotificationService.show(
        context,
        l10n.taskReminderMayBeDelayed,
        type: NotificationType.warning,
      );
    }
  }

  Future<void> _toggle(CortexTask task) => _mutate(() => _toggleTask(task));

  Future<void> _toggleTask(CortexTask task) async {
    if (task.isDone && !allowNewTask(context, _tasks)) return;
    if (!task.isDone && task.notificationId != null) {
      await context.read<ExtrovertNotificationService>().cancelTaskReminder(
        task.notificationId!,
      );
    }
    if (!mounted) return;
    if (task.isDone &&
        task.dueAt?.isAfter(DateTime.now()) == true &&
        task.notificationId != null) {
      await context.read<ExtrovertNotificationService>().scheduleTaskReminder(
        notificationId: task.notificationId!,
        title: task.title,
        scheduledAt: task.dueAt!,
      );
    }
    if (!mounted) return;
    setState(
      () => _tasks = _tasks
          .map(
            (item) =>
                item.id == task.id ? item.copyWith(isDone: !item.isDone) : item,
          )
          .toList(),
    );
    await _persist();
  }

  Future<void> _delete(CortexTask task) => _mutate(() => _remove(task));

  Future<void> _remove(CortexTask task) async {
    if (task.notificationId != null) {
      await context.read<ExtrovertNotificationService>().cancelTaskReminder(
        task.notificationId!,
      );
    }
    if (!mounted) return;
    setState(() => _tasks.removeWhere((item) => item.id == task.id));
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final title = l10n.tasksTitle;
    final inverted = AppColors.primaryColor.inverted;
    final done = _tasks.where((task) => task.isDone).length;
    final ordered = [
      ..._tasks.where((task) => !task.isDone),
      ..._tasks.where((task) => task.isDone),
    ];
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: AppColors.background,
      extendBodyBehindAppBar: true,
      appBar: CortexAppBar(
        leadingMode: CortexLeadingMode.axon,
        titleText: title,
        actions: [
          IconButton(
            tooltip: l10n.add,
            onPressed: _addTask,
            icon: SvgPicture.asset(
              'assets/icons/plus.svg',
              width: CortexDesign.icon,
              height: CortexDesign.icon,
              colorFilter: ColorFilter.mode(inverted, BlendMode.srcIn),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child:CortexSwap(child: _loading
              ? const CortexSkeleton(LoadingLayout.tasks)
              : _tasks.isEmpty
              ? _buildEmptyState(inverted, l10n)
              : ListView(
                  padding: EdgeInsets.fromLTRB(
                    CortexDesign.gutter(width),
                    MediaQuery.paddingOf(context).top + kToolbarHeight + 20,
                    CortexDesign.gutter(width),
                    32,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Text(
                        l10n.tasksIntro,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          color: inverted.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: done / _tasks.length,
                            color: AppColors.action,
                            backgroundColor: CortexGlass.line,
                            borderRadius: BorderRadius.circular(6),
                            minHeight: 6,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Text(
                          '$done / ${_tasks.length}',
                          style: TextStyle(color: inverted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    for (final task in ordered) ...[
                      _buildTaskCard(task, inverted, l10n),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),),
        ),
      ),
    );
  }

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
