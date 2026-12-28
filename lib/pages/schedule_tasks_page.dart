import 'package:flutter/material.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/charts.dart';
import 'package:kalaartha/widgets/common.dart';
import 'package:kalaartha/widgets/dialogs.dart';

/// Halaman Jadwal: daftar kegiatan mendatang + Gantt garis waktu 30 hari.
class SchedulePage extends StatelessWidget {
  const SchedulePage({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final List<ScheduleItem> upcoming = store.upcomingSchedules;
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PageHeader(
          title: 'Jadwal',
          subtitle:
              '${upcoming.length} kegiatan mendatang dari '
              '${store.activeTeams.length} tim',
          actions: <Widget>[
            FilledButton.icon(
              onPressed: store.canEditSchedule
                  ? () => showAddScheduleDialog(context, store)
                  : null,
              icon: Icon(store.canEditSchedule ? Icons.add : Icons.lock),
              label: const Text('Tambah Jadwal'),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (!store.canEditSchedule) ...<Widget>[
                  LockBanner(message: store.scheduleLockReason),
                  const SizedBox(height: 18),
                ],
                HoverCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SectionTitle(
                        title: 'Garis Waktu 30 Hari (Gantt)',
                        icon: Icons.bar_chart,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Arahkan kursor / klik batang untuk detail. Garis '
                        'merah adalah hari ini.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      if (upcoming.isEmpty)
                        const EmptyState(
                          icon: Icons.event_busy,
                          message: 'Belum ada jadwal mendatang.',
                        )
                      else
                        GanttChart(
                          totalDays: 30,
                          startDate: today,
                          bars: <GanttBar>[
                            for (final ScheduleItem item in upcoming.take(10))
                              GanttBar(
                                label: item.title,
                                startOffsetDays: item.date
                                    .difference(today)
                                    .inDays
                                    .clamp(0, 29),
                                durationDays: 1,
                                color:
                                    store.teamById(item.teamId)?.color ??
                                    Theme.of(context).colorScheme.primary,
                                detail:
                                    '${store.teamName(item.teamId)} • '
                                    '${formatTanggalSingkat(item.date)} '
                                    '${item.startTimeLabel}',
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                HoverCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SectionTitle(
                        title: 'Daftar Kegiatan',
                        icon: Icons.list_alt,
                      ),
                      const SizedBox(height: 8),
                      if (upcoming.isEmpty)
                        const EmptyState(
                          icon: Icons.event_note,
                          message:
                              'Klik "Tambah Jadwal" atau terapkan metode '
                              'manajemen proyek di tab Tim & Metode.',
                        )
                      else
                        for (final ScheduleItem item in upcoming)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor:
                                  (store.teamById(item.teamId)?.color ??
                                          Theme.of(context).colorScheme.primary)
                                      .withOpacity(0.15),
                              child: Icon(
                                Icons.event,
                                color:
                                    store.teamById(item.teamId)?.color ??
                                    Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            title: Text(
                              item.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${formatTanggal(item.date)} • '
                              '${item.startTimeLabel}–${item.endTimeLabel} • '
                              '${store.teamName(item.teamId)}'
                              '${item.division.isEmpty ? '' : ' • ${item.division}'}'
                              '${item.location.isEmpty ? '' : ' • ${item.location}'}'
                              '${item.pic.isEmpty ? '' : ' • PIC ${item.pic}'}'
                              ' • ${item.sessionStatus.label}',
                            ),
                            trailing: MediaQuery.sizeOf(context).width < 600
                                ? PopupMenuButton<String>(
                                    tooltip: 'Aksi jadwal',
                                    enabled: store.canEditSchedule,
                                    onSelected: (String action) {
                                      if (action == 'mundur') {
                                        store.updateSchedule(
                                          id: item.id,
                                          startMinute: item.startMinute - 15,
                                          changeNote: 'geser cepat',
                                        );
                                      } else if (action == 'maju') {
                                        store.updateSchedule(
                                          id: item.id,
                                          startMinute: item.startMinute + 15,
                                          changeNote: 'geser cepat',
                                        );
                                      } else if (action == 'ubah') {
                                        showAddScheduleDialog(
                                          context,
                                          store,
                                          existing: item,
                                        );
                                      } else if (action == 'hapus') {
                                        _deleteSchedule(context, item);
                                      }
                                    },
                                    itemBuilder: (BuildContext context) =>
                                        const <PopupMenuEntry<String>>[
                                          PopupMenuItem<String>(
                                            value: 'mundur',
                                            child: Text('Geser -15 menit'),
                                          ),
                                          PopupMenuItem<String>(
                                            value: 'maju',
                                            child: Text('Geser +15 menit'),
                                          ),
                                          PopupMenuItem<String>(
                                            value: 'ubah',
                                            child: Text('Ubah jadwal'),
                                          ),
                                          PopupMenuItem<String>(
                                            value: 'hapus',
                                            child: Text('Hapus jadwal'),
                                          ),
                                        ],
                                  )
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      if (item.method != null)
                                        TagChip(
                                          label: item.method!,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                        ),
                                      IconButton(
                                        tooltip: 'Geser -15 menit',
                                        icon: const Icon(
                                          Icons.fast_rewind_outlined,
                                        ),
                                        onPressed: store.canEditSchedule
                                            ? () => store.updateSchedule(
                                                id: item.id,
                                                startMinute:
                                                    item.startMinute - 15,
                                                changeNote: 'geser cepat',
                                              )
                                            : null,
                                      ),
                                      IconButton(
                                        tooltip: 'Geser +15 menit',
                                        icon: const Icon(
                                          Icons.fast_forward_outlined,
                                        ),
                                        onPressed: store.canEditSchedule
                                            ? () => store.updateSchedule(
                                                id: item.id,
                                                startMinute:
                                                    item.startMinute + 15,
                                                changeNote: 'geser cepat',
                                              )
                                            : null,
                                      ),
                                      IconButton(
                                        tooltip: 'Ubah jadwal/rundown',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: store.canEditSchedule
                                            ? () => showAddScheduleDialog(
                                                context,
                                                store,
                                                existing: item,
                                              )
                                            : null,
                                      ),
                                      IconButton(
                                        tooltip: store.canEditSchedule
                                            ? 'Hapus jadwal'
                                            : 'Terkunci: hanya Koordinator/Ketua '
                                                  'yang dapat menghapus jadwal',
                                        icon: Icon(
                                          Icons.delete_outline,
                                          color: store.canEditSchedule
                                              ? Theme.of(context)
                                                    .colorScheme
                                                    .error
                                              : Theme.of(context)
                                                    .colorScheme
                                                    .outlineVariant,
                                        ),
                                        onPressed: store.canEditSchedule
                                            ? () =>
                                                  _deleteSchedule(context, item)
                                            : null,
                                      ),
                                    ],
                                  ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _deleteSchedule(BuildContext context, ScheduleItem item) async {
    final int index = store.schedules.indexOf(item);
    final bool confirmed = await confirmDelete(
      context,
      title: 'Hapus jadwal?',
      itemName: item.title,
      detail:
          '${formatTanggal(item.date)} pukul '
          '${item.startTimeLabel} • ${store.teamName(item.teamId)}.',
    );
    if (!confirmed || !context.mounted) return;
    if (store.deleteSchedule(item.id)) {
      showUndoSnackBar(
        context,
        message: 'Jadwal "${item.title}" dihapus.',
        onUndo: () => store.restoreSchedule(item, index),
      );
    }
  }
}

/// Halaman Tugas: papan Kanban (seret & letakkan) + daftar tugas.
class TasksPage extends StatefulWidget {
  const TasksPage({super.key, required this.store});

  final AppStore store;

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  bool _kanbanView = true;
  String _query = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  AppStore get store => widget.store;

  bool _matches(TaskItem task) {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return task.title.toLowerCase().contains(q) ||
        task.assignee.toLowerCase().contains(q) ||
        store.teamName(task.teamId).toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PageHeader(
          title: 'Tugas',
          subtitle:
              '${store.urgentTasks.length} tugas aktif • '
              '${(store.taskProgress * 100).round()}% selesai',
          actions: <Widget>[
            SegmentedButton<bool>(
              segments: const <ButtonSegment<bool>>[
                ButtonSegment<bool>(
                  value: true,
                  icon: Icon(Icons.view_kanban),
                  label: Text('Kanban'),
                ),
                ButtonSegment<bool>(
                  value: false,
                  icon: Icon(Icons.list),
                  label: Text('Daftar'),
                ),
              ],
              selected: <bool>{_kanbanView},
              onSelectionChanged: (Set<bool> selection) {
                setState(() => _kanbanView = selection.first);
              },
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: () => showAddTaskDialog(context, store),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Tugas'),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    labelText: 'Cari tugas',
                    hintText: 'Nama tugas, penanggung jawab, atau tim',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Bersihkan pencarian',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                  onChanged: (String value) => setState(() => _query = value),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: motionDuration(context, 350),
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.03),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                  child: _kanbanView
                      ? KeyedSubtree(
                          key: const ValueKey<String>('kanban'),
                          child: _kanbanBoard(context),
                        )
                      : KeyedSubtree(
                          key: const ValueKey<String>('list'),
                          child: _taskList(context),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _kanbanBoard(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth > 820;
        final List<Widget> columns = <Widget>[
          for (final TaskStatus status in TaskStatus.values)
            _kanbanColumn(context, status),
        ];
        if (!wide) {
          return Column(
            children: <Widget>[
              for (int i = 0; i < columns.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: 16),
                columns[i],
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (int i = 0; i < columns.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 16),
              Expanded(child: columns[i]),
            ],
          ],
        );
      },
    );
  }

  Widget _kanbanColumn(BuildContext context, TaskStatus status) {
    final ThemeData theme = Theme.of(context);
    final List<TaskItem> items =
        store.activeTasks
            .where((TaskItem t) => t.status == status && _matches(t))
            .toList()
          ..sort((a, b) => a.due.compareTo(b.due));
    final Color accent;
    switch (status) {
      case TaskStatus.todo:
        accent = Colors.blueGrey;
      case TaskStatus.doing:
        accent = Colors.orange;
      case TaskStatus.done:
        accent = Colors.green;
    }
    return DragTarget<TaskItem>(
      onAcceptWithDetails: (DragTargetDetails<TaskItem> details) {
        store.setTaskStatus(details.data.id, status);
      },
      builder:
          (
            BuildContext context,
            List<TaskItem?> candidateData,
            List<dynamic> rejectedData,
          ) {
            final bool highlighted = candidateData.isNotEmpty;
            return AnimatedContainer(
              duration: motionDuration(context, 180),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: highlighted
                    ? accent.withOpacity(0.10)
                    : theme.colorScheme.onSurface.withOpacity(0.035),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: highlighted
                      ? accent
                      : theme.colorScheme.outlineVariant,
                  width: highlighted ? 2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        status.label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      TagChip(label: '${items.length}', color: accent),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    status == TaskStatus.doing
                        ? 'Batas WIP disarankan: maks. 3 kartu'
                        : 'Seret kartu ke kolom ini untuk memindahkan',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Center(
                        child: Text(
                          'Kosong',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  else
                    for (final TaskItem task in items) ...<Widget>[
                      _kanbanCard(context, task),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            );
          },
    );
  }

  Widget _kanbanCard(BuildContext context, TaskItem task) {
    final ThemeData theme = Theme.of(context);
    final Widget card = HoverCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            task.title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              decoration: task.status == TaskStatus.done
                  ? TextDecoration.lineThrough
                  : null,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              TagChip(
                label: store.teamName(task.teamId),
                color:
                    store.teamById(task.teamId)?.color ??
                    theme.colorScheme.primary,
              ),
              TagChip(
                label: task.priority.label,
                color: task.priority.color(context),
              ),
              if (task.division.isNotEmpty)
                TagChip(
                  label: task.division,
                  color: theme.colorScheme.secondary,
                ),
              if (task.method != null)
                TagChip(
                  label: task.method!,
                  color: theme.colorScheme.secondary,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 13,
                backgroundColor: theme.colorScheme.primary.withOpacity(0.15),
                child: Text(
                  task.assignee.isEmpty
                      ? '?'
                      : task.assignee.substring(0, 1).toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  task.assignee,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              Icon(
                Icons.event,
                size: 15,
                color: task.isOverdue
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Text(
                labelRelatif(task.due),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: task.isOverdue ? theme.colorScheme.error : null,
                  fontWeight: task.isOverdue
                      ? FontWeight.w800
                      : FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return Draggable<TaskItem>(
      data: task,
      feedback: Material(
        elevation: 10,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(width: 300, child: card),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }

  Widget _taskList(BuildContext context) {
    final List<TaskItem> all = store.activeTasks.where(_matches).toList()
      ..sort((a, b) => a.due.compareTo(b.due));
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionTitle(title: 'Semua Tugas', icon: Icons.task_alt),
          const SizedBox(height: 8),
          if (all.isEmpty)
            EmptyState(
              icon: Icons.task_alt,
              message: _query.trim().isEmpty
                  ? 'Belum ada tugas. Tambahkan tugas pertama timmu.'
                  : 'Tidak ada tugas yang cocok dengan '
                        '"${_query.trim()}". Coba kata kunci lain.',
            )
          else
            for (final TaskItem task in all)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Checkbox(
                  value: task.status == TaskStatus.done,
                  onChanged: (bool? checked) {
                    store.setTaskStatus(
                      task.id,
                      checked == true ? TaskStatus.done : TaskStatus.todo,
                    );
                  },
                ),
                title: Text(
                  task.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    decoration: task.status == TaskStatus.done
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                subtitle: Text(
                  '${task.assignee}'
                  '${task.division.isEmpty ? '' : ' • ${task.division}'}'
                  ' • ${store.teamName(task.teamId)} • '
                  '${task.status.label} • tenggat '
                  '${formatTanggalSingkat(task.due)} '
                  '(${labelRelatif(task.due)})'
                  '${MediaQuery.sizeOf(context).width < 600 ? ' • ${task.priority.label}' : ''}',
                ),
                trailing: MediaQuery.sizeOf(context).width < 600
                    ? PopupMenuButton<String>(
                        tooltip: 'Aksi tugas',
                        onSelected: (String action) {
                          if (action == 'ubah') {
                            showAddTaskDialog(context, store, existing: task);
                          } else if (action == 'hapus') {
                            _deleteTask(context, task);
                          }
                        },
                        itemBuilder: (BuildContext context) =>
                            const <PopupMenuEntry<String>>[
                              PopupMenuItem<String>(
                                value: 'ubah',
                                child: Text('Ubah tugas'),
                              ),
                              PopupMenuItem<String>(
                                value: 'hapus',
                                child: Text('Hapus tugas'),
                              ),
                            ],
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          TagChip(
                            label: task.priority.label,
                            color: task.priority.color(context),
                          ),
                          IconButton(
                            tooltip: 'Ubah tugas',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => showAddTaskDialog(
                              context,
                              store,
                              existing: task,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Hapus tugas',
                            icon: Icon(
                              Icons.delete_outline,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            onPressed: () => _deleteTask(context, task),
                          ),
                        ],
                      ),
              ),
        ],
      ),
    );
  }

  Future<void> _deleteTask(BuildContext context, TaskItem task) async {
    final int index = store.tasks.indexOf(task);
    final bool confirmed = await confirmDelete(
      context,
      title: 'Hapus tugas?',
      itemName: task.title,
      detail:
          'Penanggung jawab ${task.assignee}, tenggat '
          '${formatTanggalSingkat(task.due)}.',
    );
    if (!confirmed || !context.mounted) return;
    if (store.deleteTask(task.id)) {
      showUndoSnackBar(
        context,
        message: 'Tugas "${task.title}" dihapus.',
        onUndo: () => store.restoreTask(task, index),
      );
    }
  }
}
