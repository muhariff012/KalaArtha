import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/pages/ai_proposals_page.dart';
import 'package:kalaartha/pages/committee_page.dart';
import 'package:kalaartha/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _tinyPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=';

Position _byTitle(AppStore store, String title) =>
    store.activeCommittee!.positions.firstWhere((p) => p.title == title);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('usulan AI belum resmi sebelum disetujui Ketua/Koordinator', () {
    final AppStore store = AppStore();
    store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
    final int tasksBefore = store.tasks.length;
    final AiProposal acara = store.pendingAiProposals
        .firstWhere((p) => p.division == 'Acara' && p.isTask);
    final AiProposal perlengkapan = store.pendingAiProposals
        .firstWhere((p) => p.division == 'Perlengkapan');
    expect(store.tasks.any((t) => t.title == acara.title), isFalse);

    // Anggota biasa tidak bisa menyetujui.
    store.setActingPosition(_byTitle(store, 'Anggota Acara').id);
    expect(store.approveAiProposal(acara.id), isNotNull);
    expect(acara.isPending, isTrue);

    // Ketua Divisi Acara hanya menggeser draft divisinya.
    store.setActingPosition(_byTitle(store, 'Koordinator Acara').id);
    expect(
      store.reassignAiProposal(acara.id, assignee: 'Gita'),
      isNull,
    );
    expect(acara.assignee, 'Gita');
    expect(
      store.reassignAiProposal(perlengkapan.id, assignee: 'Gita'),
      isNotNull,
    );

    // Ketua menyetujui satu, menolak satu: hanya yang disetujui resmi.
    store.setActingPosition(_byTitle(store, 'Ketua').id);
    expect(store.approveAiProposal(acara.id), isNull);
    expect(store.tasks.length, tasksBefore + 1);
    expect(store.tasks.last.title, acara.title);
    expect(acara.decidedBy, isNotNull);
    expect(store.rejectAiProposal(perlengkapan.id), isNull);
    expect(
      store.tasks.any((t) => t.title == perlengkapan.title),
      isFalse,
    );
    expect(perlengkapan.status, AiProposalStatus.ditolak);
  });

  test('pohon otomatis dari akun, alert ketua divisi, dan pindah divisi', () {
    final AppStore store = AppStore();
    store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
    final Committee committee = store.activeCommittee!;

    // Divisi Humas punya anggota Intan tetapi belum ada ketuanya.
    expect(store.divisionsWithoutHead(committee), contains('Humas'));

    // Akun baru join diberi divisi -> node muncul di cabang benar.
    final GroupMember joko = GroupMember(
      id: 'anggota-joko',
      profileName: 'Joko',
      role: CommitteeRole.anggota,
      division: 'Acara',
    );
    committee.members.add(joko);
    store.rebuildTreeFromMembers(committee);
    final Position jokoNode = committee.positionById(joko.positionId)!;
    expect(jokoNode.parentId, _byTitle(store, 'Koordinator Acara').id);
    expect(jokoNode.division, 'Acara');

    // Anggota tanpa divisi tetap punya node di bawah Ketua.
    final GroupMember sari = GroupMember(
      id: 'anggota-sari',
      profileName: 'Sari',
      role: CommitteeRole.anggota,
    );
    committee.members.add(sari);
    store.rebuildTreeFromMembers(committee);
    expect(
      committee.positionById(sari.positionId)!.parentId,
      _byTitle(store, 'Ketua').id,
    );

    // Pindah divisi memindahkan node ke bawah ketua divisi baru.
    final GroupMember gita =
        committee.members.firstWhere((m) => m.profileName == 'Gita');
    expect(
      store.updateGroupMember(
        memberId: gita.id,
        role: CommitteeRole.anggota,
        division: 'Perlengkapan',
      ),
      isTrue,
    );
    expect(
      committee.positionById(gita.positionId)!.parentId,
      _byTitle(store, 'Koordinator Perlengkapan').id,
    );

    // Menunjuk ketua divisi menghilangkan alert.
    final GroupMember intan =
        committee.members.firstWhere((m) => m.profileName == 'Intan');
    expect(
      store.appointDivisionHead(memberId: intan.id, division: 'Humas'),
      isTrue,
    );
    expect(store.divisionsWithoutHead(committee), isNot(contains('Humas')));
    expect(intan.role, CommitteeRole.koordinator);
  });

  testWidgets(
    'node dan hover memakai foto profil ketua divisi, tanpa upload foto divisi, alert tampil',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
      // Eka mengganti foto lewat profilnya sendiri.
      store.setActingPosition(_byTitle(store, 'Koordinator Acara').id);
      store.updateProfile(name: 'Eka', photoBase64: _tinyPng);
      store.setActingPosition(_byTitle(store, 'Ketua').id);

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: CommitteePage(store: store))),
      );
      await tester.pumpAndSettle();

      // Banner alert divisi Humas belum ada ketua.
      await tester.scrollUntilVisible(
        find.text('Alert: belum ada ketua divisi'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Alert: belum ada ketua divisi'), findsOneWidget);
      expect(find.textContaining('Humas'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('Pohon Jabatan'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Tidak ada jalur upload foto divisi.
      expect(find.textContaining('Upload Foto Divisi'), findsNothing);
      // Foto profil Eka tampil pada node Koordinator Acara.
      expect(find.bySemanticsLabel('Foto profil Eka'), findsWidgets);

      // Hover node divisi memuat nama ketua divisi dari profil.
      final Finder nodeTooltips = find.byWidgetPredicate(
        (Widget w) =>
            w is Tooltip &&
            (w.richMessage?.toPlainText() ?? '').contains('Ketua Divisi: Eka'),
      );
      expect(nodeTooltips, findsWidgets);
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(nodeTooltips.first));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ketua Divisi: Eka'), findsWidgets);
    },
  );

  testWidgets('halaman Usulan AI menampilkan draft per divisi',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final AppStore store = AppStore();
    store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: AiProposalsPage(store: store))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Usulan AI'), findsWidgets);
    expect(find.textContaining('Menunggu persetujuan'), findsWidgets);
    expect(find.textContaining('Ketua Divisi Acara: Eka'), findsWidgets);
    expect(find.text('Setujui Semua (3)'), findsOneWidget);
  });
}
