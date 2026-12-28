import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/services/lpj_export.dart';
import 'package:kalaartha/state.dart';

/// Uji ulang skenario yang sama dengan laporan studi kasus awal:
/// Seminar & Workshop Kampus 2026, 15 panitia, 5 divisi,
/// pagu Rp14,8 jt, pemasukan Rp15,4 jt, pengeluaran Rp14,35 jt,
/// sisa kas Rp1,05 jt, LPJ lalu penutupan.
void main() {
  test('siklus penuh pembentukan sampai penutupan dan LPJ', () {
    final AppStore store = AppStore();
    store.createCommittee(
      name: 'Panitia Seminar & Workshop Kampus 2026',
      eventName: 'Seminar & Workshop Kampus 2026',
      eventDate: DateTime(2026, 11, 14),
      chairName: 'Alya',
      financePassword: 'KalaArtha2026',
    );
    final Committee committee = store.activeCommittee!;
    if (store.activeTeams.isEmpty) store.addTeam('Panitia');
    final String teamId = store.activeTeams.first.id;

    // Pembentukan: 14 anggota bergabung (total 15 dengan ketua),
    // ketua menempatkan koordinator 5 divisi termasuk Dokumentasi.
    const List<String> names = <String>[
      'Bima',
      'Citra',
      'Dimas',
      'Eka',
      'Fajar',
      'Gita',
      'Hadi',
      'Intan',
      'Joko',
      'Kiki',
      'Lala',
      'Made',
      'Nina',
      'Omar',
    ];
    for (final String name in names) {
      store.currentMemberIds.remove(committee.id);
      final JoinGroupResult joined =
          store.joinGroupWithCode(committee.inviteCode, name: name);
      expect(joined.status, JoinGroupStatus.joined, reason: name);
    }
    expect(committee.members.length, 15);
    store.setActingPosition(committee.chair!.id);
    const Map<String, String> coordinators = <String, String>{
      'Eka': 'Acara',
      'Hadi': 'Perlengkapan',
      'Gita': 'Humas',
      'Intan': 'Konsumsi',
      'Kiki': 'Dokumentasi',
    };
    coordinators.forEach((String name, String division) {
      final GroupMember member = committee.members.firstWhere(
        (GroupMember m) => m.profileName == name,
      );
      expect(
        store.updateGroupMember(
          memberId: member.id,
          role: CommitteeRole.koordinator,
          division: division,
        ),
        isTrue,
        reason: name,
      );
    });
    // Tidak ada node ganda untuk koordinator yang mengklaim placeholder.
    for (final String division in coordinators.values) {
      expect(
        committee.positions
            .where(
              (Position p) =>
                  p.role == CommitteeRole.koordinator &&
                  p.division == division &&
                  p.personName != 'Belum diisi',
            )
            .length,
        1,
        reason: division,
      );
    }
    // Bendahara ditunjuk ketua.
    final GroupMember dimas = committee.members.firstWhere(
      (GroupMember m) => m.profileName == 'Dimas',
    );
    expect(
      store.updateGroupMember(
        memberId: dimas.id,
        role: CommitteeRole.bendahara,
      ),
      isTrue,
    );

    // Persiapan: tugas terhubung divisi/anggota + rundown menit.
    store.addTask(
      title: 'Konfirmasi narasumber',
      teamId: teamId,
      assignee: 'Eka',
      due: DateTime(2026, 11, 1),
      division: 'Acara',
    );
    store.addTask(
      title: 'Siapkan dokumentasi foto/video',
      teamId: teamId,
      assignee: 'Kiki',
      due: DateTime(2026, 11, 13),
      division: 'Dokumentasi',
    );
    expect(store.activeTasks.length, 2);
    expect(
      store.addSchedule(
        title: 'Pembukaan dan sambutan',
        teamId: teamId,
        date: DateTime(2026, 11, 14),
        startMinute: 8 * 60 + 30,
        durationMinutes: 30,
        division: 'Acara',
        location: 'Aula Utama',
        pic: 'Eka',
      ),
      isTrue,
    );
    expect(
      store.addSchedule(
        title: 'Materi utama',
        teamId: teamId,
        date: DateTime(2026, 11, 14),
        startMinute: 9 * 60,
        durationMinutes: 90,
        division: 'Acara',
        location: 'Aula Utama',
        pic: 'Eka',
        speaker: 'Dr. Narasumber',
      ),
      isTrue,
    );

    // Keuangan oleh bendahara ter-unlock: pagu total 14,8 jt.
    store.setActingPosition(
      committee.positions
          .firstWhere((Position p) => p.role == CommitteeRole.bendahara)
          .id,
    );
    expect(store.unlockFinance('KalaArtha2026'), isNull);
    const Map<String, int> budgets = <String, int>{
      'Acara': 4000000,
      'Perlengkapan': 3500000,
      'Humas': 1800000,
      'Konsumsi': 4000000,
      'Dokumentasi': 1500000,
    };
    budgets.forEach(store.setDivisionBudget);
    expect(
      committee.budgets.fold<int>(
        0,
        (int sum, DivisionBudget b) => sum + b.limitAmount,
      ),
      14800000,
    );
    store.addRabItem(
      division: 'Konsumsi',
      item: 'Nasi kotak peserta',
      quantity: 200,
      unit: 'porsi',
      unitPrice: 15000,
      fundingSource: 'Registrasi peserta',
    );
    // Pemasukan total 15,4 jt.
    store.addTransaction(
      title: 'Dana kemahasiswaan',
      category: 'Dana Kampus',
      amount: 8000000,
      isIncome: true,
      division: 'Umum',
      date: DateTime(2026, 10, 20),
    );
    store.addTransaction(
      title: 'Sponsor perusahaan',
      category: 'Sponsor',
      amount: 4000000,
      isIncome: true,
      division: 'Humas',
      date: DateTime(2026, 10, 27),
    );
    store.addTransaction(
      title: 'Registrasi 170 peserta',
      category: 'Registrasi Peserta',
      amount: 3400000,
      isIncome: true,
      division: 'Umum',
      date: DateTime(2026, 11, 10),
    );
    expect(
      store.activeTransactions
          .where((TransactionItem t) => t.isIncome)
          .fold<int>(0, (int sum, TransactionItem t) => sum + t.amount),
      15400000,
    );

    // Pengajuan dana konsumsi: cair 3 jt, realisasi 2,85 jt,
    // kembalian 150 rb.
    store.setActingPosition(
      committee.positions
          .firstWhere((Position p) => p.title == 'Koordinator Konsumsi')
          .id,
    );
    final FundRequest request = store.submitFundRequest(
      division: 'Konsumsi',
      title: 'Konsumsi peserta dan panitia',
      amount: 3000000,
    )!;
    store.setActingPosition(
      committee.positions
          .firstWhere((Position p) => p.role == CommitteeRole.bendahara)
          .id,
    );
    expect(store.unlockFinance('KalaArtha2026'), isNull);
    expect(store.reviewFundRequest(request.id, approve: true), isTrue);
    store.setActingPosition(committee.chair!.id);
    expect(store.decideFundRequest(request.id, approve: true), isTrue);
    store.setActingPosition(
      committee.positions
          .firstWhere((Position p) => p.role == CommitteeRole.bendahara)
          .id,
    );
    expect(store.unlockFinance('KalaArtha2026'), isNull);
    expect(store.disburseFundRequest(request.id), isTrue);

    // Pengeluaran total 14,35 jt dengan divisi/tanggal/bukti.
    void expense(
      String title,
      String category,
      int amount,
      String division, {
      String? fundRequestId,
    }) {
      expect(
        store.addTransaction(
          title: title,
          category: category,
          amount: amount,
          isIncome: false,
          division: division,
          date: DateTime(2026, 11, 14),
          payee: 'Vendor $division',
          paymentMethod: 'Transfer Bank',
          receiptNumber: 'INV-$division',
          receiptName: 'bukti-$division.jpg',
          receiptBase64: base64Encode(<int>[1, 2, 3]),
          fundRequestId: fundRequestId,
        ),
        isTrue,
        reason: title,
      );
    }

    expense('Honor narasumber', 'Honor Narasumber', 3500000, 'Acara');
    expense('Sewa aula dan sound', 'Sewa Tempat/Peralatan', 3200000,
        'Perlengkapan');
    expense('Publikasi dan banner', 'Publikasi', 1500000, 'Humas & Publikasi');
    expense('Konsumsi peserta', 'Konsumsi', 2850000, 'Konsumsi',
        fundRequestId: request.id);
    expense(
        'Dokumentasi dan sertifikat', 'Dokumentasi', 1800000, 'Dokumentasi');
    expense('Operasional dan transport', 'Operasional', 1500000, 'Acara');
    expect(
      store.activeTransactions
          .where((TransactionItem t) => !t.isIncome)
          .fold<int>(0, (int sum, TransactionItem t) => sum + t.amount),
      14350000,
    );
    expect(store.balance, 1050000);
    expect(
      store.settleFundRequest(request.id, returnedAmount: 150000),
      isTrue,
    );
    expect(request.status, FundRequestStatus.selesai);
    for (final TransactionItem t
        in store.activeTransactions.where((TransactionItem t) => !t.isIncome)) {
      expect(
        store.verifyTransactionProof(t.id, ProofStatus.terverifikasi),
        isTrue,
      );
    }
    expect(store.transactionsNeedingProof, isEmpty);

    // Hari-H: status sesi + geser rundown.
    store.setActingPosition(committee.chair!.id);
    store.setEventStatus(EventStatus.berjalan);
    final ScheduleItem opening = store.activeSchedules.first;
    expect(
      store.updateSchedule(
        id: opening.id,
        startMinute: opening.startMinute + 15,
        sessionStatus: SessionStatus.selesai,
        changeNote: 'molor 15 menit',
      ),
      isTrue,
    );
    expect(opening.startTimeLabel, '08.45');

    // LPJ + penutupan.
    store.setEventStatus(EventStatus.selesai);
    store.setEventStatus(EventStatus.lpj);
    expect(
      store.updateEventReport(
        narrative: 'Seminar dan workshop diikuti 170 peserta.',
        evaluation: 'Registrasi perlu loket tambahan.',
        supervisorName: 'Dr. Pembina',
        targetParticipants: 200,
        actualParticipants: 170,
        remainingFundDecision: 'Sisa Rp1.050.000 ke kas himpunan.',
        handoverNote: 'Arsip dan aset diserahkan ke sekretaris.',
        eventLocation: 'Aula Utama',
        institution: 'Universitas Contoh',
      ),
      isTrue,
    );
    final String html = utf8.decode(
      buildLpjHtml(
        committee: committee,
        transactions: store.activeTransactions,
        tasks: store.activeTasks,
        schedules: store.activeSchedules,
        auditLog: store.activeAuditLog,
      ),
    );
    expect(html, contains('RAB vs Realisasi'));
    expect(html, contains('Dr. Pembina'));
    expect(store.closeEvent(), isTrue);
    expect(committee.eventStatus, EventStatus.ditutup);
    expect(store.activeEventLocked, isTrue);
    // Backup arsip tetap bisa dibuat sesudah ditutup.
    expect(store.exportEventBackup(), isNotNull);
  });
}
