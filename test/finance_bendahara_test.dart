import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/pages/finance_page.dart';
import 'package:kalaartha/state.dart';

Position _byRole(AppStore store, CommitteeRole role) =>
    store.activeCommittee!.positions.firstWhere(
      (Position p) => p.role == role,
    );

void _setupPassword(AppStore store) {
  store.setActingPosition(_byRole(store, CommitteeRole.ketua).id);
  expect(
    store.setupFinancePassword(
      chairPassword: 'KalaArtha2026',
      chairConfirmation: 'KalaArtha2026',
    ),
    isNull,
  );
}

void main() {
  group('password keuangan dari Ketua untuk Bendahara', () {
    test(
        'setup oleh Ketua wajib konfirmasi sama dan hash tidak memuat plaintext',
        () {
      final AppStore store = AppStore();
      store.setActingPosition(_byRole(store, CommitteeRole.ketua).id);

      expect(
        store.setupFinancePassword(
          chairPassword: 'pendek1',
          chairConfirmation: 'pendek1',
        ),
        contains('minimal 8'),
      );
      expect(
        store.setupFinancePassword(
          chairPassword: 'KalaArtha2026',
          chairConfirmation: 'Berbeda2026',
        ),
        contains('Konfirmasi password Ketua tidak sama'),
      );
      _setupPassword(store);

      final Committee committee = store.activeCommittee!;
      expect(committee.hasFinancePassword, isTrue);
      expect(committee.financePasswordHash, isNot(contains('KalaArtha')));
      expect(
        jsonEncode(committee.toJson()),
        isNot(contains('KalaArtha2026')),
      );
      expect(committee.financePasswordIterations, greaterThan(10000));
    });

    test('bendahara tanpa unlock ditolak, sesi kedaluwarsa terkunci', () {
      DateTime now = DateTime(2026, 12, 21, 13);
      final AppStore store = AppStore(nowProvider: () => now);
      _setupPassword(store);
      store.setActingPosition(_byRole(store, CommitteeRole.bendahara).id);

      expect(store.canEditFinance, isFalse);
      expect(
        store.addTransaction(
          title: 'Uji terkunci',
          category: 'Lainnya',
          amount: 1000,
          isIncome: true,
        ),
        isFalse,
      );
      expect(store.unlockFinance('KalaArtha2026'), isNull);
      expect(store.canEditFinance, isTrue);

      now = now.add(const Duration(minutes: 11));
      expect(store.isFinanceUnlocked, isFalse);
      expect(store.canEditFinance, isFalse);
    });

    test('password salah dibatasi dan tercatat di audit log', () {
      DateTime now = DateTime(2026, 12, 21, 13);
      final AppStore store = AppStore(nowProvider: () => now);
      _setupPassword(store);
      store.setActingPosition(_byRole(store, CommitteeRole.bendahara).id);

      for (int i = 0; i < 5; i++) {
        expect(store.unlockFinance('Salah2026'), isNotNull);
      }
      expect(
        store.unlockFinance('KalaArtha2026'),
        contains('Terlalu banyak percobaan'),
      );
      expect(
        store.financeAuditLog.where(
          (FinanceAuditEntry e) => e.result == 'password_salah',
        ),
        hasLength(5),
      );

      now = now.add(const Duration(minutes: 2));
      expect(store.unlockFinance('KalaArtha2026'), isNull);
    });

    test('tahu password tanpa izin editor bendahara tetap ditolak', () {
      final AppStore store = AppStore();
      _setupPassword(store);
      store.setActingPosition(_byRole(store, CommitteeRole.anggota).id);
      expect(store.hasFinancePermission, isFalse);
      expect(
        store.unlockFinance('KalaArtha2026'),
        contains('belum diberi izin editor'),
      );
      expect(store.canEditFinance, isFalse);
    });

    test('ganti dan reset password oleh Ketua', () {
      final AppStore store = AppStore();
      _setupPassword(store);
      store.setActingPosition(_byRole(store, CommitteeRole.ketua).id);
      expect(
        store.changeFinancePassword(
          oldPassword: 'KalaArtha2026',
          newPassword: 'BaruKala2027',
          newConfirmation: 'Berbeda2027',
        ),
        contains('Konfirmasi password baru tidak sama'),
      );
      expect(
        store.resetFinancePassword(
          oldPassword: 'KalaArtha2026',
          newPassword: 'BaruKala2027',
          newConfirmation: 'BaruKala2027',
          chairConfirmed: false,
        ),
        contains('dikonfirmasi Ketua'),
      );
      expect(
        store.resetFinancePassword(
          oldPassword: 'Salah2026',
          newPassword: 'BaruKala2027',
          newConfirmation: 'BaruKala2027',
          chairConfirmed: true,
        ),
        contains('Password lama salah'),
      );
      expect(
        store.resetFinancePassword(
          oldPassword: 'KalaArtha2026',
          newPassword: 'BaruKala2027',
          newConfirmation: 'BaruKala2027',
          chairConfirmed: true,
        ),
        isNull,
      );
      store.setActingPosition(_byRole(store, CommitteeRole.bendahara).id);
      expect(store.unlockFinance('KalaArtha2026'), isNotNull);
      expect(store.unlockFinance('BaruKala2027'), isNull);
    });
  });

  group('bendahara utama dan editor', () {
    test('ketua menunjuk bendahara baru, editor lama dikosongkan', () {
      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
      _setupPassword(store);
      store.setActingPosition(_byRole(store, CommitteeRole.bendahara).id);
      expect(store.unlockFinance('KalaArtha2026'), isNull);
      final GroupMember gita = store.activeCommittee!.members.firstWhere(
        (GroupMember m) => m.profileName == 'Gita',
      );
      expect(store.setFinanceEditor(gita.id, true), isTrue);
      expect(store.financeEditors, contains(gita));

      store.lockFinanceNow();
      store.setActingPosition(_byRole(store, CommitteeRole.ketua).id);
      expect(
        store.updateGroupMember(
          memberId: gita.id,
          role: CommitteeRole.bendahara,
        ),
        isTrue,
      );
      expect(store.treasurer?.profileName, 'Gita');
      expect(store.financeEditors, isEmpty);
      final GroupMember dimas = store.activeCommittee!.members.firstWhere(
        (GroupMember m) => m.profileName == 'Dimas',
      );
      expect(dimas.role, CommitteeRole.anggota);
    });

    test('anggaran divisi dan pengajuan dana dua tahap', () {
      final AppStore store = AppStore();
      _setupPassword(store);
      store.setActingPosition(_byRole(store, CommitteeRole.bendahara).id);
      expect(store.setDivisionBudget('Acara', 20000000), isFalse);
      expect(store.unlockFinance('KalaArtha2026'), isNull);
      expect(store.setDivisionBudget('Acara', 20000000), isTrue);
      expect(store.divisionSpent('Acara'), greaterThan(0));

      final FundRequest request = store.submitFundRequest(
        division: 'Acara',
        title: 'Sewa LED',
        amount: 3000000,
      )!;
      expect(request.status, FundRequestStatus.diajukan);
      expect(store.decideFundRequest(request.id, approve: true), isFalse);
      expect(store.reviewFundRequest(request.id, approve: true), isTrue);
      expect(request.status, FundRequestStatus.diperiksaBendahara);

      store.lockFinanceNow();
      store.setActingPosition(_byRole(store, CommitteeRole.ketua).id);
      expect(store.decideFundRequest(request.id, approve: true), isTrue);
      expect(request.status, FundRequestStatus.disetujuiKetua);
    });
  });

  testWidgets('setup password, buka kunci, panel editor bendahara',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppStore store = AppStore();
    store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: store,
            builder: (BuildContext context, Widget? child) =>
                FinancePage(store: store),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Password Keuangan Grup'), findsOneWidget);
    expect(find.text('Buat Password Keuangan (Ketua)'), findsOneWidget);
    expect(find.textContaining('Bendahara Utama: Dimas'), findsOneWidget);
    expect(find.text('Pengelola Keuangan'), findsOneWidget);

    await tester.tap(find.text('Buat Password Keuangan (Ketua)'));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Ketua membuat password keuangan'), findsOneWidget);
    final Finder fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'KalaArtha2026');
    await tester.enterText(fields.at(1), 'KalaArtha2026');
    await tester.tap(find.text('Simpan Password'));
    await tester.pumpAndSettle();
    // Alert wajib: password hanya untuk Bendahara/tim keuangan.
    expect(find.text('Password untuk Tim Keuangan'), findsOneWidget);
    expect(
      find.textContaining('hanya kepada Bendahara/tim keuangan'),
      findsOneWidget,
    );
    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();
    expect(store.hasFinancePassword, isTrue);

    store.setActingPosition(_byRole(store, CommitteeRole.bendahara).id);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buka Kunci Keuangan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'KalaArtha2026');
    await tester.tap(find.widgetWithText(FilledButton, 'Buka Kunci'));
    await tester.pumpAndSettle();

    expect(store.isFinanceUnlocked, isTrue);
    expect(find.text('Kunci Sekarang'), findsOneWidget);
    expect(find.text('Pengelola Keuangan'), findsOneWidget);
  });
}
