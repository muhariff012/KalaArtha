import 'dart:convert';
import 'dart:typed_data';

import '../committee.dart';
import '../format.dart';
import '../models.dart';
import '../state.dart' show FinanceAuditEntry;
import 'lpj_keuangan.dart';

/// Dokumen LPJ siap cetak (HTML dengan CSS print; buka di browser lalu
/// Cetak → Simpan sebagai PDF). Dibuat lokal, tanpa server, dan AI
/// tidak terlibat dalam angka keuangan.
String lpjFileName(Committee committee, DateTime now) {
  final String base =
      (committee.eventName.isEmpty ? committee.name : committee.eventName)
          .trim()
          .replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '')
          .replaceAll(RegExp(r'\s+'), '-');
  return 'LPJ-${base.isEmpty ? 'KalaArtha' : base}'
      '-${now.year.toString().padLeft(4, '0')}'
      '-${now.month.toString().padLeft(2, '0')}'
      '-${now.day.toString().padLeft(2, '0')}.html';
}

String lpjKeuanganFileName(Committee committee, DateTime now) {
  final String base =
      (committee.eventName.isEmpty ? committee.name : committee.eventName)
          .trim()
          .replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '')
          .replaceAll(RegExp(r'\s+'), '-');
  return 'LPJ-Keuangan-${base.isEmpty ? 'KalaArtha' : base}'
      '-${now.year.toString().padLeft(4, '0')}'
      '-${now.month.toString().padLeft(2, '0')}'
      '-${now.day.toString().padLeft(2, '0')}.html';
}

String _esc(String value) => const HtmlEscape().convert(value);

String _lpjKeuanganTableHtml(
  List<TransactionItem> transactions, {
  String remainingFundNote = '',
  bool english = false,
}) {
  final List<LpjKeuanganRow> rows = buildLpjKeuanganRows(
    transactions,
    remainingFundNote: remainingFundNote,
    english: english,
  );
  final StringBuffer table = StringBuffer()
    ..write('<table class="lpj-keuangan"><thead><tr>'
        '<th>${english ? 'Category' : 'Kategori'}</th>'
        '<th>${english ? 'Description' : 'Uraian'}</th>'
        '<th class="num">${english ? 'Amount (IDR)' : 'Jumlah (Rp)'}</th>'
        '<th>${english ? 'Notes' : 'Keterangan'}</th>'
        '</tr></thead><tbody>');
  for (final LpjKeuanganRow row in rows) {
    final String rowClass = row.isBalance
        ? ' class="balance"'
        : row.isTotal
            ? ' class="total"'
            : '';
    table.write('<tr$rowClass>'
        '<td>${_esc(row.kategori)}</td>'
        '<td>${_esc(row.uraian)}</td>'
        '<td class="num">${formatAngkaRupiah(row.jumlah)}</td>'
        '<td>${_esc(row.keterangan)}</td></tr>');
  }
  table.write('</tbody></table>');
  return table.toString();
}

