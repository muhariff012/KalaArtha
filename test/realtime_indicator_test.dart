import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/pages/help_page.dart';
import 'package:kalaartha/pages/notifications_settings_page.dart';
import 'package:kalaartha/services/sync_service.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/realtime_status_indicator.dart';

void main() {
  group('indikator server real-time', () {
    test('keadaan berubah jujur dari lokal sampai terhubung/menunggu', () {
      final AppStore store = AppStore(seedSample: false);
      expect(store.realtimeConnectionState, RealtimeConnectionState.local);
      expect(store.realtimeConnectionLabel, 'Mode lokal');

      store.updateIntegrationSettings(syncMode: 'realtime');
      expect(
        store.realtimeConnectionState,
        RealtimeConnectionState.notConfigured,
      );

      store.updateIntegrationSettings(
        syncUrl: 'http://192.168.1.10:8787',
        syncToken: 'token-uji-panjang-123456',
      );
      expect(
        store.realtimeConnectionState,
        RealtimeConnectionState.notChecked,
      );
      expect(store.realtimeConnectionLabel, 'Server belum dites');

      store.syncConnected = true;
      expect(
        store.realtimeConnectionState,
        RealtimeConnectionState.connected,
      );
      expect(store.realtimeConnectionLabel, 'Server terhubung');

      store.syncPending = true;
      expect(store.realtimeConnectionState, RealtimeConnectionState.pending);
      expect(store.realtimeConnectionLabel, 'Menunggu sinkron');

      // URL baru harus dites lagi; hasil hijau lama tidak boleh
      // dipakai untuk server yang berbeda.
      store.syncPending = false;
      store.updateIntegrationSettings(
        syncUrl: 'http://192.168.1.11:8787',
      );
      expect(store.syncConnected, isNull);
      expect(
        store.realtimeConnectionState,
        RealtimeConnectionState.notChecked,
      );
    });

    test('URL/token tidak valid menghasilkan indikator putus', () async {
      final AppStore store = AppStore(seedSample: false);
      store.updateIntegrationSettings(
        syncMode: 'realtime',
        syncUrl: 'http://server-publik.example:8787',
        syncToken: 'token-uji-panjang-123456',
      );
      expect(await store.testSyncConnection(), contains('HTTPS'));
      expect(store.syncConnected, isFalse);
      expect(
        store.realtimeConnectionState,
        RealtimeConnectionState.disconnected,
      );
      expect(store.realtimeConnectionLabel, 'Server tidak terhubung');
    });
  });

  testWidgets('indikator dan panduan mudah terlihat di Pengaturan Android',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final AppStore store = AppStore(seedSample: false);
    store.currentUserName = 'Raka';
    store.updateIntegrationSettings(
      syncMode: 'realtime',
      syncUrl: 'http://192.168.1.10:8787',
      syncToken: 'token-uji-panjang-123456',
    );
    store.syncConnected = true;
    store.syncLastAt = DateTime(2026, 12, 28, 9, 0);
    store.syncStatus = 'Tersinkron (revisi 3)';

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        ),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: store,
            builder: (BuildContext context, Widget? child) =>
                SettingsPage(store: store),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Cara menyambungkan server real-time'),
      320,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.byType(RealtimeStatusIndicator), findsWidgets);
    expect(find.text('Server terhubung'), findsWidgets);
    expect(find.text('Cara menyambungkan server real-time'), findsOneWidget);
    expect(
      find.textContaining('indikator menjadi hijau'),
      findsOneWidget,
    );
    expect(find.textContaining('restore Backup Acara'), findsOneWidget);
    expect(find.textContaining('Online di aplikasi hanya berarti'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bantuan menjelaskan cara sambung dan arti indikator',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HelpPage())),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Bagaimana cara menyambungkan server real-time?'),
      320,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Bagaimana cara menyambungkan server real-time?'),
      findsOneWidget,
    );
    expect(find.text('Apa arti indikator server di atas aplikasi?'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
