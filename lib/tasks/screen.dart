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

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key, this.service});
  final TaskService? service;

  @override
  State<TasksScreen> createState() => TasksScreenState();
}

class TasksScreenState extends State<TasksScreen> {
  late final _service = widget.service ?? TaskService();
  // The sheet's reverse transition can keep its TextField mounted for a
  // frame after showDialog completes. Keep the draft controller owned by
  // this route instead of disposing it while that transition is running.
  final _taskDraftController = TextEditingController();
  List<CortexTask> _tasks = [];
  bool _loading = true;

  @override
  void dispose() {
    _taskDraftController.dispose();
    super.dispose();
  }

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
    if (_pendingAdd) {
      _pendingAdd = false;
      openEditor();
    }
  }

  Future<void> _persist() => _service.save(_tasks);

  int _filter = 0;
  bool _editing = false;
  bool _pendingAdd = false;
  Future<void> openEditor() async {
    if (_loading) {
      _pendingAdd = true;
      return;
    }
    if (_editing) return;
    _editing = true;
    try {
      await _addTask();
    } finally {
      _editing = false;
    }
  }

  Future<void> _addTask() async {
    final l10n = AppLocalizations.of(context)!;
    _taskDraftController.clear();
    DateTime? reminder;
    final title = await showModalBottomSheet<String>(
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 540),
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) {
          final textColor = AppColors.primaryColor.inverted;
          final accent = AppColors.senaryColor;
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Material(
              color: AppColors.background,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              clipBehavior: Clip.antiAlias,
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 22),
                          decoration: BoxDecoration(
                            color: textColor.withValues(alpha: .28),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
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
                        controller: _taskDraftController,
                        autofocus: true,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (value) =>
                            Navigator.pop(dialogContext, value),
                        style: TextStyle(color: textColor, fontFamily: 'Inter'),
                        decoration: InputDecoration(
                          hintText: l10n.taskInputHint,
                          filled: true,
                          fillColor: AppColors.secondaryColor,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              CortexDesign.radius,
                            ),
                            borderSide: BorderSide(
                              color: AppColors.border.withValues(alpha: 0.65),
                            ),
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
                            if (time == null) return;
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
                          icon: const Icon(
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
                              backgroundColor: textColor,
                              foregroundColor: AppColors.primaryColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  CortexDesign.radius,
                                ),
                              ),
                            ),
                            onPressed: () => Navigator.pop(
                              dialogContext,
                              _taskDraftController.text,
                            ),
                            child: Text(l10n.add),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    final cleanTitle = title?.trim() ?? '';
    if (cleanTitle.isEmpty || !mounted) return;

    int? notificationId;
    var reminderScheduled = false;
    var reminderMayBeDelayed = false;
    if (reminder != null && reminder!.isAfter(DateTime.now())) {
      final notifications = context.read<ExtrovertNotificationService>();
      final allowed = await notifications.requestTaskReminderPermission();
      if (allowed) {
        notificationId = DateTime.now().microsecondsSinceEpoch & 0x7fffffff;
        try {
          await notifications.scheduleTaskReminder(
            notificationId: notificationId,
            title: cleanTitle,
            scheduledAt: reminder!,
          );
          reminderScheduled = true;
          reminderMayBeDelayed = !await notifications
              .canScheduleTaskReminderExactly();
        } catch (_) {
          notificationId = null;
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _filter = 0;
      _tasks = [
        CortexTask(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: cleanTitle,
          dueAt: reminder,
          notificationId: notificationId,
        ),
        ..._tasks,
      ];
    });
    await _persist();
    if (reminder != null && !reminderScheduled && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.taskReminderPermissionNeeded)),
      );
    } else if (reminderMayBeDelayed && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.taskReminderMayBeDelayed)));
    }
  }

  Future<void> _toggle(CortexTask task) async {
    if (!task.isDone && task.notificationId != null) {
      await context.read<ExtrovertNotificationService>().cancelTaskReminder(
        task.notificationId!,
      );
    }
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

  Future<void> _delete(CortexTask task) async {
    if (task.notificationId != null) {
      await context.read<ExtrovertNotificationService>().cancelTaskReminder(
        task.notificationId!,
      );
    }
    setState(() => _tasks.removeWhere((item) => item.id == task.id));
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final title = l10n.tasksTitle;
    final tr = l10n.localeName.startsWith('tr');
    final visible = _tasks
        .where(
          (task) => switch (_filter) {
            1 => !task.isDone,
            2 => !task.isDone && task.dueAt != null,
            3 => task.isDone,
            _ => true,
          },
        )
        .toList();
    final labels = tr
        ? ['Tümü', 'Açık', 'Hatırlatmalı', 'Tamamlanan']
        : ['All', 'Open', 'Reminders', 'Completed'];
    final completed = _tasks.where((task) => task.isDone).length;
    final inverted = AppColors.primaryColor.inverted;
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
            onPressed: openEditor,
            icon: SvgPicture.asset(
              'assets/icons/add.svg',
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
          child: _loading
              ? const Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                )
              : _tasks.isEmpty
              ? SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 64),
                    child: _buildEmptyState(inverted, l10n),
                  ),
                )
              : ListView(
                  padding: EdgeInsets.fromLTRB(
                    CortexDesign.gutter(width),
                    MediaQuery.paddingOf(context).top + kToolbarHeight + 20,
                    CortexDesign.gutter(width),
                    32,
                  ),
                  physics: const ClampingScrollPhysics(),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.tasksIntro,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: inverted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                          color: inverted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$completed / ${_tasks.length}',
                          style: TextStyle(
                            color: inverted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 24),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: completed / _tasks.length),
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) => LinearProgressIndicator(
                          value: value,
                          color: inverted,
                          backgroundColor: AppColors.border,
                          minHeight: 5,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const ClampingScrollPhysics(),
                      child: Row(
                        children: [
                          for (var i = 0; i < labels.length; i++)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8),
                              child: ChoiceChip(
                                label: Text(labels[i]),
                                selected: i == _filter,
                                onSelected: (_) => setState(() => _filter = i),
                                selectedColor: inverted,
                                backgroundColor: AppColors.background,
                                showCheckmark: false,
                                shape: const StadiumBorder(),
                                side: BorderSide(color: AppColors.border),
                                labelStyle: TextStyle(
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                  color: i == _filter
                                      ? AppColors.primaryColor
                                      : inverted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (visible.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Text(
                          tr ? 'Bu filtrede görev yok.' : 'No matching tasks.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    for (final task in visible) ...[
                      KeyedSubtree(
                        key: ValueKey(task.id),
                        child: _buildTaskCard(task, inverted, l10n),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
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
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: AppColors.secondaryColor,
              borderRadius: BorderRadius.circular(CortexDesign.cardRadius),
            ),
            child: Icon(Icons.checklist_rounded, size: 36, color: inverted),
          ),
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
    final overdue =
        !task.isDone && dueAt != null && dueAt.isBefore(DateTime.now());
    return AnimatedContainer(
      duration: CortexDesign.motion,
      decoration: BoxDecoration(
        color: task.isDone ? AppColors.background : AppColors.secondaryColor,
        borderRadius: BorderRadius.circular(CortexDesign.cardRadius),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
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
                    color: task.isDone
                        ? AppColors.senaryColor
                        : Colors.transparent,
                    border: Border.all(
                      color: task.isDone
                          ? AppColors.senaryColor
                          : inverted.withValues(alpha: 0.28),
                      width: 1.5,
                    ),
                  ),
                  child: task.isDone
                      ? const Icon(
                          Icons.check_rounded,
                          size: 17,
                          color: Colors.white,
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
                    Row(
                      children: [
                        Icon(
                          overdue
                              ? Icons.alarm_rounded
                              : Icons.notifications_none_rounded,
                          size: 15,
                          color: overdue
                              ? Theme.of(context).colorScheme.error
                              : AppColors.tertiaryColor,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '${MaterialLocalizations.of(context).formatShortDate(dueAt)} · ${TimeOfDay.fromDateTime(dueAt).format(context)}',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: overdue
                                  ? Theme.of(context).colorScheme.error
                                  : AppColors.tertiaryColor,
                            ),
                          ),
                        ),
                      ],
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
        onTap: openEditor,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, size: 19, color: AppColors.primaryColor),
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
