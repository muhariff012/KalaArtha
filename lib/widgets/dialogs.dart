import 'package:flutter/material.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/state.dart';

/// Dialog CRUD KalaArtha: tambah jadwal, tugas, transaksi, tim, dan anggota.

Future<void> showAddScheduleDialog(
  BuildContext context,
  AppStore store,
) async {
  if (store.teams.isEmpty) {
    _snack(context, 'Buat tim terlebih dahulu di tab Tim & Metode.');
    return;
  }
  final TextEditingController title = TextEditingController();
  String teamId = store.teams.first.id;
  DateTime date = DateTime.now();
  int startHour = 9;
  int duration = 1;

  await showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          return AlertDialog(
            title: const Text('Tambah Jadwal'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: title,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Judul jadwal',
                      hintText: 'mis. Rapat evaluasi sprint',
                    ),
                  ),
                  const SizedBox(height: 14),
                  _teamDropdown(
                    store: store,
                    value: teamId,
                    onChanged: (String? v) {
                      if (v != null) {
                        setState(() => teamId = v);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_month),
                          label: Text(formatTanggalSingkat(date)),
                          onPressed: () async {
                            final DateTime? picked = await showDatePicker(
                              context: context,
                              initialDate: date,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              setState(() => date = picked);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: startHour,
                          decoration: const InputDecoration(
                            labelText: 'Jam mulai',
                          ),
                          items: <DropdownMenuItem<int>>[
                            for (int h = 6; h <= 21; h++)
                              DropdownMenuItem<int>(
                                value: h,
                                child: Text(formatJam(h)),
                              ),
                          ],
                          onChanged: (int? v) {
                            if (v != null) {
                              setState(() => startHour = v);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: duration,
                          decoration: const InputDecoration(
                            labelText: 'Durasi (jam)',
                          ),
                          items: <DropdownMenuItem<int>>[
                            for (int d = 1; d <= 8; d++)
                              DropdownMenuItem<int>(
                                value: d,
                                child: Text('$d jam'),
                              ),
                          ],
                          onChanged: (int? v) {
                            if (v != null) {
                              setState(() => duration = v);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: _actions(
              dialogContext,
              saveLabel: 'Simpan Jadwal',
              onSave: () {
                if (title.text.trim().isEmpty) {
                  _snack(dialogContext, 'Judul jadwal belum diisi.');
                  return false;
                }
                final bool okSchedule = store.addSchedule(
                  title: title.text.trim(),
                  teamId: teamId,
                  date: date,
                  startHour: startHour,
                  durationHours: duration,
                );
                if (!okSchedule) {
                  _snack(dialogContext, store.scheduleLockReason);
                  return false;
                }
                return true;
              },
            ),
          );
        },
      );
    },
  );
}

Future<void> showAddTaskDialog(BuildContext context, AppStore store) async {
  if (store.teams.isEmpty) {
    _snack(context, 'Buat tim terlebih dahulu di tab Tim & Metode.');
    return;
  }
  final TextEditingController title = TextEditingController();
  final TextEditingController assignee = TextEditingController();
  String teamId = store.teams.first.id;
  DateTime due = DateTime.now().add(const Duration(days: 3));
  Priority priority = Priority.sedang;

  await showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          return AlertDialog(
            title: const Text('Tambah Tugas'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: title,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Judul tugas',
                      hintText: 'mis. Selesaikan laporan mingguan',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: assignee,
                    decoration: const InputDecoration(
                      labelText: 'Penanggung jawab',
                      hintText: 'Nama anggota tim',
                    ),
                  ),
                  const SizedBox(height: 14),
                  _teamDropdown(
                    store: store,
                    value: teamId,
                    onChanged: (String? v) {
                      if (v != null) {
                        setState(() => teamId = v);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.event),
                          label: Text('Tenggat ${formatTanggalSingkat(due)}'),
                          onPressed: () async {
                            final DateTime? picked = await showDatePicker(
                              context: context,
                              initialDate: due,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              setState(() => due = picked);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<Priority>(
                          value: priority,
                          decoration: const InputDecoration(
                            labelText: 'Prioritas',
                          ),
                          items: <DropdownMenuItem<Priority>>[
                            for (final Priority p in Priority.values)
                              DropdownMenuItem<Priority>(
                                value: p,
                                child: Text(p.label),
                              ),
                          ],
                          onChanged: (Priority? v) {
                            if (v != null) {
                              setState(() => priority = v);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: _actions(
              dialogContext,
              saveLabel: 'Simpan Tugas',
              onSave: () {
                if (title.text.trim().isEmpty) {
                  _snack(dialogContext, 'Judul tugas belum diisi.');
                  return false;
                }
                store.addTask(
                  title: title.text.trim(),
                  teamId: teamId,
                  assignee: assignee.text.trim().isEmpty
                      ? 'Belum ditentukan'
                      : assignee.text.trim(),
                  due: due,
                  priority: priority,
                );
                return true;
              },
            ),
          );
        },
      );
    },
  );
}

Future<void> showAddTransactionDialog(
  BuildContext context,
  AppStore store, {
  TransactionItem? existing,
}) async {
  final TextEditingController title =
      TextEditingController(text: existing?.title ?? '');
  final TextEditingController amount =
      TextEditingController(text: existing?.amount.toString() ?? '');
  bool isIncome = existing?.isIncome ?? true;
  String category = existing?.category ?? 'Pendapatan';
  const List<String> incomeCategories = <String>[
    'Pendapatan',
    'Investasi',
    'Lainnya',
  ];
  const List<String> expenseCategories = <String>[
    'Operasional',
    'Pemasaran',
    'Teknologi',
    'Transportasi',
    'Konsumsi',
    'Lainnya',
  ];

  await showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          final List<String> categories =
              isIncome ? incomeCategories : expenseCategories;
          if (!categories.contains(category)) {
            category = categories.first;
          }
          return AlertDialog(
            title:
                Text(existing == null ? 'Catat Transaksi' : 'Ubah Transaksi'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SegmentedButton<bool>(
                    segments: const <ButtonSegment<bool>>[
                      ButtonSegment<bool>(
                        value: true,
                        icon: Icon(Icons.arrow_downward),
                        label: Text('Pemasukan'),
                      ),
                      ButtonSegment<bool>(
                        value: false,
                        icon: Icon(Icons.arrow_upward),
                        label: Text('Pengeluaran'),
                      ),
                    ],
                    selected: <bool>{isIncome},
                    onSelectionChanged: (Set<bool> selection) {
                      setState(() => isIncome = selection.first);
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: title,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Keterangan',
                      hintText: 'mis. Pembayaran proyek klien',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: amount,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Nominal (Rp)',
                      hintText: 'mis. 1500000',
                      prefixText: 'Rp ',
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: category,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: <DropdownMenuItem<String>>[
                      for (final String c in categories)
                        DropdownMenuItem<String>(value: c, child: Text(c)),
                    ],
                    onChanged: (String? v) {
                      if (v != null) {
                        setState(() => category = v);
                      }
                    },
                  ),
                ],
              ),
            ),
            actions: _actions(
              dialogContext,
              saveLabel: 'Simpan Transaksi',
              onSave: () {
                final int? parsed = int.tryParse(
                  amount.text.replaceAll(RegExp(r'[^0-9]'), ''),
                );
                if (title.text.trim().isEmpty ||
                    parsed == null ||
                    parsed <= 0) {
                  _snack(
                    dialogContext,
                    'Isi keterangan dan nominal yang valid.',
                  );
                  return false;
                }
                final bool ok = existing == null
                    ? store.addTransaction(
                        title: title.text.trim(),
                        category: category,
                        amount: parsed,
                        isIncome: isIncome,
                      )
                    : store.updateTransaction(
                        id: existing.id,
                        title: title.text.trim(),
                        category: category,
                        amount: parsed,
                        isIncome: isIncome,
                      );
                if (!ok) {
                  _snack(dialogContext, store.financeLockReason);
                  return false;
                }
                return true;
              },
            ),
          );
        },
      );
    },
  );
}

Future<void> showAddTeamDialog(BuildContext context, AppStore store) async {
  final TextEditingController name = TextEditingController();
  await showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: const Text('Buat Tim Baru'),
        content: SizedBox(
          width: 380,
          child: TextField(
            controller: name,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nama tim',
              hintText: 'mis. Tim Desain',
            ),
          ),
        ),
        actions: _actions(
          dialogContext,
          saveLabel: 'Buat Tim',
          onSave: () {
            if (name.text.trim().isEmpty) {
              _snack(dialogContext, 'Nama tim belum diisi.');
              return false;
            }
            store.addTeam(name.text.trim());
            return true;
          },
        ),
      );
    },
  );
}

