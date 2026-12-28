import 'dart:convert';
import 'dart:typed_data';

import '../committee.dart';
import '../format.dart';
import '../models.dart';
import '../state.dart' show FinanceAuditEntry;
import 'lpj_keuangan.dart';

/// Satu sheet Excel: baris pertama dianggap header.
class ExcelSheet {
  const ExcelSheet({required this.name, required this.rows});

  final String name;
  final List<List<Object?>> rows;
}

String _xmlEscape(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _columnName(int index) {
  String name = '';
  int value = index + 1;
  while (value > 0) {
    final int remainder = (value - 1) % 26;
    name = String.fromCharCode(65 + remainder) + name;
    value = (value - 1) ~/ 26;
  }
  return name;
}

int _crc32(List<int> bytes) {
  int crc = 0xFFFFFFFF;
  for (final int byte in bytes) {
    crc ^= byte;
    for (int i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

/// ZIP tanpa kompresi (stored) — cukup untuk berkas .xlsx kecil dan
/// tidak membutuhkan package tambahan.
Uint8List _zipStored(Map<String, List<int>> files) {
  final BytesBuilder out = BytesBuilder();
  final List<List<int>> central = <List<int>>[];
  files.forEach((String name, List<int> data) {
    final List<int> nameBytes = utf8.encode(name);
    final int crc = _crc32(data);
    final int offset = out.length;
    final ByteData local = ByteData(30)
      ..setUint32(0, 0x04034b50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(6, 0x0800, Endian.little) // nama UTF-8
      ..setUint16(8, 0, Endian.little) // stored
      ..setUint32(14, crc, Endian.little)
      ..setUint32(18, data.length, Endian.little)
      ..setUint32(22, data.length, Endian.little)
      ..setUint16(26, nameBytes.length, Endian.little);
    out.add(local.buffer.asUint8List());
    out.add(nameBytes);
    out.add(data);

    final ByteData entry = ByteData(46)
      ..setUint32(0, 0x02014b50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(6, 20, Endian.little)
      ..setUint16(8, 0x0800, Endian.little)
      ..setUint32(16, crc, Endian.little)
      ..setUint32(20, data.length, Endian.little)
      ..setUint32(24, data.length, Endian.little)
      ..setUint16(28, nameBytes.length, Endian.little)
      ..setUint32(42, offset, Endian.little);
    central.add(<int>[...entry.buffer.asUint8List(), ...nameBytes]);
  });
  final int centralOffset = out.length;
  int centralSize = 0;
  for (final List<int> entry in central) {
    out.add(entry);
    centralSize += entry.length;
  }
  final ByteData end = ByteData(22)
    ..setUint32(0, 0x06054b50, Endian.little)
    ..setUint16(8, central.length, Endian.little)
    ..setUint16(10, central.length, Endian.little)
    ..setUint32(12, centralSize, Endian.little)
    ..setUint32(16, centralOffset, Endian.little);
  out.add(end.buffer.asUint8List());
  return out.toBytes();
}

String _sheetXml(ExcelSheet sheet) {
  final StringBuffer buffer = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n')
    ..write('<worksheet xmlns="http://schemas.openxmlformats.org/'
        'spreadsheetml/2006/main"><sheetData>');
  for (int r = 0; r < sheet.rows.length; r++) {
    buffer.write('<row r="${r + 1}">');
    final List<Object?> row = sheet.rows[r];
    for (int c = 0; c < row.length; c++) {
      final Object? value = row[c];
      if (value == null) continue;
      final String ref = '${_columnName(c)}${r + 1}';
      final String style = r == 0 ? ' s="1"' : '';
      if (value is num) {
        buffer.write('<c r="$ref"$style><v>$value</v></c>');
      } else {
        buffer.write('<c r="$ref"$style t="inlineStr"><is><t>'
            '${_xmlEscape(value.toString())}</t></is></c>');
      }
    }
    buffer.write('</row>');
  }
  buffer.write('</sheetData></worksheet>');
  return buffer.toString();
}

/// Membangun berkas .xlsx sungguhan (OOXML) dari daftar sheet.
Uint8List buildXlsx(List<ExcelSheet> sheets) {
  final StringBuffer workbookSheets = StringBuffer();
  final StringBuffer workbookRels = StringBuffer();
  final StringBuffer contentTypes = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/'
        'content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxml'
        'formats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/'
        'vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd'
        '.openxmlformats-officedocument.spreadsheetml.styles+xml"/>');
  for (int i = 0; i < sheets.length; i++) {
    workbookSheets.write('<sheet name="${_xmlEscape(sheets[i].name)}" '
        'sheetId="${i + 1}" r:id="rId${i + 1}"/>');
    workbookRels.write('<Relationship Id="rId${i + 1}" Type="http://'
        'schemas.openxmlformats.org/officeDocument/2006/relationships/'
        'worksheet" Target="worksheets/sheet${i + 1}.xml"/>');
    contentTypes.write('<Override PartName="/xl/worksheets/sheet${i + 1}'
        '.xml" ContentType="application/vnd.openxmlformats-officedocument'
        '.spreadsheetml.worksheet+xml"/>');
  }
  contentTypes.write('</Types>');
  workbookRels.write('<Relationship Id="rId${sheets.length + 1}" Type="'
      'http://schemas.openxmlformats.org/officeDocument/2006/relation'
      'ships/styles" Target="styles.xml"/>');

  final Map<String, List<int>> files = <String, List<int>>{
    '[Content_Types].xml': utf8.encode(contentTypes.toString()),
    '_rels/.rels': utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/'
      '2006/relationships"><Relationship Id="rId1" Type="http://schemas'
      '.openxmlformats.org/officeDocument/2006/relationships/officeDocu'
      'ment" Target="xl/workbook.xml"/></Relationships>',
    ),
    'xl/workbook.xml': utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml'
      '/2006/main" xmlns:r="http://schemas.openxmlformats.org/office'
      'Document/2006/relationships"><sheets>$workbookSheets</sheets>'
      '</workbook>',
    ),
    'xl/_rels/workbook.xml.rels': utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/'
      '2006/relationships">$workbookRels</Relationships>',
    ),
    'xl/styles.xml': utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheet'
      'ml/2006/main"><fonts count="2"><font><sz val="11"/><name val='
      '"Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/>'
      '</font></fonts><fills count="2"><fill><patternFill patternType='
      '"none"/></fill><fill><patternFill patternType="gray125"/></fill>'
      '</fills><borders count="1"><border/></borders><cellStyleXfs '
      'count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>'
      '</cellStyleXfs><cellXfs count="2"><xf numFmtId="0" fontId="0" '
      'fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" '
      'fillId="0" borderId="0" xfId="0" applyFont="1"/></cellXfs>'
      '</styleSheet>',
    ),
    for (int i = 0; i < sheets.length; i++)
      'xl/worksheets/sheet${i + 1}.xml': utf8.encode(_sheetXml(sheets[i])),
  };
  return _zipStored(files);
}

String _safeFilePart(String value) {
  final String cleaned = value
      .trim()
      .replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '')
      .replaceAll(RegExp(r'\s+'), '-');
  return cleaned.isEmpty ? 'KalaArtha' : cleaned;
}

