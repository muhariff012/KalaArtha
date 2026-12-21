import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/main.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/services/ai_team_service.dart';
import 'package:kalaartha/services/reminder_service.dart';
import 'package:kalaartha/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Position _byRole(AppStore store, CommitteeRole role) =>
    store.activeCommittee!.positions.firstWhere(
      (Position p) => p.role == role,
    );

void main() {
  group('aturan akses keuangan', () {
    test('bendahara pemilik utama, editor pilihannya, password wajib', () {
      final AppStore store = AppStore();
      final int before = store.transactions.length;

      // Ketua menunjuk Bendahara, tetapi Ketua sendiri tidak bisa edit.
      store.setActingPosition(_byRole(store, CommitteeRole.ketua).id);
      expect(
        store.setupFinancePassword(
          chairPassword: 'KalaArtha2026',
          chairConfirmation: 'KalaArtha2026',
        ),
        isNull,
      );
      expect(store.hasFinancePermission, isFalse);
      expect(store.canEditFinance, isFalse);
      expect(
        store.addTransaction(
          title: 'Uji',
          category: 'Lainnya',
          amount: 1000,
          isIncome: true,
        ),
        isFalse,
      );
      expect(store.transactions.length, before);

      // Bendahara tanpa unlock tetap ditolak.
      store.setActingPosition(_byRole(store, CommitteeRole.bendahara).id);
      expect(store.hasFinancePermission, isTrue);
      expect(store.canEditFinance, isFalse);
      expect(store.unlockFinance('KalaArtha2026'), isNull);
      expect(store.canEditFinance, isTrue);
      expect(
        store.addTransaction(
          title: 'Sponsor masuk',
          category: 'Pendapatan',
          amount: 500000,
          isIncome: true,
        ),
        isTrue,
      );
      final TransactionItem added = store.transactions.first;
      expect(
        store.updateTransaction(
          id: added.id,
          title: 'Sponsor masuk (revisi)',
          category: 'Pendapatan',
          amount: 600000,
          isIncome: true,
        ),
        isTrue,
      );
      expect(store.deleteTransaction(added.id), isTrue);

      // Anggota biasa tidak bisa, sampai Bendahara memilihnya editor.
      final Position anggota = _byRole(store, CommitteeRole.anggota);
      expect(store.setFinanceAccess(anggota.id, true), isTrue);
      store.lockFinanceNow();
      store.setActingPosition(anggota.id);
      expect(store.hasFinancePermission, isTrue);
      expect(store.canEditFinance, isFalse);
      expect(store.unlockFinance('KalaArtha2026'), isNull);
      expect(store.canEditFinance, isTrue);

      // Ketua tidak dapat mencabut/memilih editor; hanya Bendahara.
      store.setActingPosition(_byRole(store, CommitteeRole.ketua).id);
      expect(store.setFinanceAccess(anggota.id, false), isFalse);
      store.setActingPosition(_byRole(store, CommitteeRole.bendahara).id);
      expect(store.unlockFinance('KalaArtha2026'), isNull);
      expect(store.setFinanceAccess(anggota.id, false), isTrue);
      store.lockFinanceNow();
      store.setActingPosition(anggota.id);
      expect(store.hasFinancePermission, isFalse);
      expect(store.unlockFinance('KalaArtha2026'), isNotNull);
    });
  });

  group('aturan akses jadwal', () {
    test('hanya koordinator atau ketua yang bisa mengubah jadwal', () {
      final AppStore store = AppStore();
      final String teamId = store.teams.first.id;
      final int before = store.schedules.length;

      for (final CommitteeRole role in <CommitteeRole>[
        CommitteeRole.bendahara,
        CommitteeRole.sekretaris,
        CommitteeRole.anggota,
        CommitteeRole.wakilKetua,
      ]) {
        store.setActingPosition(_byRole(store, role).id);
        expect(store.canEditSchedule, isFalse, reason: role.label);
        expect(
          store.addSchedule(
            title: 'Jadwal uji',
            teamId: teamId,
            date: DateTime.now(),
          ),
          isFalse,
        );
      }
      expect(store.schedules.length, before);

      store.setActingPosition(_byRole(store, CommitteeRole.koordinator).id);
      expect(store.canEditSchedule, isTrue);
      expect(
        store.addSchedule(
          title: 'Rapat bidang',
          teamId: teamId,
          date: DateTime.now(),
        ),
        isTrue,
      );
      expect(store.schedules.length, before + 1);
      expect(store.deleteSchedule(store.schedules.last.id), isTrue);

      store.setActingPosition(_byRole(store, CommitteeRole.ketua).id);
      expect(store.canEditSchedule, isTrue);
    });
  });

  group('struktur panitia', () {
    test('pohon contoh: ketua akar, koordinator di bawah wakil', () {
      final AppStore store = AppStore();
      final Committee committee = store.activeCommittee!;
      final List<({Position position, int depth})> tree =
          committee.flattenedTree();
      expect(tree.first.position.role, CommitteeRole.ketua);
      expect(tree.first.depth, 0);
      final Position koordinator = _byRole(store, CommitteeRole.koordinator);
      final Position wakil = _byRole(store, CommitteeRole.wakilKetua);
      expect(koordinator.parentId, wakil.id);
      // Semua jabatan muncul tepat satu kali di pohon.
      expect(tree.length, committee.positions.length);
    });

    test('buat panitia baru: struktur awal otomatis, pembuat jadi ketua', () {
      final AppStore store = AppStore();
      final Committee created = store.createCommittee(
        name: 'Panitia Lomba',
        eventName: 'Lomba Antar Kelas',
        chairName: 'Sari',
      );
      expect(store.activeCommittee!.id, created.id);
      expect(created.chair!.personName, 'Sari');
      expect(store.actingRole, CommitteeRole.ketua);
      expect(
        created.positions.any(
          (Position p) => p.role == CommitteeRole.bendahara,
        ),
        isTrue,
      );
      // Tambah, ganti nama, hapus jabatan.
      final Position? added = store.addPosition(
        title: 'Koordinator Keamanan',
        personName: 'Rudi',
        role: CommitteeRole.koordinator,
        division: 'Keamanan',
        parentId: created.chair!.id,
      );
      expect(added, isNotNull);
      store.renamePositionPerson(added!.id, 'Rudi Hartono');
      expect(created.positionById(added.id)!.personName, 'Rudi Hartono');
      expect(store.deletePosition(created.chair!.id), isFalse);
      expect(store.deletePosition(added.id), isTrue);
    });

    test('pembagian tugas terlihat per jabatan', () {
      final AppStore store = AppStore();
      final Position ketua = _byRole(store, CommitteeRole.ketua);
      // Tugas contoh berpenanggung jawab nama ketua contoh.
      expect(store.tasksForPosition(ketua), isNotEmpty);
    });
  });

  group('generator AI lokal', () {
    test('menghasilkan struktur, tugas, dan jadwal yang konsisten', () {
      final AiTeamService service = AiTeamService(apiKey: '');
      final AiPlan plan = service.generateLocal(
        AiRequest(
          eventName: 'Seminar Teknologi',
          eventType: 'Seminar / Workshop',
          memberCount: 20,
          eventDate: DateTime(2027, 1, 20),
        ),
      );
      expect(plan.source, 'Generator lokal');
      expect(plan.positions.length, 20);
      expect(
        plan.positions
            .where((AiPosition p) => p.role == CommitteeRole.ketua)
            .length,
        1,
      );
      expect(
        plan.positions.any(
          (AiPosition p) => p.role == CommitteeRole.bendahara,
        ),
        isTrue,
      );
      final Set<String> titles =
          plan.positions.map((AiPosition p) => p.title).toSet();
      for (final AiTask task in plan.tasks) {
        expect(titles.contains(task.positionTitle), isTrue, reason: task.title);
      }
      expect(plan.schedules, isNotEmpty);
      expect(
        plan.schedules.any((AiSchedule s) => s.offsetDays == 0),
        isTrue,
      );
    });

    test('rencana lokal menjadi panitia + usulan AI menunggu persetujuan', () {
      final AppStore store = AppStore();
      final int tasksBefore = store.tasks.length;
      final int schedulesBefore = store.schedules.length;
      final AiPlan plan = AiTeamService(apiKey: '').generateLocal(
        AiRequest(
          eventName: 'Festival Kampus',
          eventType: 'Festival / Konser',
          memberCount: 15,
          eventDate: DateTime.now().add(const Duration(days: 30)),
        ),
      );
      final Committee committee = store.applyAiPlan(
        plan,
        eventDate: DateTime.now().add(const Duration(days: 30)),
      );
      expect(store.activeCommittee!.id, committee.id);
      // Hasil AI adalah draft: belum menjadi tugas/jadwal resmi.
      expect(store.tasks.length, tasksBefore);
      expect(store.schedules.length, schedulesBefore);
      final List<AiProposal> drafts = store.pendingAiProposals
          .where((AiProposal p) => p.committeeId == committee.id)
          .toList();
      expect(drafts.length, plan.tasks.length + plan.schedules.length);
      expect(drafts.any((AiProposal p) => p.positionId != null), isTrue);
      // Sesudah disetujui Ketua, barulah resmi.
      for (final AiProposal draft in drafts) {
        expect(store.approveAiProposal(draft.id), isNull);
      }
      expect(store.tasks.length, tasksBefore + plan.tasks.length);
      expect(store.schedules.length, schedulesBefore + plan.schedules.length);
    });

    test('parsing JSON AI defensif dengan fallback null', () {
      final AiRequest request = AiRequest(
        eventName: 'Acara Uji',
        eventType: 'Acara Umum',
        memberCount: 10,
        eventDate: DateTime(2027, 2, 1),
      );
      expect(AiTeamService.parsePlanJson('bukan json', request), isNull);
      expect(
        AiTeamService.parsePlanJson('{"positions":[]}', request),
        isNull,
      );
      final String valid = jsonEncode(<String, Object?>{
        'committeeName': 'Panitia Acara Uji',
        'positions': <Map<String, Object?>>[
          <String, Object?>{
            'title': 'Ketua',
            'role': 'ketua',
            'parentTitle': null,
          },
          <String, Object?>{
            'title': 'Sekretaris',
            'role': 'sekretaris',
            'parentTitle': 'Ketua',
          },
          <String, Object?>{
            'title': 'Bendahara',
            'role': 'bendahara',
            'parentTitle': 'Ketua',
          },
          <String, Object?>{
            'title': 'Koordinator Acara',
            'role': 'koordinator',
            'division': 'Acara',
            'parentTitle': 'Ketua',
          },
        ],
        'tasks': <Map<String, Object?>>[
          <String, Object?>{
            'title': 'Susun rundown',
            'positionTitle': 'Koordinator Acara',
            'dueOffsetDays': -7,
            'priority': 'tinggi',
          },
          <String, Object?>{
            'title': 'Tugas yatim dibuang',
            'positionTitle': 'Tidak Ada',
            'dueOffsetDays': -1,
          },
        ],
        'schedules': <Map<String, Object?>>[
          <String, Object?>{
            'title': 'Hari-H',
            'offsetDays': 0,
            'startHour': 8,
            'durationHours': 4,
          },
        ],
      });
      final AiPlan? plan =
          AiTeamService.parsePlanJson('```json\n$valid\n```', request);
      expect(plan, isNotNull);
      expect(plan!.source, 'AI');
      expect(plan.tasks.length, 1);
      expect(plan.schedules.single.startHour, 8);
    });
  });

  group('pengingat Telegram/Discord', () {
    test('payload Discord dan Telegram benar', () {
      final Map<String, Object?> discord =
          ReminderService.discordPayload('Halo panitia');
      expect(discord['content'], 'Halo panitia');
      expect(discord['username'], 'KalaArtha');

      final Map<String, Object?> telegram = ReminderService.telegramPayload(
        chatId: '-100123',
        message: 'Pengingat rapat',
      );
      expect(telegram['chat_id'], '-100123');
      expect(telegram['text'], 'Pengingat rapat');
      expect(
        ReminderService.telegramUri('TOKEN').toString(),
        'https://api.telegram.org/botTOKEN/sendMessage',
      );
    });

    test('pengiriman memakai post suntikan tanpa jaringan', () async {
      final List<({Uri url, String body})> calls = <({Uri url, String body})>[];
      final ReminderService service = ReminderService(
        post: (Uri url, Map<String, String> headers, String body) async {
          calls.add((url: url, body: body));
          return 200;
        },
      );
      final ReminderConfig config = ReminderConfig()
        ..discordEnabled = true
        ..discordWebhookUrl = 'https://discord.example/webhook'
        ..telegramEnabled = true
        ..telegramBotToken = 'token-uji'
        ..telegramChatId = '12345';
      final List<String> sent = await service.sendToAll(config, 'Halo');
      expect(sent, <String>['Discord', 'Telegram']);
      expect(calls.length, 2);
      expect(jsonDecode(calls[0].body)['content'], 'Halo');
      expect(jsonDecode(calls[1].body)['chat_id'], '12345');
      // Kanal nonaktif tidak dikirim.
      final ReminderConfig off = ReminderConfig();
      expect(await service.sendToAll(off, 'Halo'), isEmpty);
    });

    test('pesan jatuh tempo tersusun dari baris pengingat', () {
      final String message = ReminderService.buildDueMessage(
        committeeName: 'Panitia Seminar',
        lines: <String>['Jadwal hari ini 09.00: Rapat'],
      );
      expect(message, contains('Panitia Seminar'));
      expect(message, contains('Rapat'));
    });
  });

  group('login lokal', () {
    test('peran terpilih menentukan akses', () {
      final AppStore store = AppStore();
      store.loginLocal(name: 'Sari', role: CommitteeRole.bendahara);
      expect(store.loggedIn, isTrue);
      expect(store.localMode, isTrue);
      expect(store.hasFinancePermission, isTrue);
      expect(store.canEditFinance, isFalse);
      expect(store.canEditSchedule, isFalse);
      store.logout();
      expect(store.loggedIn, isFalse);
    });

    testWidgets('aplikasi mulai dari halaman login lokal', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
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
      expect(find.text('Mode Lokal (data di perangkat Anda)'), findsOneWidget);
      expect(find.text('Masuk ke Aplikasi'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'Alya');
      await tester.tap(find.text('Masuk ke Aplikasi'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Beranda'), findsWidgets);
      expect(find.text('Panitia'), findsOneWidget);
      await tester.pumpWidget(const SizedBox()); // hentikan timer online
    });
  });
}
