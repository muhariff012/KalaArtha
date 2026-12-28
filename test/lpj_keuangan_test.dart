import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/pages/finance_page.dart';
import 'package:kalaartha/services/excel_export.dart';
import 'package:kalaartha/services/lpj_export.dart';
import 'package:kalaartha/services/lpj_keuangan.dart';
import 'package:kalaartha/state.dart';

List<TransactionItem> _contohGambar({String committeeId = 'panitia-1'}) {
  TransactionItem trx(
    String id,
    String title,
    int amount,
    bool isIncome,
    int day,
    String note,
  ) {
    return TransactionItem(
      id: id,
      title: title,
      category: isIncome ? 'Sponsor/Donasi' : 'Operasional',
      amount: amount,
      isIncome: isIncome,
      date: DateTime(2026, 12, day),
      committeeId: committeeId,
      division: isIncome ? 'Dana' : 'Bendahara',
      note: note,
    );
  }

  return <TransactionItem>[
    trx('1', 'Sponsor A', 5000000, true, 1, 'Dana dari PT ABC'),
    trx('2', 'Uang Pendaftaran', 2000000, true, 2, 'Dari peserta seminar'),
    trx('3', 'Donasi', 1000000, true, 3, 'Sumbangan umum'),
    trx('4', 'Sewa Tempat', 2000000, false, 4, 'Gedung aula kampus'),
    trx('5', 'Konsumsi', 1500000, false, 5, 'Snack & makan siang peserta'),
    trx('6', 'Perlengkapan Dekorasi', 500000, false, 6,
        'Spanduk, panggung, kursi'),
    trx('7', 'Dokumentasi', 300000, false, 7, 'Fotografer freelance'),
  ];
}

AppStore _storeContoh() {
  final AppStore store = AppStore(seedSample: false);
  store.createCommittee(
    name: 'Panitia Seminar',
    eventName: 'Seminar Kampus',
    eventDate: DateTime(2026, 12, 20),
    chairName: 'Raka',
    financePassword: 'KalaArtha2026',
  );
  final Committee committee = store.activeCommittee!;
  committee.remainingFundDecision = 'Disimpan untuk kas organisasi';
  store.transactions.addAll(_contohGambar(committeeId: committee.id));
  return store;
}

void main() {
  group('LPJ Keuangan Bendahara/Divisi Dana', () {
    test('urutan tabel dan total sama dengan sistematika contoh', () {
      final List<LpjKeuanganRow> rows = buildLpjKeuanganRows(
        _contohGambar().reversed.toList(),
        remainingFundNote: 'Disimpan untuk kas organisasi',
      );

      expect(
        rows.map((LpjKeuanganRow row) => row.kategori).toList(),
        <String>[
          'Pemasukan',
          '',
          '',
          'Total Masuk',
          'Pengeluaran',
          '',
          '',
          '',
          'Total Keluar',
          'Sisa Saldo',
        ],
      );
      expect(rows[0].uraian, 'Sponsor A');
      expect(rows[0].jumlah, 5000000);
      expect(rows[0].keterangan, 'Dana dari PT ABC');
      expect(rows[3].jumlah, 8000000);
      expect(rows[8].jumlah, 4300000);
      expect(rows[9].jumlah, 3700000);
      expect(rows[9].keterangan, 'Disimpan untuk kas organisasi');
    });

    test('kosong dan defisit tetap jelas, bukan hilang', () {
      final List<LpjKeuanganRow> empty =
          buildLpjKeuanganRows(const <TransactionItem>[]);
      expect(
          empty.map((LpjKeuanganRow row) => row.uraian),
          containsAll(<String>[
            'Belum ada pemasukan',
            'Belum ada pengeluaran',
          ]));
      expect(empty.last.jumlah, 0);

      final List<LpjKeuanganRow> deficit = buildLpjKeuanganRows(
        <TransactionItem>[
          TransactionItem(
            id: 'x',
            title: 'Sewa tempat',
            category: 'Sewa Tempat/Peralatan',
            amount: 100000,
            isIncome: false,
            date: DateTime(2026, 12, 1),
            division: 'Perlengkapan',
          ),
        ],
      );
      expect(deficit.last.jumlah, -100000);
      expect(deficit.last.keterangan, contains('defisit'));
      expect(
        deficit
            .firstWhere(
              (LpjKeuanganRow row) =>
                  row.kind == LpjKeuanganRowKind.pengeluaran,
            )
            .keterangan,
        'Sewa Tempat/Peralatan • Perlengkapan',
      );
    });

    test('HTML khusus keuangan, LPJ lengkap, dan Excel memakai tabel sama', () {
      final AppStore store = _storeContoh();
      final Committee committee = store.activeCommittee!;
      final String financeOnly = utf8.decode(
        buildLpjKeuanganHtml(
          committee: committee,
          transactions: store.activeTransactions,
        ),
      );
      for (final String expected in <String>[
        '2. LPJ Keuangan (Bendahara/Divisi Dana)',
        '<th>Kategori</th><th>Uraian</th>',
        'Jumlah (Rp)',
        'Sponsor A',
        '5.000.000',
        'Total Masuk',
        '8.000.000',
        'Total Keluar',
        '4.300.000',
        'Sisa Saldo',
        '3.700.000',
        'Disimpan untuk kas organisasi',
      ]) {
        expect(financeOnly, contains(expected), reason: expected);
      }
      expect(financeOnly, isNot(contains('Narasi Kegiatan')));

      final String full = utf8.decode(
        buildLpjHtml(
          committee: committee,
          transactions: store.activeTransactions,
          tasks: store.activeTasks,
          schedules: store.activeSchedules,
        ),
      );
      expect(full, contains('LPJ Keuangan (Bendahara/Divisi Dana)'));
      expect(full, contains('Total Masuk'));
      expect(full, contains('8.000.000'));

      final String workbook = utf8.decode(
        buildFinanceWorkbook(
          committee: committee,
          transactions: store.activeTransactions,
          fundRequests: committee.fundRequests,
        ),
        allowMalformed: true,
      );
      expect(workbook, contains('LPJ Keuangan'));
      expect(workbook, contains('Sponsor A'));
      expect(workbook, contains('8000000'));
      expect(workbook, contains('3700000'));
    });
  });

  testWidgets('tabel LPJ terbaca di Android 360/390 dan desktop',
      (WidgetTester tester) async {
    for (final Size size in <Size>[
      const Size(360, 800),
      const Size(390, 844),
      const Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final AppStore store = _storeContoh();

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
                  FinancePage(store: store),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('2. LPJ Keuangan (Bendahara/Divisi Dana)'),
        320,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      for (final String label in <String>[
        'Kategori',
        'Uraian',
        'Jumlah (Rp)',
        'Keterangan',
        'Pemasukan',
        'Sponsor A',
        '5.000.000',
        'Total Masuk',
        '8.000.000',
        'Pengeluaran',
        'Total Keluar',
        '4.300.000',
        'Sisa Saldo',
        '3.700.000',
        'Disimpan untuk kas organisasi',
        'Unduh LPJ Keuangan',
      ]) {
        expect(find.text(label), findsWidgets, reason: '$size $label');
      }
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });
}