String financeExcelFileName(Committee committee, DateTime now) =>
    'Keuangan-${_safeFilePart(committee.eventName.isEmpty ? committee.name : committee.eventName)}'
    '-${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.xlsx';

String structureExcelFileName(Committee committee, DateTime now) =>
    'Struktur-${_safeFilePart(committee.eventName.isEmpty ? committee.name : committee.eventName)}'
    '-${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.xlsx';

/// Laporan keuangan lengkap. Hanya dipanggil UI sesudah Bendahara/editor
/// membuka kunci keuangan; AI tidak terlibat sama sekali.
Uint8List buildFinanceWorkbook({
  required Committee committee,
  required List<TransactionItem> transactions,
  required List<FundRequest> fundRequests,
  List<FinanceAuditEntry> auditLog = const <FinanceAuditEntry>[],
  bool english = false,
}) {
  final int income = transactions
      .where((TransactionItem t) => t.isIncome)
      .fold<int>(0, (int sum, TransactionItem t) => sum + t.amount);
  final int expense = transactions
      .where((TransactionItem t) => !t.isIncome)
      .fold<int>(0, (int sum, TransactionItem t) => sum + t.amount);
  final List<List<Object?>> summary = <List<Object?>>[
    <Object?>['Keterangan', 'Nominal (Rp)', 'Nominal Terformat'],
    <Object?>['Panitia', committee.name, ''],
    <Object?>['Acara', committee.eventName, ''],
    <Object?>['Bendahara', committee.treasurer?.profileName ?? '-', ''],
    <Object?>['Total Pemasukan', income, formatRupiah(income)],
    <Object?>['Total Pengeluaran', expense, formatRupiah(expense)],
    <Object?>['Saldo', income - expense, formatRupiah(income - expense)],
    <Object?>['Status Acara', committee.eventStatus.label, ''],
    <Object?>['Peserta Hadir', committee.actualParticipants, ''],
    <Object?>[
      'Tindak Lanjut Sisa Dana',
      committee.remainingFundDecision,
      '',
    ],
    <Object?>['', '', ''],
    <Object?>[
      'Divisi',
      'Anggaran (Rp)',
      'Realisasi Pengeluaran (Rp)',
      'Sisa (Rp)',
    ],
    for (final DivisionBudget budget in committee.budgets)
      <Object?>[
        budget.division,
        budget.limitAmount,
        transactions
            .where((TransactionItem t) =>
                !t.isIncome && t.division == budget.division)
            .fold<int>(0, (int sum, TransactionItem t) => sum + t.amount),
        budget.limitAmount -
            transactions
                .where((TransactionItem t) =>
                    !t.isIncome && t.division == budget.division)
                .fold<int>(0, (int sum, TransactionItem t) => sum + t.amount),
      ],
  ];
  final List<TransactionItem> sorted = List<TransactionItem>.of(transactions)
    ..sort((TransactionItem a, TransactionItem b) => a.date.compareTo(b.date));
  return buildXlsx(<ExcelSheet>[
    ExcelSheet(name: 'Ringkasan', rows: summary),
    ExcelSheet(
      name: english ? 'Financial Report' : 'LPJ Keuangan',
      rows: <List<Object?>>[
        <Object?>[
          english ? 'Category' : 'Kategori',
          english ? 'Description' : 'Uraian',
          english ? 'Amount (IDR)' : 'Jumlah (Rp)',
          english ? 'Notes' : 'Keterangan',
        ],
        for (final LpjKeuanganRow row in buildLpjKeuanganRows(
          transactions,
          remainingFundNote: committee.remainingFundDecision,
          english: english,
        ))
          <Object?>[
            row.kategori,
            row.uraian,
            row.jumlah,
            row.keterangan,
          ],
      ],
    ),
    ExcelSheet(
      name: 'Transaksi',
      rows: <List<Object?>>[
        <Object?>[
          'Tanggal Kejadian',
          'Jenis',
          'Kategori',
          'Divisi',
          'Keterangan',
          'Penerima/Sumber',
          'Metode',
          'No. Bukti',
          'Berkas Bukti',
          'Status Bukti',
          'Nominal (Rp)',
          'Nominal Terformat',
          'Dicatat Oleh',
          'Diverifikasi Oleh',
        ],
        for (final TransactionItem t in sorted)
          <Object?>[
            formatTanggalSingkat(t.date),
            t.isIncome ? 'Pemasukan' : 'Pengeluaran',
            t.category,
            t.division,
            t.title,
            t.payee,
            t.paymentMethod,
            t.receiptNumber,
            t.receiptName,
            t.proofStatus.label,
            t.amount,
            formatRupiah(t.amount),
            t.recordedBy.isEmpty
                ? (committee.treasurer?.profileName ?? 'Bendahara')
                : t.recordedBy,
            t.verifiedBy,
          ],
      ],
    ),
    ExcelSheet(
      name: 'Anggaran Divisi',
      rows: <List<Object?>>[
        <Object?>[
          'Divisi',
          'Pagu Anggaran (Rp)',
          'Realisasi Pengeluaran (Rp)',
          'Sisa Pagu (Rp)',
          'RAB Item (Rp)',
        ],
        for (final DivisionBudget budget in committee.budgets)
          <Object?>[
            budget.division,
            budget.limitAmount,
            transactions
                .where((TransactionItem t) =>
                    !t.isIncome &&
                    t.division.toLowerCase() == budget.division.toLowerCase())
                .fold<int>(0, (int sum, TransactionItem t) => sum + t.amount),
            budget.limitAmount -
                transactions
                    .where((TransactionItem t) =>
                        !t.isIncome &&
                        t.division.toLowerCase() ==
                            budget.division.toLowerCase())
                    .fold<int>(
                        0, (int sum, TransactionItem t) => sum + t.amount),
            committee.rabItems
                .where((RabItem r) =>
                    r.division.toLowerCase() == budget.division.toLowerCase())
                .fold<int>(0, (int sum, RabItem r) => sum + r.total),
          ],
      ],
    ),
    ExcelSheet(
      name: 'RAB vs Realisasi',
      rows: <List<Object?>>[
        <Object?>[
          'Divisi',
          'Item RAB',
          'Jumlah',
          'Satuan',
          'Harga Satuan (Rp)',
          'Total RAB (Rp)',
          'Sumber Dana',
          'Penanggung Jawab',
          'Realisasi Divisi (Rp)',
        ],
        for (final RabItem rab in committee.rabItems)
          <Object?>[
            rab.division,
            rab.item,
            rab.quantity,
            rab.unit,
            rab.unitPrice,
            rab.total,
            rab.fundingSource,
            rab.responsible,
            transactions
                .where((TransactionItem t) =>
                    !t.isIncome &&
                    t.division.toLowerCase() == rab.division.toLowerCase())
                .fold<int>(0, (int sum, TransactionItem t) => sum + t.amount),
          ],
      ],
    ),
    ExcelSheet(
      name: 'Pengajuan Dana',
      rows: <List<Object?>>[
        <Object?>[
          'Tanggal',
          'Divisi',
          'Keperluan',
          'Nominal Diajukan (Rp)',
          'Status',
          'Diajukan Oleh',
          'Catatan Pengaju',
          'Diperiksa Oleh',
          'Catatan Bendahara',
          'Diputuskan Oleh',
          'Catatan Ketua',
          'Dicairkan (Rp)',
          'Realisasi (Rp)',
          'Kembalian (Rp)',
          'Sisa Belum Beres (Rp)',
        ],
        for (final FundRequest request in fundRequests)
          <Object?>[
            formatTanggalSingkat(request.createdAt),
            request.division,
            request.title,
            request.amount,
            request.status.label,
            request.requesterName,
            request.note,
            request.reviewedBy,
            request.reviewNote,
            request.decidedBy,
            request.decisionNote,
            request.disbursedAmount,
            request.realizedAmount,
            request.returnedAmount,
            request.outstanding,
          ],
      ],
    ),
    ExcelSheet(
      name: 'Bukti & Verifikasi',
      rows: <List<Object?>>[
        <Object?>[
          'Tanggal',
          'Keterangan',
          'Divisi',
          'Nominal (Rp)',
          'No. Bukti',
          'Berkas Bukti',
          'Status Bukti',
          'Diverifikasi Oleh',
        ],
        for (final TransactionItem t in sorted.where(
          (TransactionItem t) => !t.isIncome,
        ))
          <Object?>[
            formatTanggalSingkat(t.date),
            t.title,
            t.division,
            t.amount,
            t.receiptNumber,
            t.receiptName,
            t.proofStatus.label,
            t.verifiedBy,
          ],
      ],
    ),
    ExcelSheet(
      name: 'Audit',
      rows: <List<Object?>>[
        <Object?>['Waktu', 'Pelaku', 'Aksi', 'Hasil', 'Detail'],
        for (final FinanceAuditEntry entry in auditLog)
          <Object?>[
            entry.at.toIso8601String(),
            entry.actor,
            entry.action,
            entry.result,
            entry.detail,
          ],
      ],
    ),
  ]);
}

/// Struktur organisasi tanpa data keuangan/password.
Uint8List buildStructureWorkbook({
  required Committee committee,
  required List<TaskItem> tasks,
}) {
  String divisionHead(String division) {
    if (division.isEmpty) return '-';
    for (final GroupMember member in committee.members) {
      if (member.role == CommitteeRole.koordinator &&
          member.division == division) {
        return member.profileName;
      }
    }
    return 'Belum ada ketua divisi';
  }

  return buildXlsx(<ExcelSheet>[
    ExcelSheet(
      name: 'Struktur Organisasi',
      rows: <List<Object?>>[
        <Object?>[
          'Nama',
          'Jabatan',
          'Divisi',
          'Ketua Divisi',
          'Status Online',
          'Jumlah Tugas',
        ],
        for (final GroupMember member in committee.members)
          <Object?>[
            member.profileName,
            member.jabatanLabel,
            member.division.isEmpty ? 'Belum ada divisi' : member.division,
            divisionHead(member.division),
            member.isOnline ? 'Online' : 'Offline',
            tasks
                .where((TaskItem t) => t.assignee == member.profileName)
                .length,
          ],
      ],
    ),
  ]);
}
