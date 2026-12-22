import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/state.dart';

/// Dialog CRUD KalaArtha: jadwal/rundown, tugas, transaksi, tim, anggota.

List<String> _divisions(AppStore store) {
  final Set<String> result = <String>{
    for (final DivisionBudget b
        in store.activeCommittee?.budgets ?? <DivisionBudget>[])
      b.division,
    for (final GroupMember m
        in store.activeCommittee?.members ?? <GroupMember>[])
      if (m.division.trim().isNotEmpty) m.division.trim(),
    'Umum',
  };
  return result.toList();
}

Future<void> showAddScheduleDialog(
  BuildContext context,
  AppStore store, {
  ScheduleItem? existing,
}) async {
  final List<Team> teams =
      store.activeTeams.isEmpty ? store.teams : store.activeTeams;
  if (teams.isEmpty) {
    _snack(context, 'Buat tim terlebih dahulu di tab Tim & Metode.');
    return;
  }
  final TextEditingController title =
      TextEditingController(text: existing?.title ?? '');
  final TextEditingController location =
      TextEditingController(text: existing?.location ?? '');
  final TextEditingController pic =
      TextEditingController(text: existing?.pic ?? '');
  final TextEditingController speaker =
      TextEditingController(text: existing?.speaker ?? '');
  String teamId = existing?.teamId ?? teams.first.id;
  if (!teams.any((Team t) => t.id == teamId)) teamId = teams.first.id;
  DateTime date = existing?.date ?? DateTime.now();
  int startMinute = existing?.startMinute ?? 9 * 60;
  int durationMinutes = existing?.durationMinutes ?? 60;
  String division = existing?.division ?? '';
  SessionStatus sessionStatus = existing?.sessionStatus ?? SessionStatus.belum;
  final List<String> divisions = <String>['', ..._divisions(store)];
  if (!divisions.contains(division)) division = '';

  await showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          return AlertDialog(
            title: Text(existing == null
                ? 'Tambah Jadwal / Rundown'
                : 'Ubah Jadwal / Rundown'),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: title,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Judul sesi/jadwal',
                        hintText: 'mis. Registrasi peserta',
                      ),
                    ),
                    const SizedBox(height: 14),
                    _teamDropdown(
                      store: store,
                      teams: teams,
                      value: teamId,
                      onChanged: (String? v) {
                        if (v != null) setState(() => teamId = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: division,
                      decoration: const InputDecoration(labelText: 'Divisi'),
                      items: <DropdownMenuItem<String>>[
                        for (final String d in divisions)
                          DropdownMenuItem<String>(
                            value: d,
                            child: Text(d.isEmpty ? 'Semua divisi' : d),
                          ),
                      ],
                      onChanged: (String? v) =>
                          setState(() => division = v ?? ''),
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
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.schedule),
                            label: Text(
                              '${(startMinute ~/ 60).toString().padLeft(2, '0')}.'
                              '${(startMinute % 60).toString().padLeft(2, '0')}',
                            ),
                            onPressed: () async {
                              final TimeOfDay? picked = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay(
                                  hour: startMinute ~/ 60,
                                  minute: startMinute % 60,
                                ),
                              );
                              if (picked != null) {
                                setState(
                                  () => startMinute =
                                      picked.hour * 60 + picked.minute,
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: durationMinutes,
                            decoration: const InputDecoration(
                              labelText: 'Durasi',
                            ),
                            items: <DropdownMenuItem<int>>[
                              for (final int d in <int>[
                                15,
                                30,
                                45,
                                60,
                                90,
                                120,
                                180,
                                240,
                                360,
                                480,
                              ])
                                DropdownMenuItem<int>(
                                  value: d,
                                  child: Text(
                                    d < 60
                                        ? '$d menit'
                                        : '${d ~/ 60} jam'
                                            '${d % 60 == 0 ? '' : ' ${d % 60} mnt'}',
                                  ),
                                ),
                            ],
                            onChanged: (int? v) {
                              if (v != null) {
                                setState(() => durationMinutes = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: location,
                      decoration: const InputDecoration(
                        labelText: 'Lokasi/ruangan',
                        hintText: 'mis. Aula utama',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: pic,
                            decoration: const InputDecoration(
                              labelText: 'PIC',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: speaker,
                            decoration: const InputDecoration(
                              labelText: 'Pembicara',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<SessionStatus>(
                      initialValue: sessionStatus,
                      decoration: const InputDecoration(
                        labelText: 'Status sesi',
                      ),
                      items: <DropdownMenuItem<SessionStatus>>[
                        for (final SessionStatus s in SessionStatus.values)
                          DropdownMenuItem<SessionStatus>(
                            value: s,
                            child: Text(s.label),
                          ),
                      ],
                      onChanged: (SessionStatus? v) {
                        if (v != null) setState(() => sessionStatus = v);
                      },
                    ),
                  ],
                ),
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
                final bool ok = existing == null
                    ? store.addSchedule(
                        title: title.text.trim(),
                        teamId: teamId,
                        date: date,
                        startMinute: startMinute,
                        durationMinutes: durationMinutes,
                        division: division,
                        location: location.text,
                        pic: pic.text,
                        speaker: speaker.text,
                        sessionStatus: sessionStatus,
                      )
                    : store.updateSchedule(
                        id: existing.id,
                        title: title.text.trim(),
                        teamId: teamId,
                        date: date,
                        startMinute: startMinute,
                        durationMinutes: durationMinutes,
                        division: division,
                        location: location.text,
                        pic: pic.text,
                        speaker: speaker.text,
                        sessionStatus: sessionStatus,
                      );
                if (!ok) {
                  _snack(
                    dialogContext,
                    store.activeEventLocked
                        ? store.eventLockedReason
                        : store.scheduleLockReason,
                  );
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

Future<void> showAddTaskDialog(
  BuildContext context,
  AppStore store, {
  TaskItem? existing,
}) async {
  final List<Team> teams =
      store.activeTeams.isEmpty ? store.teams : store.activeTeams;
  if (teams.isEmpty) {
    _snack(context, 'Buat tim terlebih dahulu di tab Tim & Metode.');
    return;
  }
  final TextEditingController title =
      TextEditingController(text: existing?.title ?? '');
  final TextEditingController assignee =
      TextEditingController(text: existing?.assignee ?? '');
  final TextEditingController description =
      TextEditingController(text: existing?.description ?? '');
  String teamId = existing?.teamId ?? teams.first.id;
  if (!teams.any((Team t) => t.id == teamId)) teamId = teams.first.id;
  DateTime due = existing?.due ?? DateTime.now().add(const Duration(days: 3));
  Priority priority = existing?.priority ?? Priority.sedang;
  String division = existing?.division ?? '';
  final List<String> divisions = <String>['', ..._divisions(store)];
  if (!divisions.contains(division)) division = '';
  final List<GroupMember> members =
      store.activeCommittee?.sortedMembers ?? <GroupMember>[];

  await showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          return AlertDialog(
            title: Text(existing == null ? 'Tambah Tugas' : 'Ubah Tugas'),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: title,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Judul tugas',
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (members.isNotEmpty)
                      DropdownButtonFormField<String>(
                        initialValue: members.any(
                          (GroupMember m) =>
                              m.profileName == assignee.text.trim(),
                        )
                            ? assignee.text.trim()
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Penanggung jawab (anggota panitia)',
                        ),
                        items: <DropdownMenuItem<String>>[
                          for (final GroupMember m in members)
                            DropdownMenuItem<String>(
                              value: m.profileName,
                              child: Text(
                                '${m.profileName} • ${m.jabatanLabel}'
                                '${m.division.isEmpty ? '' : ' • ${m.division}'}',
                              ),
                            ),
                        ],
                        onChanged: (String? v) {
                          if (v == null) return;
                          final GroupMember member = members.firstWhere(
                            (GroupMember m) => m.profileName == v,
                          );
                          setState(() {
                            assignee.text = v;
                            if (member.division.isNotEmpty) {
                              division = member.division;
                            }
                          });
                        },
                      )
                    else
                      TextField(
                        controller: assignee,
                        decoration: const InputDecoration(
                          labelText: 'Penanggung jawab',
                        ),
                      ),
                    const SizedBox(height: 14),
                    _teamDropdown(
                      store: store,
                      teams: teams,
                      value: teamId,
                      onChanged: (String? v) {
                        if (v != null) setState(() => teamId = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: division,
                      decoration: const InputDecoration(labelText: 'Divisi'),
                      items: <DropdownMenuItem<String>>[
                        for (final String d in divisions)
                          DropdownMenuItem<String>(
                            value: d,
                            child: Text(d.isEmpty ? 'Tanpa divisi' : d),
                          ),
                      ],
                      onChanged: (String? v) =>
                          setState(() => division = v ?? ''),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: description,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Deskripsi (opsional)',
                      ),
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
                            initialValue: priority,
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
                              if (v != null) setState(() => priority = v);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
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
                if (store.activeEventLocked) {
                  _snack(dialogContext, store.eventLockedReason);
                  return false;
                }
                final String who = assignee.text.trim().isEmpty
                    ? 'Belum ditentukan'
                    : assignee.text.trim();
                if (existing == null) {
                  store.addTask(
                    title: title.text.trim(),
                    teamId: teamId,
                    assignee: who,
                    due: due,
                    priority: priority,
                    division: division,
                    description: description.text,
                  );
                } else {
                  store.updateTask(
                    id: existing.id,
                    title: title.text.trim(),
                    teamId: teamId,
                    assignee: who,
                    due: due,
                    priority: priority,
                    division: division,
                    description: description.text,
                  );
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

const List<String> incomeCategories = <String>[
  'Dana Kampus',
  'Sponsor',
  'Registrasi Peserta',
  'Iuran Panitia',
  'Donasi',
  'Pendapatan',
  'Lainnya',
];
const List<String> expenseCategories = <String>[
  'Honor Narasumber',
  'Sewa Tempat/Peralatan',
  'Konsumsi',
  'Perlengkapan',
  'Transportasi',
  'Publikasi',
  'Sertifikat',
  'Dokumentasi',
  'Dekorasi',
  'Operasional',
  'Lainnya',
];
const List<String> paymentMethods = <String>[
  'Tunai',
  'Transfer Bank',
  'E-Wallet',
  'QRIS',
  'Kartu',
];

Future<void> showAddTransactionDialog(
  BuildContext context,
  AppStore store, {
  TransactionItem? existing,
}) async {
  final TextEditingController title =
      TextEditingController(text: existing?.title ?? '');
  final TextEditingController amount =
      TextEditingController(text: existing?.amount.toString() ?? '');
  final TextEditingController payee =
      TextEditingController(text: existing?.payee ?? '');
  final TextEditingController receiptNumber =
      TextEditingController(text: existing?.receiptNumber ?? '');
  bool isIncome = existing?.isIncome ?? true;
  String category = existing?.category ??
      (isIncome ? incomeCategories.first : expenseCategories.first);
  String division = existing?.division ?? '';
  final List<String> divisions = _divisions(store);
  if (division.isEmpty) division = divisions.first;
  if (!divisions.contains(division)) divisions.insert(0, division);
  DateTime date = existing?.date ?? DateTime.now();
  String paymentMethod = existing?.paymentMethod ?? 'Tunai';
  if (!paymentMethods.contains(paymentMethod)) paymentMethod = 'Tunai';
  String receiptName = existing?.receiptName ?? '';
  String? receiptBase64 = existing?.receiptBase64;
  String? fundRequestId = existing?.fundRequestId;
  final List<FundRequest> fundRequests =
      (store.activeCommittee?.fundRequests ?? <FundRequest>[])
          .where(
            (FundRequest r) =>
                r.status == FundRequestStatus.disetujuiKetua ||
                r.status == FundRequestStatus.dicairkan ||
                r.status == FundRequestStatus.realisasi,
          )
          .toList();

  await showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          final List<String> categories =
              isIncome ? incomeCategories : expenseCategories;
          if (!categories.contains(category)) category = categories.first;
          return AlertDialog(
            title:
                Text(existing == null ? 'Catat Transaksi' : 'Ubah Transaksi'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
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
                        hintText: 'mis. Sewa sound system',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: amount,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Nominal (Rp)',
                        prefixText: 'Rp ',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: category,
                            decoration:
                                const InputDecoration(labelText: 'Kategori'),
                            items: <DropdownMenuItem<String>>[
                              for (final String c in categories)
                                DropdownMenuItem<String>(
                                  value: c,
                                  child: Text(c),
                                ),
                            ],
                            onChanged: (String? v) {
                              if (v != null) setState(() => category = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: division,
                            decoration:
                                const InputDecoration(labelText: 'Divisi'),
                            items: <DropdownMenuItem<String>>[
                              for (final String d in divisions)
                                DropdownMenuItem<String>(
                                  value: d,
                                  child: Text(d),
                                ),
                            ],
                            onChanged: (String? v) {
                              if (v != null) setState(() => division = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_month),
                            label: Text(
                              'Kejadian ${formatTanggalSingkat(date)}',
                            ),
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
                          child: DropdownButtonFormField<String>(
                            initialValue: paymentMethod,
                            decoration: const InputDecoration(
                              labelText: 'Metode pembayaran',
                            ),
                            items: <DropdownMenuItem<String>>[
                              for (final String m in paymentMethods)
                                DropdownMenuItem<String>(
                                  value: m,
                                  child: Text(m),
                                ),
                            ],
                            onChanged: (String? v) {
                              if (v != null) {
                                setState(() => paymentMethod = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: payee,
                      decoration: InputDecoration(
                        labelText:
                            isIncome ? 'Sumber dana' : 'Penerima / vendor',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: receiptNumber,
                            decoration: const InputDecoration(
                              labelText: 'No. bukti/kwitansi',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.attach_file),
                            label: Text(
                              receiptName.isEmpty
                                  ? 'Lampirkan bukti'
                                  : receiptName,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onPressed: () async {
                              final PlatformFile? file =
                                  await FilePicker.pickFile(
                                dialogTitle: 'Pilih kwitansi/bukti',
                                type: FileType.custom,
                                allowedExtensions: <String>[
                                  'pdf',
                                  'jpg',
                                  'jpeg',
                                  'png',
                                  'webp',
                                ],
                              );
                              if (file == null) return;
                              final int? size = await file.length();
                              if (size != null && size > 2 * 1024 * 1024) {
                                if (context.mounted) {
                                  _snack(
                                    context,
                                    'Bukti terlalu besar (maksimal 2 MB).',
                                  );
                                }
                                return;
                              }
                              final bytes = await file.readAsBytes();
                              setState(() {
                                receiptName = file.name;
                                receiptBase64 = base64Encode(bytes);
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    if (fundRequests.isNotEmpty && !isIncome) ...<Widget>[
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String?>(
                        initialValue: fundRequestId,
                        decoration: const InputDecoration(
                          labelText: 'Hubungkan ke pengajuan dana',
                        ),
                        items: <DropdownMenuItem<String?>>[
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Tidak terhubung'),
                          ),
                          for (final FundRequest r in fundRequests)
                            DropdownMenuItem<String?>(
                              value: r.id,
                              child: Text('${r.division}: ${r.title}'),
                            ),
                        ],
                        onChanged: (String? v) =>
                            setState(() => fundRequestId = v),
                      ),
                    ],
                  ],
                ),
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
                        date: date,
                        division: division,
                        payee: payee.text,
                        paymentMethod: paymentMethod,
                        receiptNumber: receiptNumber.text,
                        receiptName: receiptName,
                        receiptBase64: receiptBase64,
                        fundRequestId: fundRequestId,
                      )
                    : store.updateTransaction(
                        id: existing.id,
                        title: title.text.trim(),
                        category: category,
                        amount: parsed,
                        isIncome: isIncome,
                        date: date,
                        division: division,
                        payee: payee.text,
                        paymentMethod: paymentMethod,
                        receiptNumber: receiptNumber.text,
                        receiptName: receiptName,
                        receiptBase64: receiptBase64,
                        fundRequestId: fundRequestId,
                      );
                if (!ok) {
                  _snack(
                    dialogContext,
                    store.activeEventLocked
                        ? store.eventLockedReason
                        : store.financeLockReason,
                  );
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
  List<Team>? teams,
  required String value,
  required ValueChanged<String?> onChanged,
}) {
  return DropdownButtonFormField<String>(
    initialValue: value,
    decoration: const InputDecoration(labelText: 'Tim'),
    items: <DropdownMenuItem<String>>[
      for (final Team team in teams ?? store.teams)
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
