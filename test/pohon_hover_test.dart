import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/pages/committee_page.dart';
import 'package:kalaartha/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'pohon jabatan tampil dan hover node memunculkan detail divisi',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: CommitteePage(store: store))),
      );
      await tester.pumpAndSettle();

      // Gulir ke bagian pohon struktur.
      await tester.scrollUntilVisible(
        find.text('Pohon Jabatan'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Pohon Jabatan'), findsOneWidget);
      expect(
        find.textContaining('Arahkan kursor ke jabatan/divisi'),
        findsOneWidget,
      );

      // Setiap node jabatan/divisi membawa tooltip ringkasan hover.
      final Finder nodeTooltips = find.byWidgetPredicate(
        (Widget w) =>
            w is Tooltip &&
            (w.richMessage?.toPlainText() ?? '').contains('Ketua Divisi:'),
      );
      expect(nodeTooltips, findsWidgets);

      // Arahkan kursor (hover) ke node pertama yang terlihat.
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(nodeTooltips.first));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      // Tooltip detail divisi tampil: penanggung jawab + tugas divisi.
      expect(find.textContaining('Ketua Divisi:'), findsWidgets);
      expect(find.textContaining('Tugas divisi:'), findsWidgets);
    },
  );
}
