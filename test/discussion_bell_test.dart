import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/pages/discussion_page.dart';
import 'package:kalaartha/services/sync_service.dart';
import 'package:kalaartha/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('kirim pesan diskusi tersimpan dan tidak menotifikasi diri sendiri', () {
    final AppStore store = AppStore(seedSample: false);
    store.createCommittee(
      name: 'Panitia Seminar',
      eventName: 'Seminar Kampus',
      eventDate: DateTime(2026, 12, 20),
      chairName: 'Raka',
    );
    store.currentUserName = 'Raka';
    final int unreadBefore = store.unreadDiscussionNotifications;

    expect(store.addDiscussionMessage('  Halo panitia  '), isTrue);
    expect(store.addDiscussionMessage('   '), isFalse);
    expect(store.activeDiscussionMessages, hasLength(1));
    expect(store.activeDiscussionMessages.single.author, 'Raka');
    expect(store.activeDiscussionMessages.single.body, 'Halo panitia');
    expect(store.unreadDiscussionNotifications, unreadBefore);

    final Map<String, dynamic> backup =
        jsonDecode(store.exportEventBackup()!) as Map<String, dynamic>;
    expect(backup['discussions'], hasLength(1));
  });

  test('pesan diskusi dari server menjadi notifikasi lonceng', () {
    final Map<String, dynamic> local = <String, dynamic>{
      'format': 'kalaartha-backup-v1',
      'committee': <String, dynamic>{'id': 'panitia-1'},
      'discussions': <Map<String, dynamic>>[],
    };
    final Map<String, dynamic> remote = <String, dynamic>{
      'format': 'kalaartha-backup-v1',
      'committee': <String, dynamic>{'id': 'panitia-1'},
      'discussions': <Map<String, dynamic>>[
        DiscussionMessage(
          id: 'diskusi-remote-1',
          author: 'Putri',
          body: 'Daftar konsumsi final sudah siap.',
          createdAt: DateTime(2026, 12, 28, 9),
          committeeId: 'panitia-1',
        ).toJson(),
      ],
    };

    final MergeResult merged = mergeEventStates(local, remote);
    final List<dynamic> discussions =
        merged.state['discussions'] as List<dynamic>;
    expect(discussions, hasLength(1));
    expect(
      (discussions.single as Map<String, dynamic>)['author'],
      'Putri',
    );
  });

  test('data contoh punya lonceng diskusi belum dibaca dan bisa ditandai', () {
    final AppStore store = AppStore();
    expect(store.activeDiscussionMessages, hasLength(2));
    expect(store.unreadDiscussionNotifications, 1);
    expect(
      store.activeNotifications.first.kind,
      NotifKind.diskusi,
    );

    store.markDiscussionNotificationsRead();
    expect(store.unreadDiscussionNotifications, 0);
    // Notifikasi lain tidak ikut ditandai oleh lonceng diskusi.
    expect(store.unreadNotifications, greaterThan(0));
  });

  testWidgets('halaman Diskusi Android: lonceng ber-badge dan kirim pesan',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppStore store = AppStore();
    store.currentUserName = 'Raka';
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: DiscussionPage(store: store))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Diskusi'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('discussion-bell')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.notifications_active), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.textContaining('daftar finalnya'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.byKey(const ValueKey<String>('discussion-bell')),
    );
    await tester.pumpAndSettle();
    expect(store.unreadDiscussionNotifications, 0);
    expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey<String>('discussion-input')),
      'Siap, terima kasih.',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('discussion-send')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Siap, terima kasih.'), findsOneWidget);
    expect(store.activeDiscussionMessages, hasLength(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('halaman Diskusi desktop tanpa overflow',
      (WidgetTester tester) async {
    final AppStore store = AppStore();
    store.currentUserName = 'Raka';
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: DiscussionPage(store: store))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Diskusi'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_active), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
