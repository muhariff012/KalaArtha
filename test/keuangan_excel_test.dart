import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/services/excel_export.dart';
import 'package:kalaartha/state.dart';

void main() {
  test('password dibuat Ketua saat buat project, bendahara membuka', () {
    final AppStore store = AppStore();
    store.loginLocal(name: 'Alya', role: CommitteeRole.ketua);
    final Committee created = store.createCommittee(
      name: 'Panitia Uji',
      eventName: 'Acara Uji',
      chairName: 'Alya',
      financePassword: 'KalaArtha2026',
    );
    expect(created.hasFinancePassword, isTrue);
    expect(jsonEncode(created.toJson()), isNot(contains('KalaArtha2026')));

    // Bukan bendahara/editor: Ketua sendiri tidak otomatis bisa edit.
    expect(store.hasFinancePermission, isFalse);
    expect(store.unlockFinance('KalaArtha2026'), isNotNull);

    // Ketua menunjuk Bendahara dari anggota, lalu Bendahara membuka
    // keuangan dengan password dari Ketua.
    final GroupMember joined = GroupMember(
      id: 'dimas-uji',
      profileName: 'Dimas',
      role: CommitteeRole.anggota,
    );
    created.members.add(joined);
    store.setActingPosition(created.chair!.id);
    expect(
      store.updateGroupMember(
        memberId: joined.id,
        role: CommitteeRole.bendahara,
      ),
      isTrue,
    );
    final Position bendaharaPosition = created.positions.firstWhere(
      (Position p) => p.role == CommitteeRole.bendahara,
    );
    store.setActingPosition(bendaharaPosition.id);
    expect(store.unlockFinance('KalaArtha2026'), isNull);
    expect(store.canEditFinance, isTrue);
  });

  test('ekspor Excel keuangan .xlsx valid dengan 4 sheet', () {
    final AppStore store = AppStore();
    final Committee committee = store.activeCommittee!;
    final Uint8List bytes = buildFinanceWorkbook(
      committee: committee,
      transactions: store.transactions,
      fundRequests: committee.fundRequests,
    );
    // Tanda tangan ZIP dan nama sheet di dalam paket OOXML.
    expect(bytes.sublist(0, 2), <int>[0x50, 0x4B]); // PK
    final String text = latin1.decode(bytes);
    for (final String sheet in <String>[
      'Ringkasan',
      'Transaksi',
      'Anggaran Divisi',
      'Pengajuan Dana',
      'xl/workbook.xml',
      'xl/worksheets/sheet1.xml',
      'xl/worksheets/sheet4.xml',
    ]) {
      expect(text, contains(sheet));
    }
    expect(
      financeExcelFileName(committee, DateTime(2026, 12, 21)),
      startsWith('Keuangan-'),
    );
    expect(
      financeExcelFileName(committee, DateTime(2026, 12, 21)),
      endsWith('-2026-12-21.xlsx'),
    );
  });

  test('ekspor struktur Excel valid tanpa data keuangan', () {
    final AppStore store = AppStore();
    final Committee committee = store.activeCommittee!;
    final Uint8List bytes = buildStructureWorkbook(
      committee: committee,
      tasks: store.tasks,
    );
    expect(bytes.sublist(0, 2), <int>[0x50, 0x4B]);
    final String text = latin1.decode(bytes);
    expect(text, contains('Struktur Organisasi'));
    expect(text, contains('Ketua Divisi'));
    expect(text, isNot(contains('financePassword')));
    expect(text, isNot(contains('Saldo')));
  });
}
