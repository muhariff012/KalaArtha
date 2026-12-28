import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/main.dart';
import 'package:kalaartha/pages/profile_page.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/avatar.dart';
import 'package:kalaartha/widgets/logo.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('logo', () {
    testWidgets('widget logo tampil dengan label semantik', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: KalaArthaLogo(size: 64))),
      );
      expect(find.byType(KalaArthaLogo), findsOneWidget);
      expect(find.bySemanticsLabel('Logo KalaArtha'), findsOneWidget);
    });
  });

  group('onboarding', () {
    testWidgets('tampil pertama kali, selesai dengan nama + peran', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues(<String, Object>{});

      await tester.pumpWidget(
        KalaArthaApp(connectivityChecker: () async => true),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Selamat datang di KalaArtha'), findsOneWidget);
      expect(find.byType(KalaArthaLogo), findsOneWidget);

      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      expect(find.text('Struktur panitia & peran'), findsOneWidget);

      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      expect(find.text('Mulai'), findsOneWidget);
      expect(find.text('Akun Lokal'), findsOneWidget);

      // Nama wajib: Mulai tanpa nama tidak masuk aplikasi.
      await tester.tap(find.text('Mulai'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Nama wajib diisi — isi nama Anda dulu, ya.'),
          findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Alya');
      await tester.tap(find.text('Bendahara'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Mulai'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Beranda'), findsWidgets);
      expect(find.text('Alya'), findsWidgets);

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('onboarding_done'), isTrue);
      expect(prefs.getString('profile_name'), 'Alya');
      await tester.pumpWidget(const SizedBox()); // hentikan timer online
    });

    test('flag onboarding, profil, dan tema persisten dimuat', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'onboarding_done': true,
        'profile_name': 'Sari',
        'theme_mode': 'dark',
      });
      final AppStore store = AppStore();
      await store.loadPreferences();
      expect(store.prefsLoaded, isTrue);
      expect(store.showOnboarding, isFalse);
      expect(store.profileName, 'Sari');
      expect(store.themeMode, ThemeMode.dark);
      store.dispose();
    });

    test('completeOnboarding menyimpan flag dan masuk lokal', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppStore store = AppStore();
      await store.loadPreferences();
      expect(store.showOnboarding, isTrue);
      store.completeOnboarding(name: 'Bima', role: CommitteeRole.koordinator);
      expect(store.loggedIn, isTrue);
      expect(store.canEditSchedule, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('onboarding_done'), isTrue);
      store.dispose();
    });
  });

  group('profil', () {
    test('edit nama dan foto tersimpan persisten', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
      // PNG 1x1 transparan sebagai contoh foto.
      const String png1x1 =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=';
      store.updateProfile(name: 'Alya Baru', photoBase64: png1x1);
      expect(store.currentUserName, 'Alya Baru');
      expect(store.profilePhotoBase64, png1x1);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('profile_name'), 'Alya Baru');
      expect(prefs.getString('profile_photo_base64'), png1x1);

      store.updateProfile(clearPhoto: true);
      expect(store.profilePhotoBase64, isNull);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(prefs.getString('profile_photo_base64'), isNull);
      store.dispose();
    });

    testWidgets('halaman profil mengganti nama tampil', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.bendahara);

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ProfilePage(store: store))),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ProfileAvatar), findsOneWidget);
      expect(find.text('Bendahara'), findsWidgets);
      expect(find.text('Ganti Foto'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Alya Pratiwi');
      await tester.tap(find.text('Simpan Profil'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(store.currentUserName, 'Alya Pratiwi');
      store.dispose();
    });
  });

  group('status online', () {
    test('online dan offline dari pemeriksa suntikan', () async {
      final AppStore online = AppStore(
        connectivityChecker: () async => true,
      );
      expect(online.isOnline, isNull);
      await online.refreshOnlineStatus();
      expect(online.isOnline, isTrue);
      expect(online.onlineLabel, 'Online');
      expect(online.lastOnlineCheck, isNotNull);
      online.dispose();

      final AppStore offline = AppStore(
        connectivityChecker: () async => false,
      );
      await offline.refreshOnlineStatus();
      expect(offline.isOnline, isFalse);
      expect(offline.onlineLabel, 'Offline');
      offline.dispose();

      final AppStore error = AppStore(
        connectivityChecker: () async => throw Exception('jaringan putus'),
      );
      await error.refreshOnlineStatus();
      expect(error.isOnline, isFalse);
      error.dispose();
    });
  });
}
