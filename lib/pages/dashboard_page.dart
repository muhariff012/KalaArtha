import 'package:flutter/material.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/charts.dart';
import 'package:kalaartha/widgets/common.dart';
import 'package:kalaartha/widgets/dialogs.dart';

/// Beranda: saldo kas, jadwal hari ini, tugas mendesak, dan ringkasan.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.store, required this.goTo});

  final AppStore store;

  /// Pindah ke tab lain (0=Beranda, 1=Jadwal, 2=Tugas, 3=Keuangan,
  /// 4=Tim & Metode, 5=Panitia, 6=Notifikasi, 7=Pengaturan,
  /// 8=Profil, 9=Bantuan).
  final ValueChanged<int> goTo;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final int income = store.incomeInMonth(now);
    final int expense = store.expenseInMonth(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PageHeader(
          title: 'Beranda',
          subtitle: '${formatTanggal(now)} • ${store.activeTeams.length} tim • '
              '${store.urgentTasks.length} tugas aktif',
          actions: <Widget>[
            FilledButton.icon(
              onPressed: () => showAddTaskDialog(context, store),
              icon: const Icon(Icons.add_task),
              label: const Text('Tugas Baru'),
            ),
            const SizedBox(width: 10),
            Column(
              // Ponsel: rata lebar dengan Tugas Baru. Desktop: rata
              // kanan alami, tidak melebar memenuhi header.
              crossAxisAlignment: MediaQuery.sizeOf(context).width < 600
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.end,
              children: <Widget>[
                Tooltip(
                  message: store.canEditSchedule
                      ? 'Buat jadwal baru'
                      : 'Terkunci: jadwal hanya dibuat Koordinator '
                          'atau Ketua',
                  child: OutlinedButton.icon(
                    onPressed: store.canEditSchedule
                        ? () => showAddScheduleDialog(context, store)
                        : null,
                    icon: Icon(
                      store.canEditSchedule ? Icons.event : Icons.lock,
                    ),
                    label: const Text('Jadwal Baru'),
                  ),
                ),
                if (!store.canEditSchedule) ...<Widget>[
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        Icons.lock_outline,
                        size: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Hanya Koordinator/Ketua',
                          style: Theme.of(context).textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _statRow(context, income, expense),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final bool wide = constraints.maxWidth > 980;
                    final Widget cashflow = HoverCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          SectionTitle(
                            title: 'Arus Kas 6 Bulan',
                            icon: Icons.show_chart,
                            trailing: TextButton(
                              onPressed: () => goTo(3),
                              child: const Text('Detail keuangan'),
                            ),
                          ),
                          const SizedBox(height: 14),
                          CashflowChart(data: store.cashflow6Months),
                        ],
                      ),
                    );
                    final Widget side = Column(
                      children: <Widget>[
                        _todayCard(context),
                        const SizedBox(height: 14),
                        _progressCard(context),
                      ],
                    );
                    if (!wide) {
                      return Column(
                        children: <Widget>[
                          cashflow,
                          const SizedBox(height: 14),
                          side,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(flex: 3, child: cashflow),
                        const SizedBox(width: 18),
                        Expanded(flex: 2, child: side),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                _urgentCard(context),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _statRow(BuildContext context, int income, int expense) {
    final ThemeData theme = Theme.of(context);
    final List<Widget> cards = <Widget>[
      _statCard(
        context,
        icon: Icons.account_balance_wallet,
        label: 'Saldo Kas',
        value: store.balance,
        color: theme.colorScheme.primary,
        onTap: () => goTo(3),
      ),
      _statCard(
        context,
        icon: Icons.arrow_downward,
        label: 'Pemasukan Bulan Ini',
        value: income,
        color: Colors.green,
        onTap: () => goTo(3),
      ),
      _statCard(
        context,
        icon: Icons.arrow_upward,
        label: 'Pengeluaran Bulan Ini',
        value: expense,
        color: theme.colorScheme.error,
        onTap: () => goTo(3),
      ),
      _statCard(
        context,
        icon: Icons.notifications_active,
        label: 'Notifikasi Belum Dibaca',
        value: store.unreadNotifications,
        color: Colors.orange,
        formatter: (int v) => '$v',
        onTap: () => goTo(8),
      ),
    ];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < 760) {
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              for (final Widget card in cards)
                SizedBox(
                  width: (constraints.maxWidth - 12) / 2,
                  // Tinggi seragam: kartu tidak lagi timpang/berongga,
                  // dan ikut membesar saat font sistem diperbesar.
                  height: 116 +
                      (MediaQuery.textScalerOf(context).scale(1) - 1) * 48,
                  child: card,
                ),
            ],
          );
        }
        return Row(
          children: <Widget>[
            for (int i = 0; i < cards.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 14),
              Expanded(child: cards[i]),
            ],
          ],
        );
      },
    );
  }

  Widget _statCard(
    BuildContext context, {
    required IconData icon,
    required String label,
    required int value,
    required Color color,
    required VoidCallback onTap,
    String Function(int value)? formatter,
  }) {
    final ThemeData theme = Theme.of(context);
    final bool phone = MediaQuery.sizeOf(context).width < 600;
    return HoverCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: EdgeInsets.all(phone ? 7 : 10),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: phone ? 19 : 22),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: phone ? 10 : 14),
          // Nominal besar mengecil halus, tidak pecah dua baris.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AnimatedNumber(
              value: value,
              formatter: formatter ?? formatRupiah,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontSize: phone ? 19 : null,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _todayCard(BuildContext context) {
    final List<ScheduleItem> today = store.todaySchedules;
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionTitle(
            title: 'Jadwal Hari Ini',
            icon: Icons.today,
            trailing: TextButton(
              onPressed: () => goTo(1),
              child: const Text('Semua jadwal'),
            ),
          ),
          const SizedBox(height: 10),
          if (today.isEmpty)
            const EmptyState(
              icon: Icons.event_available,
              message: 'Tidak ada jadwal hari ini. Nikmati harimu!',
            )
          else
            for (final ScheduleItem item in today)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 4,
                      height: 42,
                      decoration: BoxDecoration(
                        color: store.teamById(item.teamId)?.color ??
                            Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${item.startTimeLabel} • '
                            '${store.teamName(item.teamId)}'
                            '${item.method == null ? '' : ' • ${item.method}'}'
                            '${MediaQuery.sizeOf(context).width < 600 ? ' • ${item.durationMinutes} menit' : ''}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (MediaQuery.sizeOf(context).width >= 600)
                      TagChip(
                        label: '${item.durationMinutes} menit',
                        color: Theme.of(context).colorScheme.primary,
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _progressCard(BuildContext context) {
    final int done = store.activeTasks
        .where((TaskItem t) => t.status == TaskStatus.done)
        .length;
    return HoverCard(
      onTap: () => goTo(2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionTitle(title: 'Kemajuan Tugas', icon: Icons.flag),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '${(store.taskProgress * 100).round()}%',
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '$done dari ${store.activeTasks.length} tugas selesai',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedProgress(value: store.taskProgress),
        ],
      ),
    );
  }

  Widget _urgentCard(BuildContext context) {
    final List<TaskItem> urgent = store.urgentTasks.take(5).toList();
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionTitle(
            title: 'Tugas Paling Mendesak',
            icon: Icons.priority_high,
            trailing: TextButton(
              onPressed: () => goTo(2),
              child: const Text('Papan tugas'),
            ),
          ),
          const SizedBox(height: 8),
          if (urgent.isEmpty)
            const EmptyState(
              icon: Icons.celebration,
              message: 'Semua tugas selesai. Kerja bagus!',
            )
          else
            for (final TaskItem task in urgent)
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
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${task.assignee} • ${store.teamName(task.teamId)} • '
                  'tenggat ${formatTanggalSingkat(task.due)} '
                  '(${labelRelatif(task.due)})'
                  '${MediaQuery.sizeOf(context).width < 600 ? ' • ${task.priority.label}' : ''}',
                ),
                trailing: MediaQuery.sizeOf(context).width < 600
                    ? null
                    : TagChip(
                        label: task.priority.label,
                        color: task.priority.color(context),
                      ),
              ),
        ],
      ),
    );
  }
}
