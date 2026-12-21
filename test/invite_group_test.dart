import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/pages/committee_page.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/join_group_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('kode invite', () {
    test('format terbaca tanpa karakter ambigu', () {
      final Random random = Random(7);
      for (int i = 0; i < 100; i++) {
        final String code = generateInviteCode(random);
        expect(code,
            matches(RegExp(r'^KALA-[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{6}$')));
        expect(code.substring(5).contains(RegExp(r'[01ILO]')), isFalse);
      }
    });

    test('normalisasi toleran kapital, spasi, dan strip', () {
      expect(normalizeInviteCode('kala-7k2qx9'), 'KALA-7K2QX9');
      expect(normalizeInviteCode(' 7k2 qx9 '), 'KALA-7K2QX9');
      expect(normalizeInviteCode('KALA7K2QX9'), 'KALA-7K2QX9');
      expect(isValidInviteCode('KALA-IO01AB'), isFalse);
    });

    test('buat panitia menghasilkan kode dan anggota Ketua dari profil', () {
      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
      final Committee created = store.createCommittee(
        name: 'Panitia Festival',
        chairName: 'Alya',
      );

      expect(isValidInviteCode(created.inviteCode), isTrue);
      expect(created.members, hasLength(1));
      expect(created.members.single.profileName, 'Alya');
      expect(created.members.single.role, CommitteeRole.ketua);
      expect(store.currentMember?.profileName, 'Alya');
    });

    test('hanya Ketua yang dapat membuat kode baru', () {
      final AppStore chairStore = AppStore();
      chairStore.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
      final Committee committee = chairStore.activeCommittee!;
      final String oldCode = committee.inviteCode;
      final String? newCode = chairStore.resetInviteCode(committee.id);
      expect(newCode, isNotNull);
      expect(newCode, isNot(oldCode));
      expect(
        chairStore.joinGroupWithCode(oldCode, name: 'Sari').status,
        JoinGroupStatus.invalidCode,
      );

      final AppStore memberStore = AppStore();
      memberStore.loginLocal(name: 'Sari', role: CommitteeRole.anggota);
      expect(
        memberStore.resetInviteCode(memberStore.activeCommittee!.id),
        isNull,
      );
    });
  });

  group('gabung grup', () {
    test('kode benar memakai nama profil dan masuk sebagai Anggota', () {
      final AppStore store = AppStore();
      store.profileName = 'Sari Wulandari';
      final Committee committee = store.activeCommittee!;
      final String typed =
          committee.inviteCode.toLowerCase().replaceAll('-', ' ');

      final JoinGroupResult result = store.joinGroupWithCode(typed);

      expect(result.status, JoinGroupStatus.joined);
      expect(store.loggedIn, isTrue);
      expect(store.currentMember?.profileName, 'Sari Wulandari');
      expect(store.currentMember?.role, CommitteeRole.anggota);
      expect(store.actingRole, CommitteeRole.anggota);
      expect(
        committee.members.where(
          (GroupMember m) => m.profileName == 'Sari Wulandari',
        ),
        hasLength(1),
      );
    });

    test('kode salah dan nama kosong memberi hasil yang jelas', () {
      final AppStore store = AppStore();
      expect(
        store.joinGroupWithCode('KALA-ZZZZZZ', name: 'Sari').status,
        JoinGroupStatus.invalidCode,
      );
      expect(
        store.joinGroupWithCode(store.activeCommittee!.inviteCode).status,
        JoinGroupStatus.nameRequired,
      );
    });

    test('join dobel tidak membuat anggota ganda', () {
      final AppStore store = AppStore();
      final String code = store.activeCommittee!.inviteCode;
      expect(
        store.joinGroupWithCode(code, name: 'Sari').status,
        JoinGroupStatus.joined,
      );
      final int count = store.activeCommittee!.members.length;
      final JoinGroupResult second =
          store.joinGroupWithCode(code, name: 'Sari');
      expect(second.status, JoinGroupStatus.alreadyMember);
      expect(second.message, contains('sudah tergabung'));
      expect(store.activeCommittee!.members, hasLength(count));
    });

    test('daftar anggota terurut jabatan dan memuat nama profil', () {
      final AppStore store = AppStore();
      store.joinGroupWithCode(
        store.activeCommittee!.inviteCode,
        name: 'Sari',
      );
      final List<GroupMember> members = store.activeCommittee!.sortedMembers;
      expect(members.first.profileName, 'Alya');
      expect(members.first.role, CommitteeRole.ketua);
      expect(members.last.profileName, 'Sari');
      expect(members.last.jabatanLabel, 'Anggota');
      expect(
          store.isCurrentMember(store.activeCommittee!, members.last), isTrue);
    });
  });

  group('ubah jabatan anggota', () {
    test('Ketua menunjuk jabatan; Bendahara memilih editor keuangan', () {
      final AppStore store = AppStore();
      store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
      final GroupMember gita = store.activeCommittee!.members.firstWhere(
        (GroupMember m) => m.profileName == 'Gita',
      );

      final bool updated = store.updateGroupMember(
        memberId: gita.id,
        role: CommitteeRole.koordinator,
      );

      expect(updated, isTrue);
      expect(gita.role, CommitteeRole.koordinator);
      expect(gita.mayEditFinance, isFalse);
      expect(
        store.activeCommittee!.positionById(gita.positionId)?.role,
        CommitteeRole.koordinator,
      );
    });

    test('bukan Ketua ditolak mengubah jabatan', () {
      final AppStore store = AppStore();
      store.joinGroupWithCode(
        store.activeCommittee!.inviteCode,
        name: 'Sari',
      );
      final GroupMember alya = store.activeCommittee!.members.firstWhere(
        (GroupMember m) => m.profileName == 'Alya',
      );
      expect(
        store.updateGroupMember(
          memberId: alya.id,
          role: CommitteeRole.anggota,
        ),
        isFalse,
      );
      expect(alya.role, CommitteeRole.ketua);
    });
  });

  test('kode, anggota, dan jabatan tersimpan lokal', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppStore first = AppStore();
    await first.loadPreferences();
    first.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
    final Committee created = first.createCommittee(
      name: 'Panitia Festival',
      chairName: 'Alya',
    );
    final String code = created.inviteCode;
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final AppStore second = AppStore();
    await second.loadPreferences();
    final Committee restored = second.committees.firstWhere(
      (Committee c) => c.name == 'Panitia Festival',
    );
    expect(restored.inviteCode, code);
    expect(restored.members.single.profileName, 'Alya');
    expect(restored.members.single.role, CommitteeRole.ketua);
    expect(second.currentMember?.profileName, 'Alya');
  });

  testWidgets('halaman Panitia menampilkan kode dan daftar anggota',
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

    expect(find.text('Kode Invite Grup'), findsOneWidget);
    expect(find.text(store.activeCommittee!.inviteCode), findsOneWidget);
    expect(find.text('Salin Kode'), findsOneWidget);
    expect(find.text('Buat Kode Baru'), findsOneWidget);
    expect(find.textContaining('Anggota Grup ('), findsOneWidget);
    expect(find.text('Alya'), findsWidgets);
    expect(find.text('Anda'), findsOneWidget);
    expect(find.text('Ketua • Online'), findsOneWidget);
  });

  testWidgets('dialog Gabung Grup memakai nama profil',
      (WidgetTester tester) async {
    final AppStore store = AppStore();
    store.profileName = 'Sari Wulandari';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => FilledButton(
              onPressed: () => showJoinGroupDialog(context, store: store),
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(find.text('Sari Wulandari'), findsOneWidget);
    expect(find.text('Nama diambil dari profil Anda.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField),
      store.activeCommittee!.inviteCode.toLowerCase(),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Gabung Grup'));
    await tester.pumpAndSettle();

    expect(store.currentMember?.profileName, 'Sari Wulandari');
    expect(store.currentMember?.role, CommitteeRole.anggota);
  });

  test('tidak ada kata terlarang pada UI dan README', () {
    final RegExp forbidden = RegExp(r'\bdemo\b', caseSensitive: false);
    final List<File> files = <File>[
      ...Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart')),
      File('README.md'),
    ];
    for (final File file in files) {
      expect(
        forbidden.hasMatch(file.readAsStringSync()),
        isFalse,
        reason: '${file.path} masih memuat kata terlarang',
      );
    }
  });
}
