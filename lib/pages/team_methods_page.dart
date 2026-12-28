import 'package:flutter/material.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/methods.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/charts.dart';
import 'package:kalaartha/widgets/common.dart';
import 'package:kalaartha/widgets/dialogs.dart';

/// Halaman Tim & Metode: kelola tim/anggota, pelajari teori enam metode
/// manajemen proyek, lihat diagram interaktifnya, lalu terapkan menjadi
/// jadwal + tugas tim.
class TeamMethodsPage extends StatefulWidget {
  const TeamMethodsPage({super.key, required this.store});

  final AppStore store;

  @override
  State<TeamMethodsPage> createState() => _TeamMethodsPageState();
}

class _TeamMethodsPageState extends State<TeamMethodsPage> {
  String _methodId = 'waterfall';
  int _selectedStep = 0;
  String? _applyTeamId;

  AppStore get store => widget.store;
  ProjectMethod get method => methodById(_methodId);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PageHeader(
          title: 'Tim & Metode',
          subtitle: 'Kelola tim, pelajari teori manajemen proyek, dan terapkan '
              'menjadi jadwal serta tugas',
          actions: <Widget>[
            FilledButton.icon(
              onPressed: () => showAddTeamDialog(context, store),
              icon: const Icon(Icons.group_add),
              label: const Text('Buat Tim'),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const ConceptBanner(
                  icon: Icons.groups_outlined,
                  message: 'Tim & Metode adalah kelompok kerja plus teori '
                      'manajemen proyek (Scrum, Waterfall, Kanban, CPM, '
                      'PERT, Gantt) yang diterapkan menjadi jadwal dan '
                      'tugas. Beda dengan menu Panitia, yang mengatur '
                      'struktur jabatan dan peran akses untuk satu acara.',
                ),
                const SizedBox(height: 18),
                _teamsSection(context),
                const SizedBox(height: 26),
                Text(
                  'Teori & Penerapan Metode Manajemen Proyek',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pilih metode untuk membaca teorinya, memainkan diagram '
                  'interaktifnya, lalu menerapkannya ke timmu.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 16),
                _methodSelector(context),
                const SizedBox(height: 18),
                AnimatedSwitcher(
                  duration: motionDuration(context, 400),
                  transitionBuilder: (
                    Widget child,
                    Animation<double> animation,
                  ) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.02, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey<String>(_methodId),
                    child: _methodDetail(context),
                  ),
                ),
                const SizedBox(height: 18),
                _timelineCard(context),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tim
  // ---------------------------------------------------------------------------

  Widget _teamsSection(BuildContext context) {
    if (store.activeTeams.isEmpty) {
      return const HoverCard(
        child: EmptyState(
          icon: Icons.groups,
          message:
              'Belum ada tim. Klik "Buat Tim" untuk memulai, atau muat data '
              'contoh dari Pengaturan.',
        ),
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth > 1100
            ? 3
            : constraints.maxWidth > 700
                ? 2
                : 1;
        final double cardWidth =
            (constraints.maxWidth - (columns - 1) * 16) / columns;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: <Widget>[
            for (final Team team in store.activeTeams)
              SizedBox(width: cardWidth, child: _teamCard(context, team)),
          ],
        );
      },
    );
  }

  Widget _teamCard(BuildContext context, Team team) {
    final ThemeData theme = Theme.of(context);
    final List<TaskItem> teamTasks =
        store.activeTasks.where((TaskItem t) => t.teamId == team.id).toList();
    final int done =
        teamTasks.where((TaskItem t) => t.status == TaskStatus.done).length;
    final int scheduleCount = store.activeSchedules
        .where((ScheduleItem s) => s.teamId == team.id)
        .length;
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              CircleAvatar(
                backgroundColor: team.color.withOpacity(0.15),
                child: Icon(Icons.groups, color: team.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  team.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => showAddMemberDialog(context, store, team),
                icon: const Icon(Icons.person_add_alt, size: 18),
                label: const Text('Anggota'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (team.members.isEmpty)
            Text(
              'Belum ada anggota.',
              style: theme.textTheme.bodySmall,
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final String member in team.members)
                  Chip(
                    avatar: CircleAvatar(
                      backgroundColor: team.color.withOpacity(0.18),
                      child: Text(
                        member.substring(0, 1).toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: team.color,
                        ),
                      ),
                    ),
                    label: Text(member),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          const SizedBox(height: 14),
          Text(
            '$done dari ${teamTasks.length} tugas selesai • '
            '$scheduleCount jadwal',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          AnimatedProgress(
            value: teamTasks.isEmpty ? 0 : done / teamTasks.length,
            height: 8,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Pemilihan metode
  // ---------------------------------------------------------------------------

  Widget _methodSelector(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: <Widget>[
        for (final ProjectMethod m in projectMethods)
          _MethodChoiceCard(
            method: m,
            selected: m.id == _methodId,
            accent: theme.colorScheme.primary,
            onTap: () {
              setState(() {
                _methodId = m.id;
                _selectedStep = 0;
              });
            },
          ),
      ],
    );
  }

  Widget _methodDetail(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth > 1040;
        final Widget theory = _theoryCard(context);
        final Widget diagram = _diagramCard(context);
        if (!wide) {
          return Column(
            children: <Widget>[
              theory,
              const SizedBox(height: 18),
              diagram,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(flex: 2, child: theory),
            const SizedBox(width: 18),
            Expanded(flex: 3, child: diagram),
          ],
        );
      },
    );
  }

  Widget _theoryCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ProjectMethod m = method;
    final String? applyTeamId = _applyTeamId != null &&
            store.teamById(_applyTeamId!) != null
        ? _applyTeamId
        : (store.activeTeams.isNotEmpty ? store.activeTeams.first.id : null);
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  m.icon,
                  color: theme.colorScheme.primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      m.name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      m.tagline,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(m.description, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          Text(
            'Prinsip kunci',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (final String principle in m.principles)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.check_circle,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(principle)),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.lightbulb_outline,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Cocok untuk: ${m.bestFor}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 32),
          Text(
            'Terapkan ke tim',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Setiap langkah ${m.name} akan menjadi satu jadwal dan satu '
            'tugas mulai hari ini, lengkap dengan notifikasinya.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (applyTeamId == null)
            OutlinedButton.icon(
              onPressed: () => showAddTeamDialog(context, store),
              icon: const Icon(Icons.group_add),
              label: const Text('Buat tim dulu'),
            )
          else if (MediaQuery.sizeOf(context).width < 600)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: applyTeamId,
                  decoration: const InputDecoration(labelText: 'Tim'),
                  items: <DropdownMenuItem<String>>[
                    for (final Team team in store.activeTeams)
                      DropdownMenuItem<String>(
                        value: team.id,
                        child: Text(
                          team.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (String? v) {
                    setState(() => _applyTeamId = v);
                  },
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: store.canEditSchedule
                      ? () {
                          store.applyMethod(m, applyTeamId);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Metode ${m.name} diterapkan ke '
                                '${store.teamName(applyTeamId)}: '
                                '${m.steps.length} jadwal + ${m.steps.length} '
                                'tugas dibuat.',
                              ),
                            ),
                          );
                        }
                      : null,
                  icon: Icon(
                    store.canEditSchedule ? Icons.play_arrow : Icons.lock,
                  ),
                  label: const Text('Terapkan'),
                ),
              ],
            )
          else
            Row(
              children: <Widget>[
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: applyTeamId,
                    decoration: const InputDecoration(labelText: 'Tim'),
                    items: <DropdownMenuItem<String>>[
                      for (final Team team in store.activeTeams)
                        DropdownMenuItem<String>(
                          value: team.id,
                          child: Text(team.name),
                        ),
                    ],
                    onChanged: (String? v) {
                      setState(() => _applyTeamId = v);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: store.canEditSchedule
                      ? () {
                          store.applyMethod(m, applyTeamId);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Metode ${m.name} diterapkan ke '
                                '${store.teamName(applyTeamId)}: '
                                '${m.steps.length} jadwal + ${m.steps.length} '
                                'tugas dibuat.',
                              ),
                            ),
                          );
                        }
                      : null,
                  icon: Icon(
                    store.canEditSchedule ? Icons.play_arrow : Icons.lock,
                  ),
                  label: const Text('Terapkan'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Diagram per metode
  // ---------------------------------------------------------------------------

  Widget _diagramCard(BuildContext context) {
    final ProjectMethod m = method;
    final Widget diagram;
    final String title;
    final String hint;
    switch (m.id) {
      case 'waterfall':
        title = 'Diagram Waterfall — Tahapan Menurun';
        hint = 'Klik blok tahapan untuk melihat tugasnya.';
        diagram = WaterfallDiagram(
          steps: m.steps,
          selected: _selectedStep.clamp(0, m.steps.length - 1),
          onSelect: (int i) => setState(() => _selectedStep = i),
        );
      case 'cpm':
        title = 'Diagram Jaringan CPM — Jalur Kritis';
        hint = 'Garis merah adalah jalur kritis. Klik simpul untuk detail.';
        diagram = const CpmDiagram();
      case 'pert':
        title = 'Kalkulator PERT Tiga Titik';
        hint = 'Geser slider O, M, dan P; kurva serta TE berubah langsung.';
        diagram = const PertCalculator();
      case 'kanban':
        title = 'Papan Kanban Tim Saat Ini';
        hint = 'Kolom dan jumlah kartu dari tugas nyata di aplikasi.';
        diagram = _kanbanPreview(context);
      case 'gantt':
        title = 'Gantt Chart — Garis Waktu Penerapan';
        hint = 'Arahkan kursor ke batang untuk detail langkah.';
        diagram = GanttChart(
          bars: _methodBars(context),
          totalDays: 30,
          startDate: DateTime.now(),
        );
      default: // scrum
        title = 'Alur Sprint Scrum';
        hint = 'Siklus sprint dari perencanaan sampai retrospective.';
        diagram = _scrumFlow(context);
    }
    final MethodStep step = m.steps[_selectedStep.clamp(0, m.steps.length - 1)];
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionTitle(title: title, icon: m.icon),
          const SizedBox(height: 6),
          Text(hint, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 16),
          diagram,
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: motionDuration(context, 250),
            child: Container(
              key: ValueKey<String>('${m.id}-$_selectedStep'),
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Langkah ${_selectedStep + 1}: ${step.name} '
                    '(hari ${step.offsetDays + 1}, ${step.durationDays} hari)',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text('Tugas yang dibuat: ${step.taskTitle}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (int i = 0; i < m.steps.length; i++)
                ChoiceChip(
                  label: Text('${i + 1}. ${m.steps[i].name}'),
                  selected: i == _selectedStep,
                  onSelected: (_) => setState(() => _selectedStep = i),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<GanttBar> _methodBars(BuildContext context) {
    final Color base = Theme.of(context).colorScheme.primary;
    return <GanttBar>[
      for (int i = 0; i < method.steps.length; i++)
        GanttBar(
          label: method.steps[i].name,
          startOffsetDays: method.steps[i].offsetDays,
          durationDays: method.steps[i].durationDays,
          color: Color.lerp(
            base,
            AppColors.secondary,
            method.steps.length == 1 ? 0 : i / (method.steps.length - 1),
          )!,
          detail: method.steps[i].taskTitle,
        ),
    ];
  }

  Widget _timelineCard(BuildContext context) {
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionTitle(
            title: 'Garis Waktu Penerapan ${method.name} (30 Hari)',
            icon: Icons.timeline,
          ),
          const SizedBox(height: 6),
          Text(
            'Pratinjau jadwal yang akan dibuat bila metode ini diterapkan '
            'hari ini. Garis merah adalah hari ini.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          GanttChart(
            bars: _methodBars(context),
            totalDays: 30,
            startDate: DateTime.now(),
          ),
        ],
      ),
    );
  }

  Widget _scrumFlow(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<MethodStep> steps = method.steps;
    return Wrap(
      spacing: 10,
      runSpacing: 14,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (int i = 0; i < steps.length; i++) ...<Widget>[
          if (i > 0)
            Icon(
              Icons.arrow_forward,
              color: theme.colorScheme.primary,
              size: 20,
            ),
          _FlowNode(
            label: steps[i].name,
            sublabel: 'Hari ${steps[i].offsetDays + 1} • '
                '${steps[i].durationDays} hari',
            selected: i == _selectedStep,
            onTap: () => setState(() => _selectedStep = i),
          ),
        ],
        Icon(Icons.replay, color: theme.colorScheme.primary, size: 20),
        const Text(
          'ulangi sprint berikutnya',
          style: TextStyle(fontStyle: FontStyle.italic),
        ),
      ],
    );
  }

  Widget _kanbanPreview(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int c = 0; c < TaskStatus.values.length; c++) ...<Widget>[
          if (c > 0) const SizedBox(width: 12),
          Expanded(
            child: Builder(
              builder: (BuildContext context) {
                final TaskStatus status = TaskStatus.values[c];
                final List<TaskItem> items = store.activeTasks
                    .where((TaskItem t) => t.status == status)
                    .take(4)
                    .toList();
                final int total = store.activeTasks
                    .where((TaskItem t) => t.status == status)
                    .length;
                return Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              status.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          TagChip(
                            label: '$total',
                            color: theme.colorScheme.primary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (items.isEmpty)
                        Text(
                          'Tidak ada kartu',
                          style: theme.textTheme.bodySmall,
                        )
                      else
                        for (final TaskItem task in items)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                            child: Text(
                              task.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _MethodChoiceCard extends StatefulWidget {
  const _MethodChoiceCard({
    required this.method,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final ProjectMethod method;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  State<_MethodChoiceCard> createState() => _MethodChoiceCardState();
}

class _MethodChoiceCardState extends State<_MethodChoiceCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool active = widget.selected || _hovered;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: motionDuration(context, 180),
          width: 196,
          padding: const EdgeInsets.all(16),
          transform: Matrix4.translationValues(0, active ? -3 : 0, 0),
          decoration: BoxDecoration(
            color: widget.selected
                ? widget.accent.withOpacity(0.12)
                : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: active ? widget.accent : theme.colorScheme.outlineVariant,
              width: widget.selected ? 2 : 1,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withOpacity(active ? 0.13 : 0.04),
                blurRadius: active ? 18 : 8,
                offset: Offset(0, active ? 8 : 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(widget.method.icon, color: widget.accent, size: 28),
              const SizedBox(height: 10),
              Text(
                widget.method.name,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.method.tagline,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FlowNode extends StatelessWidget {
  const _FlowNode({
    required this.label,
    required this.sublabel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String sublabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: motionDuration(context, 180),
          width: 168,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.primary.withOpacity(0.10),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sublabel,
                style: TextStyle(
                  fontSize: 12,
                  color: selected
                      ? theme.colorScheme.onPrimary.withOpacity(0.85)
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
