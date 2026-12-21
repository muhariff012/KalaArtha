import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/main.dart';
import 'package:kalaartha/methods.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('formatRupiah', () {
    test('memformat ribuan dengan titik', () {
      expect(formatRupiah(0), 'Rp0');
      expect(formatRupiah(1500), 'Rp1.500');
      expect(formatRupiah(1250000), 'Rp1.250.000');
      expect(formatRupiah(-750000), '-Rp750.000');
    });
  });

  group('AppStore', () {
    test('data contoh terisi dan saldo positif', () {
      final AppStore store = AppStore();
      expect(store.teams, isNotEmpty);
      expect(store.schedules, isNotEmpty);
      expect(store.tasks, isNotEmpty);
      expect(store.balance, greaterThan(0));
      expect(store.cashflow6Months, hasLength(6));
    });

    test('menerapkan metode membuat jadwal dan tugas', () {
      final AppStore store = AppStore();
      final int schedulesBefore = store.schedules.length;
      final int tasksBefore = store.tasks.length;
      final ProjectMethod waterfall = methodById('waterfall');
      store.applyMethod(waterfall, store.teams.first.id);
      expect(
        store.schedules.length,
        schedulesBefore + waterfall.steps.length,
      );
      expect(store.tasks.length, tasksBefore + waterfall.steps.length);
      expect(store.unreadNotifications, greaterThan(0));
    });

    test('menandai tugas selesai memperbarui kemajuan', () {
      final AppStore store = AppStore(seedSample: false);
      final Team team = store.addTeam('Tim Uji');
      store.addTask(
        title: 'Tugas uji',
        teamId: team.id,
        assignee: 'Penguji',
        due: DateTime.now(),
      );
      expect(store.taskProgress, 0);
      store.setTaskStatus(store.tasks.first.id, TaskStatus.done);
      expect(store.taskProgress, 1);
    });
  });

  testWidgets('Beranda tampil dengan sidebar dan ringkasan', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'onboarding_done': true,
    });
    await tester.pumpWidget(
      KalaArthaApp(connectivityChecker: () async => true),
    );
    await tester.pump(const Duration(milliseconds: 400));
    // Aplikasi mulai dari halaman login lokal.
    await tester.enterText(find.byType(TextFormField).first, 'Alya');
    await tester.tap(find.text('Masuk ke Aplikasi'));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('KalaArtha'), findsOneWidget);
    expect(find.text('Beranda'), findsWidgets);
    expect(find.text('Saldo Kas'), findsOneWidget);
    expect(find.text('Jadwal Hari Ini'), findsOneWidget);
    expect(find.text('Tugas Paling Mendesak'), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); // hentikan timer status online
  });

  testWidgets('navigasi ke Tim & Metode menampilkan diagram Waterfall', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'onboarding_done': true,
    });
    await tester.pumpWidget(
      KalaArthaApp(connectivityChecker: () async => true),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextFormField).first, 'Alya');
    await tester.tap(find.text('Masuk ke Aplikasi'));
    await tester.pump(const Duration(milliseconds: 700));

    await tester.tap(find.text('Tim & Metode').first);
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Agile Scrum'), findsWidgets);
    expect(find.text('Waterfall'), findsWidgets);
    expect(
      find.text('Diagram Waterfall — Tahapan Menurun'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox()); // hentikan timer status online
  });
}
