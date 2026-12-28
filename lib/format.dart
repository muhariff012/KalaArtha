/// Pemformatan Rupiah dan tanggal Bahasa Indonesia tanpa paket eksternal.

const List<String> _bulan = <String>[
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

const List<String> _bulanSingkat = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

const List<String> _hari = <String>[
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

/// Contoh: `formatRupiah(1250000)` -> `Rp1.250.000`.
String formatRupiah(int amount) {
  final bool negative = amount < 0;
  final String digits = amount.abs().toString();
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    final int remaining = digits.length - i;
    buffer.write(digits[i]);
    if (remaining > 1 && remaining % 3 == 1) {
      buffer.write('.');
    }
  }
  return '${negative ? '-' : ''}Rp$buffer';
}

/// Contoh: `formatAngkaRupiah(5000000)` -> `5.000.000`.
///
/// Dipakai pada kolom "Jumlah (Rp)" LPJ agar mata uang tidak diulang
/// di setiap baris.
String formatAngkaRupiah(int amount) =>
    formatRupiah(amount).replaceFirst('Rp', '');

/// Contoh: `Rp12,5 jt` untuk label ringkas pada grafik.
String formatRupiahRingkas(int amount) {
  final double abs = amount.abs().toDouble();
  final String sign = amount < 0 ? '-' : '';
  if (abs >= 1000000000) {
    return '${sign}Rp${_desimal(abs / 1000000000)} M';
  }
  if (abs >= 1000000) {
    return '${sign}Rp${_desimal(abs / 1000000)} jt';
  }
  if (abs >= 1000) {
    return '${sign}Rp${_desimal(abs / 1000)} rb';
  }
  return formatRupiah(amount);
}

String _desimal(double value) {
  final String text = value.toStringAsFixed(1);
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}

/// Contoh: `Senin, 21 Desember 2026`.
String formatTanggal(DateTime date) {
  return '${_hari[date.weekday - 1]}, ${date.day} '
      '${_bulan[date.month - 1]} ${date.year}';
}

/// Contoh: `21 Des 2026`.
String formatTanggalSingkat(DateTime date) {
  return '${date.day} ${_bulanSingkat[date.month - 1]} ${date.year}';
}

String namaBulanSingkat(int month) => _bulanSingkat[month - 1];

/// Contoh: `09.00`.
String formatJam(int hour) => '${hour.toString().padLeft(2, '0')}.00';

/// Contoh: `13.25 WIB`.
String formatJamMenit(DateTime date) {
  final DateTime lokal = date.toLocal();
  String dua(int v) => v.toString().padLeft(2, '0');
  return '${dua(lokal.hour)}.${dua(lokal.minute)} ${lokal.timeZoneName}';
}

/// Jam dinding menurut zona waktu perangkat pengguna, lengkap dengan
/// nama zonanya. Contoh: `12.40.05 WIB`. Masukan UTC dikonversi dulu
/// ke waktu lokal agar tidak terlihat "salah jam".
String formatWaktuLokal(DateTime date) {
  final DateTime lokal = date.toLocal();
  String dua(int v) => v.toString().padLeft(2, '0');
  return '${dua(lokal.hour)}.${dua(lokal.minute)}.${dua(lokal.second)} '
      '${lokal.timeZoneName}';
}

/// Label relatif sederhana: `hari ini`, `besok`, `3 hari lagi`, `lewat 2 hari`.
String labelRelatif(DateTime date) {
  final DateTime now = DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime target = DateTime(date.year, date.month, date.day);
  final int diff = target.difference(today).inDays;
  if (diff == 0) {
    return 'hari ini';
  }
  if (diff == 1) {
    return 'besok';
  }
  if (diff > 1) {
    return '$diff hari lagi';
  }
  if (diff == -1) {
    return 'kemarin';
  }
  return 'lewat ${-diff} hari';
}

bool isSameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