/// Dokumen LPJ khusus keuangan siap cetak, mengikuti sistematika
/// Bendahara/Divisi Dana. Berbeda dari LPJ lengkap yang juga memuat
/// narasi, panitia, rundown, evaluasi, dan lampiran.
Uint8List buildLpjKeuanganHtml({
  required Committee committee,
  required List<TransactionItem> transactions,
  bool english = false,
}) {
  String chairName() {
    for (final GroupMember member in committee.members) {
      if (member.role == CommitteeRole.ketua) return member.profileName;
    }
    return committee.chair?.personName ?? '-';
  }

  final String eventName =
      committee.eventName.isEmpty ? committee.name : committee.eventName;
  final String html = '<!DOCTYPE html><html lang="id"><head>'
      '<meta charset="utf-8"><title>${english ? 'Financial Accountability Report' : 'LPJ Keuangan'} ${_esc(eventName)}</title>'
      '<style>'
      'body{font-family:Georgia,serif;max-width:820px;margin:40px auto;'
      'padding:0 24px;color:#111;line-height:1.55}'
      'h1,h2{font-family:Helvetica,Arial,sans-serif}'
      'h1{text-align:center;margin-bottom:4px}'
      '.sub{text-align:center;color:#444;margin-top:0}'
      'table{border-collapse:collapse;width:100%;margin:12px 0}'
      'th,td{border:1px solid #999;padding:7px 9px;text-align:left;'
      'font-size:14px;vertical-align:top}th{background:#eee}'
      'td.num,th.num{text-align:right;white-space:nowrap}'
      'tr.total td{font-weight:700;background:#f3f6fb}'
      'tr.balance td{font-weight:700;background:#e8f5f1}'
      '.sign{display:flex;gap:24px;margin-top:48px}'
      '.sign div{flex:1;text-align:center}'
      '.line{margin-top:72px;border-top:1px solid #111;padding-top:6px}'
      '@media print{body{margin:0}}'
      '</style></head><body>'
      '<h1>${english ? 'ACCOUNTABILITY REPORT' : 'LAPORAN PERTANGGUNGJAWABAN (LPJ)'}</h1>'
      '<p class="sub">${_esc(eventName)}'
      '${committee.institution.isEmpty ? '' : '<br>${_esc(committee.institution)}'}'
      '<br>${_esc(committee.name)} • ${formatTanggal(committee.eventDate)}'
      '${committee.eventLocation.isEmpty ? '' : ' • ${_esc(committee.eventLocation)}'}'
      '</p>'
      '<h2>${english ? '2. Financial Report (Treasurer/Fund Division)' : '2. LPJ Keuangan (Bendahara/Divisi Dana)'}</h2>'
      '${_lpjKeuanganTableHtml(transactions, remainingFundNote: committee.remainingFundDecision, english: english)}'
      '<div class="sign">'
      '<div>${english ? 'Committee Chair' : 'Ketua Panitia'}<div class="line">${_esc(chairName())}</div></div>'
      '<div>${english ? 'Treasurer' : 'Bendahara'}<div class="line">'
      '${_esc(committee.treasurer?.profileName ?? '-')}</div></div>'
      '</div>'
      '<p style="margin-top:40px;color:#555;font-size:12px">'
      '${english ? 'Created locally by KalaArtha from recorded transactions. Open this file in a browser, then Print → Save as PDF.' : 'Dokumen dibuat lokal oleh KalaArtha dari transaksi tercatat. Buka berkas ini di browser, lalu Cetak → Simpan sebagai PDF untuk versi PDF.'}</p>'
      '</body></html>';
  return Uint8List.fromList(utf8.encode(html));
}

