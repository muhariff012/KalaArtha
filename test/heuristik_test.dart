import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/main.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/pages/dashboard_page.dart';
import 'package:kalaartha/pages/help_page.dart';
import 'package:kalaartha/pages/schedule_tasks_page.dart';
import 'package:kalaartha/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _bigView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('perbaikan heuristik', () {
    test('formatWaktuLokal mengonversi UTC ke jam perangkat', () {
      final DateTime utc = DateTime.utc(2026, 12, 21, 5, 40, 5);
      final DateTime lokal = utc.toLocal();
      String dua(int v) => v.toString().padLeft(2, '0');
      expect(
        formatWaktuLokal(utc),
        '${dua(lokal.hour)}.${dua(lokal.minute)}.${dua(lokal.second)} '
        '${lokal.timeZoneName}',
      );
      // Hasilnya tidak lagi menampilkan jam UTC mentah bila zona
      // perangkat bukan UTC, dan selalu menyebut nama zonanya.
      expect(formatWaktuLokal(utc), contains(lokal.timeZoneName));
    });

    test('undo mengembalikan jadwal, tugas, dan transaksi', () {
      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);

      final ScheduleItem jadwal = store.schedules.first;
      final int jadwalIndex = store.schedules.indexOf(jadwal);
      expect(store.deleteSchedule(jadwal.id), isTrue);
      expect(store.schedules.contains(jadwal), isFalse);
      store.restoreSchedule(jadwal, jadwalIndex);
      expect(store.schedules[jadwalIndex], same(jadwal));

      final TaskItem tugas = store.tasks.first;
      final int tugasIndex = store.tasks.indexOf(tugas);
      expect(store.deleteTask(tugas.id), isTrue);
      store.restoreTask(tugas, tugasIndex);
      expect(store.tasks[tugasIndex], same(tugas));

      expect(
        store.setupFinancePassword(
          chairPassword: 'KalaArtha2026',
          chairConfirmation: 'KalaArtha2026',
        ),
        isNull,
      );
      store.loginLocal(name: 'Alya', role: CommitteeRole.bendahara);
      expect(store.unlockFinance('KalaArtha2026'), isNull);
      final TransactionItem trx = store.transactions.first;
      final int trxIndex = store.transactions.indexOf(trx);
      expect(store.deleteTransaction(trx.id), isTrue);
      store.restoreTransaction(trx, trxIndex);
      expect(store.transactions[trxIndex], same(trx));
      store.dispose();
    });

    testWidgets(
        'hapus tugas: konfirmasi menyebut nama, Urungkan '
        'mengembalikan', (WidgetTester tester) async {
      _bigView(tester);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.anggota);
      store.addTask(
        title: 'Tugas Uji Hapus Unik',
        teamId: store.teams.first.id,
        assignee: 'Alya',
        due: DateTime.now().add(const Duration(days: 1)),
      );
      const String judul = 'Tugas Uji Hapus Unik';

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: TasksPage(store: store))),
      );
      await tester.pump(const Duration(milliseconds: 400));

      // Beralih ke tampilan daftar agar tombol hapus terlihat.
      await tester.tap(find.text('Daftar'));
      await tester.pump(const Duration(milliseconds: 400));

      final Finder hapusIkon = find.descendant(
        of: find.ancestor(
          of: find.text(judul),
          matching: find.byType(ListTile),
        ),
        matching: find.byTooltip('Hapus tugas'),
      );
      await tester.ensureVisible(hapusIkon);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(hapusIkon);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Hapus tugas?'), findsOneWidget);
      expect(find.textContaining(judul), findsWidgets);

      // Batal: tugas tetap ada.
      await tester.tap(find.text('Batal'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(store.tasks.any((TaskItem t) => t.title == judul), isTrue);

      // Hapus: tugas hilang, lalu Urungkan mengembalikannya.
      await tester.ensureVisible(hapusIkon);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(hapusIkon);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(store.tasks.any((TaskItem t) => t.title == judul), isFalse);
      expect(find.text('Urungkan'), findsOneWidget);

      await tester.pumpAndSettle();
      await tester.tap(find.text('Urungkan'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(store.tasks.any((TaskItem t) => t.title == judul), isTrue);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('onboarding: default Anggota dan error nama terlihat',
        (WidgetTester tester) async {
      _bigView(tester);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await tester.pumpWidget(
        KalaArthaApp(connectivityChecker: () async => true),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();

      // Peran bawaan Anggota, bukan Ketua.
      final ChoiceChip anggota = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Anggota'),
      );
      final ChoiceChip ketua = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Ketua'),
      );
      expect(anggota.selected, isTrue);
      expect(ketua.selected, isFalse);

      // Mulai tanpa nama: pesan error terlihat, tetap di onboarding.
      await tester.tap(find.text('Mulai'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text('Nama wajib diisi — isi nama Anda dulu, ya.'),
        findsOneWidget,
      );
      expect(find.text('Mulai'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Beranda Anggota: tombol Jadwal Baru terkunci beralasan',
        (WidgetTester tester) async {
      _bigView(tester);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.anggota);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DashboardPage(store: store, goTo: (_) {})),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Jadwal Baru'), findsOneWidget);
      expect(find.text('Hanya Koordinator/Ketua'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('halaman Bantuan menampilkan FAQ dan glosarium',
        (WidgetTester tester) async {
      _bigView(tester);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: HelpPage())),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Bantuan'), findsWidgets);
      expect(
        find.text('Apa bedanya Panitia dan Tim & Metode?'),
        findsOneWidget,
      );
      expect(find.text('Kenapa keuangan saya terkunci?'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Glosarium Istilah'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Glosarium Istilah'), findsOneWidget);
      expect(find.text('Bendahara'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Server Real-Time'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Server Real-Time'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
