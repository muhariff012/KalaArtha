import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/l10n/app_strings.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/pages/finance_page.dart';
import 'package:kalaartha/pages/notifications_settings_page.dart';
import 'package:kalaartha/services/lpj_export.dart';
import 'package:kalaartha/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bahasa default Indonesia dan pilihan English tersimpan', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppStore store = AppStore();
    await store.loadPreferences();
    expect(store.language, AppLanguage.indonesian);
    expect(store.strings.destinations.first, 'Beranda');

    store.setLanguage(AppLanguage.english);
    expect(store.isEnglish, isTrue);
    expect(store.strings.destinations.first, 'Home');
    expect(store.strings.settings, 'Settings');
    expect(store.realtimeConnectionLabel, 'Local mode');

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_language'), 'en');

    final AppStore restored = AppStore();
    await restored.loadPreferences();
    expect(restored.language, AppLanguage.english);
  });

  testWidgets('Pengaturan dan LPJ mengikuti English tanpa overflow',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppStore store = AppStore(seedSample: false);
    store.createCommittee(
      name: 'Panitia Seminar',
      eventName: 'Seminar Kampus',
      eventDate: DateTime(2026, 12, 20),
      chairName: 'Raka',
      financePassword: 'KalaArtha2026',
    );
    store.setLanguage(AppLanguage.english);
    store.updateIntegrationSettings(
      syncMode: 'realtime',
      syncUrl: 'https://server.example:8787',
      syncToken: 'token-uji',
    );
    store.syncConnected = true;

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: SettingsPage(store: store))),
    );
    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Appearance & Language'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Bahasa Indonesia'), findsOneWidget);
    expect(find.text('Server connected'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('How to connect the real-time server'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('How to connect the real-time server'), findsOneWidget);
    expect(find.text('Test Connection'), findsOneWidget);
    expect(tester.takeException(), isNull);

    store.currentUserName = 'Raka';
    store.transactions
      ..clear()
      ..add(
        TransactionItem(
          id: 'en-1',
          title: 'Sponsor A',
          category: 'Sponsor',
          division: 'Dana',
          committeeId: store.activeCommittee!.id,
          amount: 5000000,
          isIncome: true,
          date: DateTime(2026, 12, 28),
          note: 'Dana dari PT ABC',
        ),
      );
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: FinancePage(store: store))),
    );
    await tester.scrollUntilVisible(
      find.text('2. Financial Report (Treasurer/Fund Division)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('Description'), findsOneWidget);
    expect(find.text('Amount (IDR)'), findsOneWidget);
    expect(find.text('Total Income'), findsOneWidget);
    expect(find.text('Remaining Balance'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final String html = String.fromCharCodes(
      buildLpjKeuanganHtml(
        committee: store.activeCommittee!,
        transactions: store.activeTransactions,
        english: true,
      ),
    );
    expect(html, contains('Financial Report (Treasurer/Fund Division)'));
    expect(html, contains('<th>Category</th>'));
  });
}
