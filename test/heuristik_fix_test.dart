import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/pages/ai_proposals_page.dart';
import 'package:kalaartha/pages/committee_page.dart';
import 'package:kalaartha/pages/schedule_tasks_page.dart';
import 'package:kalaartha/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Perbaikan temuan heuristik ringan: tombol unduh struktur
/// gabungan, konfirmasi Setujui Semua, ikon info node pohon,
/// dan pencarian tugas.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  void bigView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
    'tombol Unduh Struktur gabungan memunculkan pilihan format',
    (WidgetTester tester) async {
      bigView(tester);
      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: CommitteePage(store: store))),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unduh Struktur'), findsOneWidget);
      expect(find.text('Unduh Struktur Excel'), findsNothing);
      expect(find.text('Unduh Struktur PNG'), findsNothing);

      await tester.tap(find.text('Unduh Struktur'));
      await tester.pumpAndSettle();
      expect(find.text('Excel (.xlsx)'), findsOneWidget);
      expect(find.text('Gambar PNG'), findsOneWidget);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Excel (.xlsx)'), findsNothing);
    },
  );

  testWidgets('ikon info tampil pada node pohon struktur',
      (WidgetTester tester) async {
    bigView(tester);
    final AppStore store = AppStore();
    store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: CommitteePage(store: store))),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Pohon Jabatan'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.info_outline), findsWidgets);
    expect(
      find.bySemanticsLabel(RegExp(r'Lihat detail')),
      findsWidgets,
    );
  });

  testWidgets(
    'Setujui Semua meminta konfirmasi ringkasan; Batal tidak mengubah apa pun',
    (WidgetTester tester) async {
      bigView(tester);
      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
      expect(store.pendingAiProposals.length, 3);
      final int tasksBefore = store.tasks.length;
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: AiProposalsPage(store: store))),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Setujui Semua (3)'));
      await tester.pumpAndSettle();
      expect(find.text('Setujui semua usulan AI?'), findsOneWidget);
      expect(
        find.textContaining('3 draft akan disetujui'),
        findsOneWidget,
      );
      expect(find.text('• Divisi Acara: 2 draft'), findsOneWidget);
      // Belum ada yang disetujui sebelum konfirmasi.
      expect(store.pendingAiProposals.length, 3);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(store.pendingAiProposals.length, 3);
      expect(store.tasks.length, tasksBefore);

      // Konfirmasi menyetujui semuanya.
      await tester.tap(find.text('Setujui Semua (3)'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Setujui Semua (3)'),
        ),
      );
      await tester.pumpAndSettle();
      expect(store.pendingAiProposals, isEmpty);
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets('pencarian tugas memfilter Kanban dan bisa dibersihkan',
      (WidgetTester tester) async {
    bigView(tester);
    final AppStore store = AppStore();
    store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
    final String title = store.tasks.first.title;
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: TasksPage(store: store))),
    );
    await tester.pumpAndSettle();
    expect(find.text(title), findsWidgets);

    await tester.enterText(find.byType(TextField), 'zzzqqq-tidak-ada');
    await tester.pumpAndSettle();
    expect(find.text(title), findsNothing);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();
    expect(find.text(title), findsWidgets);
  });
}
