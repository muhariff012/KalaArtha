import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/services/ai_team_service.dart';
import 'package:kalaartha/services/excel_export.dart';
import 'package:kalaartha/services/lpj_export.dart';
import 'package:kalaartha/services/sync_service.dart';
import 'package:kalaartha/state.dart';

Position _byTitle(AppStore store, String title) =>
    store.activeCommittee!.positions.firstWhere(
      (Position p) => p.title == title,
    );

/// Store dengan acara nyata bersih + bendahara ter-unlock.
AppStore _realStore() {
  final AppStore store = AppStore();
  store.createCommittee(
    name: 'Panitia Seminar',
    eventName: 'Seminar & Workshop Kampus 2026',
    eventDate: DateTime(2026, 11, 14),
    chairName: 'Alya',
    financePassword: 'KalaArtha2026',
  );
  store.updateGroupMember(
    memberId: store.activeCommittee!.members.first.id,
    role: CommitteeRole.ketua,
    division: '',
  );
  return store;
}

void _actAs(AppStore store, String title) {
  store.setActingPosition(_byTitle(store, title).id);
}

void _unlockTreasurer(AppStore store) {
  _actAs(store, 'Bendahara');
  expect(store.unlockFinance('KalaArtha2026'), isNull);
}

void main() {
  group('pembentukan: placeholder diklaim, Dokumentasi tersedia', () {
    test('anggota bergabung mengklaim placeholder, tidak ada node ganda', () {
      final AppStore store = _realStore();
      final Committee committee = store.activeCommittee!;
      expect(
        committee.positions.any(
          (Position p) => p.title == 'Koordinator Dokumentasi',
        ),
        isTrue,
      );
      final int before = committee.positions.length;
      // Simulasikan perangkat anggota lain yang bergabung.
      store.currentMemberIds.remove(committee.id);
      final JoinGroupResult joined = store.joinGroupWithCode(
        committee.inviteCode,
        name: 'Raka',
      );
      expect(joined.status, JoinGroupStatus.joined);
      final GroupMember raka = committee.members.firstWhere(
        (GroupMember m) => m.profileName == 'Raka',
      );
      _actAs(store, 'Ketua');
      store.updateGroupMember(
        memberId: raka.id,
        role: CommitteeRole.koordinator,
        division: 'Dokumentasi',
      );
      expect(committee.positions.length, before);
      expect(_byTitle(store, 'Koordinator Dokumentasi').personName, 'Raka');
    });
  });

  group('isolasi multi-acara', () {
    test('data contoh tidak mencemari acara nyata', () {
      final AppStore store = _realStore();
      expect(store.activeTransactions, isEmpty);
      expect(store.activeTasks, isEmpty);
      expect(store.activeSchedules, isEmpty);
      expect(store.balance, 0);
      _unlockTreasurer(store);
      store.addTransaction(
        title: 'Dana kampus',
        category: 'Dana Kampus',
        amount: 10000000,
        isIncome: true,
        division: 'Umum',
      );
      expect(store.balance, 10000000);
      // Kembali ke data contoh: saldo contoh tidak berubah oleh acara nyata.
      final Committee sample =
          store.committees.firstWhere((Committee c) => c.isSample);
      store.setActiveCommittee(sample.id);
      expect(
        store.activeTransactions.any(
          (TransactionItem t) => t.title == 'Dana kampus',
        ),
        isFalse,
      );
    });
  });

  group('keuangan/LPJ', () {
    test('transaksi lengkap: divisi, tanggal, bukti, dicatat oleh', () {
      final AppStore store = _realStore();
      _unlockTreasurer(store);
      final bool ok = store.addTransaction(
        title: 'Sewa sound system',
        category: 'Sewa Tempat/Peralatan',
        amount: 1500000,
        isIncome: false,
        date: DateTime(2026, 11, 10),
        division: 'Perlengkapan',
        payee: 'CV Audio Jaya',
        paymentMethod: 'Transfer Bank',
        receiptNumber: 'INV-001',
        receiptName: 'kwitansi-sound.jpg',
        receiptBase64: base64Encode(<int>[1, 2, 3]),
      );
      expect(ok, isTrue);
      final TransactionItem item = store.activeTransactions.single;
      expect(item.division, 'Perlengkapan');
      expect(item.date, DateTime(2026, 11, 10));
      expect(item.payee, 'CV Audio Jaya');
      expect(item.proofStatus, ProofStatus.terlampir);
      expect(item.recordedBy, isNotEmpty);
      expect(store.divisionSpent('Perlengkapan'), 1500000);
      expect(
        store.verifyTransactionProof(item.id, ProofStatus.terverifikasi),
        isTrue,
      );
      expect(item.proofStatus, ProofStatus.terverifikasi);
      expect(
        store.activeAuditLog.any(
          (FinanceAuditEntry e) => e.action == 'catat_pengeluaran',
        ),
        isTrue,
      );
    });

    test('pengajuan dana: cair -> realisasi -> kembalian -> selesai', () {
      final AppStore store = _realStore();
      _actAs(store, 'Koordinator Konsumsi');
      final FundRequest? request = store.submitFundRequest(
        division: 'Konsumsi',
        title: 'Konsumsi peserta',
        amount: 2000000,
      );
      expect(request, isNotNull);
      _unlockTreasurer(store);
      expect(store.reviewFundRequest(request!.id, approve: true), isTrue);
      _actAs(store, 'Ketua');
      expect(store.decideFundRequest(request.id, approve: true), isTrue);
      _unlockTreasurer(store);
      expect(store.disburseFundRequest(request.id), isTrue);
      expect(request.status, FundRequestStatus.dicairkan);
      expect(request.outstanding, 2000000);
      store.addTransaction(
        title: 'Nasi kotak 200 porsi',
        category: 'Konsumsi',
        amount: 1700000,
        isIncome: false,
        division: 'Konsumsi',
        fundRequestId: request.id,
        receiptName: 'nota-konsumsi.jpg',
        receiptBase64: base64Encode(<int>[4, 5]),
      );
      expect(request.transactionIds, isNotEmpty);
      expect(
        store.settleFundRequest(request.id, returnedAmount: 300000),
        isTrue,
      );
      expect(request.realizedAmount, 1700000);
      expect(request.outstanding, 0);
      expect(request.status, FundRequestStatus.selesai);
    });

    test('RAB, LPJ HTML, dan Excel memuat rantai lengkap', () {
      final AppStore store = _realStore();
      _unlockTreasurer(store);
      store.setDivisionBudget('Konsumsi', 2500000);
      expect(
        store.addRabItem(
          division: 'Konsumsi',
          item: 'Nasi kotak',
          quantity: 200,
          unit: 'porsi',
          unitPrice: 10000,
          fundingSource: 'Dana kampus',
        ),
        isNotNull,
      );
      store.addTransaction(
        title: 'Dana kampus',
        category: 'Dana Kampus',
        amount: 5000000,
        isIncome: true,
        division: 'Umum',
      );
      store.addTransaction(
        title: 'Nasi kotak',
        category: 'Konsumsi',
        amount: 1700000,
        isIncome: false,
        division: 'Konsumsi',
        receiptName: 'nota.jpg',
        receiptBase64: base64Encode(<int>[1]),
      );
      _actAs(store, 'Ketua');
      store.updateEventReport(
        narrative: 'Seminar berjalan lancar.',
        evaluation: 'Antrian registrasi perlu dipercepat.',
        supervisorName: 'Dr. Pembina',
        actualParticipants: 180,
        remainingFundDecision: 'Sisa dana ke kas himpunan.',
        handoverNote: 'Arsip diserahkan ke sekretaris.',
      );
      final String html = utf8.decode(
        buildLpjHtml(
          committee: store.activeCommittee!,
          transactions: store.activeTransactions,
          tasks: store.activeTasks,
          schedules: store.activeSchedules,
          auditLog: store.activeAuditLog,
        ),
      );
      for (final String expected in <String>[
        'LAPORAN PERTANGGUNGJAWABAN',
        'RAB vs Realisasi',
        'Seminar berjalan lancar.',
        'Antrian registrasi',
        'Dr. Pembina',
        'Sisa dana ke kas himpunan.',
        'nota.jpg',
        'Ketua Panitia',
        'Bendahara',
      ]) {
        expect(html, contains(expected), reason: expected);
      }
      final List<int> xlsx = buildFinanceWorkbook(
        committee: store.activeCommittee!,
        transactions: store.activeTransactions,
        fundRequests: store.activeCommittee!.fundRequests,
        auditLog: store.activeAuditLog,
      );
      expect(xlsx.length, greaterThan(1000));
    });
  });

  group('penutupan, arsip, backup', () {
    test('tutup acara mengunci data; backup tanpa password; restore terpisah',
        () {
      final AppStore store = _realStore();
      _unlockTreasurer(store);
      store.addTransaction(
        title: 'Dana kampus',
        category: 'Dana Kampus',
        amount: 3000000,
        isIncome: true,
      );
      final String backup = store.exportEventBackup()!;
      expect(backup, isNot(contains('financePasswordHash')));
      expect(backup, isNot(contains('KalaArtha2026')));

      _actAs(store, 'Ketua');
      store.setEventStatus(EventStatus.lpj);
      expect(store.closeEvent(), isTrue);
      expect(store.activeCommittee!.isClosed, isTrue);
      _unlockTreasurer(store);
      expect(
        store.addTransaction(
          title: 'Tidak boleh',
          category: 'Lainnya',
          amount: 1000,
          isIncome: true,
        ),
        isFalse,
      );
      final int tasksBefore = store.activeTasks.length;
      store.addTask(
        title: 'Tidak boleh',
        teamId:
            store.activeTeams.isEmpty ? 'tim-x' : store.activeTeams.first.id,
        assignee: 'Alya',
        due: DateTime(2026, 11, 15),
      );
      expect(store.activeTasks.length, tasksBefore);

      final int committeesBefore = store.committees.length;
      final Committee? restored = store.importEventBackup(backup);
      expect(restored, isNotNull);
      expect(store.committees.length, committeesBefore + 1);
      expect(restored!.id, isNot(store.committees.first.id));
      expect(store.activeTransactions.single.title, 'Dana kampus');
    });
  });

  group('hari-H: rundown menit dan edit', () {
    test('rundown punya menit/lokasi/PIC/status dan bisa digeser', () {
      final AppStore store = _realStore();
      if (store.activeTeams.isEmpty) store.addTeam('Panitia');
      final String teamId = store.activeTeams.first.id;
      expect(
        store.addSchedule(
          title: 'Pembukaan',
          teamId: teamId,
          date: DateTime(2026, 11, 14),
          startMinute: 8 * 60 + 30,
          durationMinutes: 45,
          division: 'Acara',
          location: 'Aula Utama',
          pic: 'Eka',
          speaker: 'Rektor',
        ),
        isTrue,
      );
      final ScheduleItem item = store.activeSchedules.single;
      expect(item.startTimeLabel, '08.30');
      expect(item.endTimeLabel, '09.15');
      expect(item.location, 'Aula Utama');
      expect(
        store.updateSchedule(
          id: item.id,
          startMinute: item.startMinute + 15,
          sessionStatus: SessionStatus.berlangsung,
          changeNote: 'geser cepat',
        ),
        isTrue,
      );
      expect(item.startTimeLabel, '08.45');
      expect(item.sessionStatus, SessionStatus.berlangsung);
      expect(item.changeHistory, isNotEmpty);
    });

    test('tugas manual terhubung divisi/anggota dan bisa diedit', () {
      final AppStore store = _realStore();
      if (store.activeTeams.isEmpty) store.addTeam('Panitia');
      store.addTask(
        title: 'Siapkan backdrop',
        teamId: store.activeTeams.first.id,
        assignee: 'Alya',
        due: DateTime(2026, 11, 13),
        division: 'Perlengkapan',
      );
      final TaskItem task = store.activeTasks.single;
      expect(task.division, 'Perlengkapan');
      expect(
        store.updateTask(id: task.id, title: 'Siapkan backdrop + banner'),
        isTrue,
      );
      expect(task.title, contains('banner'));
    });
  });

  group('AI dan izin', () {
    test('izin keuangan AI terkunci permanen', () {
      expect(AppStore.aiFinanceAllowed, isFalse);
    });

    test('AI nonaktif menolak applyAiPlan', () {
      final AppStore store = _realStore();
      store.updateIntegrationSettings(mcpEnabled: false);
      expect(
        () => store.applyAiPlan(
          AiPlan(
            committeeName: 'X',
            eventName: 'Y',
            positions: <AiPosition>[],
            tasks: <AiTask>[],
            schedules: <AiSchedule>[],
            source: 'uji',
          ),
          eventDate: DateTime(2026, 11, 14),
        ),
        throwsStateError,
      );
    });
  });

  group('merge sinkronisasi', () {
    Map<String, dynamic> state({
      List<Map<String, dynamic>> tasks = const <Map<String, dynamic>>[],
      List<Map<String, dynamic>> transactions = const <Map<String, dynamic>>[],
    }) =>
        <String, dynamic>{
          'format': 'kalaartha-backup-v1',
          'committee': <String, dynamic>{
            'id': 'acara-1',
            'members': <dynamic>[],
            'positions': <dynamic>[],
            'budgets': <dynamic>[],
            'fundRequests': <dynamic>[],
            'rabItems': <dynamic>[],
          },
          'teams': <dynamic>[],
          'schedules': <dynamic>[],
          'tasks': tasks,
          'transactions': transactions,
          'aiProposals': <dynamic>[],
          'auditLog': <dynamic>[],
        };

    test('tugas last-write-wins, keuangan konflik tidak ditimpa', () {
      final MergeResult merged = mergeEventStates(
        state(
          tasks: <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 't1',
              'title': 'Versi lokal baru',
              'updatedAt': '2026-11-14T10:00:00',
            },
          ],
          transactions: <Map<String, dynamic>>[
            <String, dynamic>{'id': 'x1', 'amount': 1000},
          ],
        ),
        state(
          tasks: <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 't1',
              'title': 'Versi server lama',
              'updatedAt': '2026-11-14T09:00:00',
            },
            <String, dynamic>{
              'id': 't2',
              'title': 'Dari perangkat lain',
              'updatedAt': '2026-11-14T09:30:00',
            },
          ],
          transactions: <Map<String, dynamic>>[
            <String, dynamic>{'id': 'x1', 'amount': 2000},
          ],
        ),
      );
      final List<dynamic> tasks = merged.state['tasks'] as List<dynamic>;
      expect(tasks.length, 2);
      expect(
        tasks.any(
          (dynamic t) => (t as Map)['title'] == 'Versi lokal baru',
        ),
        isTrue,
      );
      expect(merged.financeConflicts, 1);
    });
  });
}