Future<void> showAddMemberDialog(
  BuildContext context,
  AppStore store,
  Team team,
) async {
  final TextEditingController name = TextEditingController();
  await showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: Text('Tambah Anggota — ${team.name}'),
        content: SizedBox(
          width: 380,
          child: TextField(
            controller: name,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nama anggota',
              hintText: 'mis. Sari',
            ),
          ),
        ),
        actions: _actions(
          dialogContext,
          saveLabel: 'Tambah Anggota',
          onSave: () {
            if (name.text.trim().isEmpty) {
              _snack(dialogContext, 'Nama anggota belum diisi.');
              return false;
            }
            store.addMember(team.id, name.text.trim());
            return true;
          },
        ),
      );
    },
  );
}

Widget _teamDropdown({
  required AppStore store,
  required String value,
  required ValueChanged<String?> onChanged,
}) {
  return DropdownButtonFormField<String>(
    value: value,
    decoration: const InputDecoration(labelText: 'Tim'),
    items: <DropdownMenuItem<String>>[
      for (final Team team in store.teams)
        DropdownMenuItem<String>(value: team.id, child: Text(team.name)),
    ],
    onChanged: onChanged,
  );
}

List<Widget> _actions(
  BuildContext dialogContext, {
  required String saveLabel,
  required bool Function() onSave,
}) {
  return <Widget>[
    TextButton(
      onPressed: () => Navigator.of(dialogContext).pop(),
      child: const Text('Batal'),
    ),
    FilledButton(
      onPressed: () {
        if (onSave()) {
          Navigator.of(dialogContext).pop();
        }
      },
      child: Text(saveLabel),
    ),
  ];
}

void _snack(BuildContext context, String message) {
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
}