Uint8List buildLpjHtml({
  required Committee committee,
  required List<TransactionItem> transactions,
  required List<TaskItem> tasks,
  required List<ScheduleItem> schedules,
  List<FinanceAuditEntry> auditLog = const <FinanceAuditEntry>[],
  bool english = false,
}) {
  final int income = transactions
      .where((TransactionItem t) => t.isIncome)
      .fold<int>(0, (int s, TransactionItem t) => s + t.amount);
  final int expense = transactions
      .where((TransactionItem t) => !t.isIncome)
      .fold<int>(0, (int s, TransactionItem t) => s + t.amount);
  final int balance = income - expense;
  int spentOf(String division) => transactions
      .where(
        (TransactionItem t) =>
            !t.isIncome && t.division.toLowerCase() == division.toLowerCase(),
      )
      .fold<int>(0, (int s, TransactionItem t) => s + t.amount);
  String chairName() {
    for (final GroupMember m in committee.members) {
      if (m.role == CommitteeRole.ketua) return m.profileName;
    }
    return committee.chair?.personName ?? '-';
  }

  final List<TransactionItem> sorted = List<TransactionItem>.of(transactions)
    ..sort((TransactionItem a, TransactionItem b) => a.date.compareTo(b.date));
  final List<ScheduleItem> rundown = List<ScheduleItem>.of(schedules)
    ..sort(
      (ScheduleItem a, ScheduleItem b) =>
          a.startDateTime.compareTo(b.startDateTime),
    );
  final int doneTasks =
      tasks.where((TaskItem t) => t.status == TaskStatus.done).length;

  final StringBuffer h = StringBuffer()
    ..write('<!DOCTYPE html><html lang="id"><head><meta charset="utf-8">'
        '<title>LPJ ${_esc(committee.eventName.isEmpty ? committee.name : committee.eventName)}</title>'
        '<style>'
        'body{font-family:Georgia,serif;max-width:820px;margin:40px auto;'
        'padding:0 24px;color:#111;line-height:1.55}'
        'h1,h2,h3{font-family:Helvetica,Arial,sans-serif}'
        'h1{text-align:center;margin-bottom:4px}'
        '.sub{text-align:center;color:#444;margin-top:0}'
        'table{border-collapse:collapse;width:100%;margin:12px 0}'
        'th,td{border:1px solid #999;padding:6px 8px;text-align:left;'
        'font-size:14px}th{background:#eee}'
        'td.num,th.num{text-align:right;white-space:nowrap}'
        'tr.total td{font-weight:700;background:#f3f6fb}'
        'tr.balance td{font-weight:700;background:#e8f5f1}'
        '.sign{display:flex;gap:24px;margin-top:48px}'
        '.sign div{flex:1;text-align:center}'
        '.line{margin-top:72px;border-top:1px solid #111;padding-top:6px}'
        '@media print{body{margin:0}h2{page-break-before:always}'
        'h2:first-of-type{page-break-before:auto}}'
        '</style></head><body>')
    ..write(
        '<h1>${english ? 'ACCOUNTABILITY REPORT' : 'LAPORAN PERTANGGUNGJAWABAN (LPJ)'}</h1>')
    ..write(
      '<p class="sub">${_esc(committee.eventName.isEmpty ? committee.name : committee.eventName)}'
      '${committee.institution.isEmpty ? '' : '<br>${_esc(committee.institution)}'}'
      '<br>${_esc(committee.name)} • ${formatTanggal(committee.eventDate)}'
      '${committee.eventLocation.isEmpty ? '' : ' • ${_esc(committee.eventLocation)}'}'
      '<br>Status acara: ${committee.eventStatus.label}</p>',
    )
    ..write('<h2>1. Narasi Kegiatan</h2><p>'
        '${_esc(committee.narrative.isEmpty ? '(Narasi kegiatan belum diisi di aplikasi.)' : committee.narrative)}'
        '</p>')
    ..write('<p>Target peserta: ${committee.targetParticipants} • '
        'Peserta hadir: ${committee.actualParticipants} • '
        'Tugas selesai: $doneTasks dari ${tasks.length}.</p>')
    ..write('<h2>2. Susunan Panitia</h2><table>'
        '<tr><th>Nama</th><th>Jabatan</th><th>Divisi</th></tr>');
  for (final GroupMember m in committee.sortedMembers) {
    h.write('<tr><td>${_esc(m.profileName)}</td>'
        '<td>${_esc(m.jabatanLabel)}</td>'
        '<td>${_esc(m.division.isEmpty ? '-' : m.division)}</td></tr>');
  }
  h.write('</table><h2>3. Pelaksanaan &amp; Rundown</h2><table>'
      '<tr><th>Tanggal</th><th>Waktu</th><th>Sesi</th><th>Lokasi</th>'
      '<th>PIC</th><th>Status</th></tr>');
  for (final ScheduleItem s in rundown) {
    h.write('<tr><td>${formatTanggalSingkat(s.date)}</td>'
        '<td>${s.startTimeLabel}–${s.endTimeLabel}</td>'
        '<td>${_esc(s.title)}'
        '${s.speaker.isEmpty ? '' : ' (${_esc(s.speaker)})'}</td>'
        '<td>${_esc(s.location)}</td><td>${_esc(s.pic)}</td>'
        '<td>${s.sessionStatus.label}</td></tr>');
  }
  h.write('</table><h2>4. LPJ Keuangan (Bendahara/Divisi Dana)</h2>');
  h.write(
    _lpjKeuanganTableHtml(
      transactions,
      remainingFundNote: committee.remainingFundDecision,
      english: english,
    ),
  );
  h.write('<h3>RAB vs Realisasi per Divisi</h3><table>'
      '<tr><th>Divisi</th><th class="num">Pagu</th>'
      '<th class="num">RAB Item</th><th class="num">Realisasi</th>'
      '<th class="num">Sisa Pagu</th></tr>');
  for (final DivisionBudget b in committee.budgets) {
    final int rab = committee.rabItems
        .where(
          (RabItem r) => r.division.toLowerCase() == b.division.toLowerCase(),
        )
        .fold<int>(0, (int s, RabItem r) => s + r.total);
    final int spent = spentOf(b.division);
    h.write('<tr><td>${_esc(b.division)}</td>'
        '<td class="num">${formatRupiah(b.limitAmount)}</td>'
        '<td class="num">${formatRupiah(rab)}</td>'
        '<td class="num">${formatRupiah(spent)}</td>'
        '<td class="num">${formatRupiah(b.limitAmount - spent)}</td></tr>');
  }
  h.write('</table>');
  if (committee.rabItems.isNotEmpty) {
    h.write('<h3>Rincian Item RAB</h3><table>'
        '<tr><th>Divisi</th><th>Item</th><th class="num">Jumlah</th>'
        '<th>Satuan</th><th class="num">Harga Satuan</th>'
        '<th class="num">Total</th><th>Sumber Dana</th></tr>');
    for (final RabItem r in committee.rabItems) {
      h.write('<tr><td>${_esc(r.division)}</td><td>${_esc(r.item)}</td>'
          '<td class="num">${r.quantity}</td><td>${_esc(r.unit)}</td>'
          '<td class="num">${formatRupiah(r.unitPrice)}</td>'
          '<td class="num">${formatRupiah(r.total)}</td>'
          '<td>${_esc(r.fundingSource)}</td></tr>');
    }
    h.write('</table>');
  }
  h.write('<h3>Transaksi</h3><table>'
      '<tr><th>Tanggal</th><th>Keterangan</th><th>Divisi</th>'
      '<th>Kategori</th><th class="num">Nominal</th>'
      '<th>Dicatat Oleh</th><th>Status Bukti</th></tr>');
  for (final TransactionItem t in sorted) {
    h.write('<tr><td>${formatTanggalSingkat(t.date)}</td>'
        '<td>${_esc(t.title)}${t.payee.isEmpty ? '' : ' — ${_esc(t.payee)}'}</td>'
        '<td>${_esc(t.division)}</td><td>${_esc(t.category)}</td>'
        '<td class="num">${t.isIncome ? '+' : '−'}${formatRupiah(t.amount)}</td>'
        '<td>${_esc(t.recordedBy)}</td>'
        '<td>${t.proofStatus.label}'
        '${t.receiptNumber.isEmpty ? '' : ' (${_esc(t.receiptNumber)})'}</td></tr>');
  }
  h.write('</table><h3>Pengajuan Dana</h3><table>'
      '<tr><th>Divisi</th><th>Keperluan</th><th class="num">Diajukan</th>'
      '<th class="num">Dicairkan</th><th class="num">Realisasi</th>'
      '<th class="num">Kembalian</th><th>Status</th></tr>');
  for (final FundRequest r in committee.fundRequests) {
    h.write('<tr><td>${_esc(r.division)}</td><td>${_esc(r.title)}</td>'
        '<td class="num">${formatRupiah(r.amount)}</td>'
        '<td class="num">${formatRupiah(r.disbursedAmount)}</td>'
        '<td class="num">${formatRupiah(r.realizedAmount)}</td>'
        '<td class="num">${formatRupiah(r.returnedAmount)}</td>'
        '<td>${r.status.label}</td></tr>');
  }
  h
    ..write('</table><h2>5. Sisa Dana &amp; Serah Terima</h2>'
        '<p>Sisa dana sebesar <strong>${formatRupiah(balance)}</strong>. '
        'Tindak lanjut: ${_esc(committee.remainingFundDecision.isEmpty ? '(belum diputuskan)' : committee.remainingFundDecision)}</p>'
        '<p>Serah terima: ${_esc(committee.handoverNote.isEmpty ? '(belum dicatat)' : committee.handoverNote)}</p>')
    ..write('<h2>6. Evaluasi</h2><p>'
        '${_esc(committee.evaluation.isEmpty ? '(Evaluasi belum diisi di aplikasi.)' : committee.evaluation)}'
        '</p>')
    ..write('<h2>7. Lampiran Bukti</h2><table>'
        '<tr><th>Keterangan</th><th>No. Bukti</th><th>Berkas</th>'
        '<th>Status</th><th>Diverifikasi Oleh</th></tr>');
  for (final TransactionItem t in sorted.where(
    (TransactionItem t) => !t.isIncome,
  )) {
    h.write('<tr><td>${_esc(t.title)}</td>'
        '<td>${_esc(t.receiptNumber)}</td>'
        '<td>${_esc(t.receiptName)}</td>'
        '<td>${t.proofStatus.label}</td>'
        '<td>${_esc(t.verifiedBy)}</td></tr>');
  }
  h.write('</table>');
  if (auditLog.isNotEmpty) {
    h.write('<h2>8. Jejak Audit (ringkas)</h2><table>'
        '<tr><th>Waktu</th><th>Pelaku</th><th>Aksi</th><th>Detail</th></tr>');
    for (final FinanceAuditEntry e in auditLog.take(100)) {
      h.write('<tr><td>${e.at.toIso8601String()}</td>'
          '<td>${_esc(e.actor)}</td><td>${_esc(e.action)}</td>'
          '<td>${_esc(e.detail)}</td></tr>');
    }
    h.write('</table>');
  }
  h.write('<h2>Pengesahan</h2><div class="sign">'
      '<div>${english ? 'Committee Chair' : 'Ketua Panitia'}<div class="line">${_esc(chairName())}</div></div>'
      '<div>${english ? 'Treasurer' : 'Bendahara'}<div class="line">'
      '${_esc(committee.treasurer?.profileName ?? '-')}</div></div>'
      '<div>Pembina<div class="line">'
      '${_esc(committee.supervisorName.isEmpty ? '(nama pembina)' : committee.supervisorName)}'
      '</div></div></div>'
      '<p style="margin-top:40px;color:#555;font-size:12px">'
      'Dokumen dibuat lokal oleh KalaArtha. Buka berkas ini di browser, '
      'lalu Cetak → Simpan sebagai PDF untuk versi PDF.</p>'
      '</body></html>');
  return Uint8List.fromList(utf8.encode(h.toString()));
}
