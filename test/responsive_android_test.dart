import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loginAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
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
  await tester.enterText(find.byType(TextFormField).first, 'Raka');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('Android 390: navigasi bawah dan semua menu tanpa overflow',
      (WidgetTester tester) async {
    await _loginAt(tester, const Size(390, 844));

    expect(find.byType(NavigationBar), findsOneWidget);
    for (final String label in <String>[
      'Beranda',
      'Jadwal',
      'Tugas',
      'Keuangan',
      'Lainnya',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('Saldo Kas'), findsOneWidget);

    for (final String label in <String>['Jadwal', 'Tugas', 'Keuangan']) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: label);
    }

    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Lainnya')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Menu Lainnya'), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (final String label in <String>[
      'Tim & Metode',
      'Panitia',
      'Usulan AI',
      'Notifikasi',
      'Pengaturan',
      'Profil',
      'Bantuan',
    ]) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: label);
      await tester.tap(find.descendant(
          of: find.byType(NavigationBar), matching: find.text('Lainnya')));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: 'buka Lainnya $label');
    }

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Android 360 dan 430: Beranda serta Keuangan tanpa overflow',
      (WidgetTester tester) async {
    for (final Size size in <Size>[
      const Size(360, 800),
      const Size(430, 932),
    ]) {
      await _loginAt(tester, size);
      expect(find.text('Saldo Kas'), findsOneWidget);
      await tester.tap(find.text('Keuangan').last);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: '$size Keuangan');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });
}
