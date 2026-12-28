import '../models.dart';

/// Jenis baris pada tabel LPJ Keuangan.
///
/// Urutan dan labelnya mengikuti sistematika LPJ Bendahara/Divisi Dana:
/// pemasukan, total masuk, pengeluaran, total keluar, lalu sisa saldo.
enum LpjKeuanganRowKind {
  pemasukan,
  totalMasuk,
  pengeluaran,
  totalKeluar,
  sisaSaldo,
}

/// Satu baris tabel LPJ Keuangan dengan kolom Kategori, Uraian,
/// Jumlah (Rp), dan Keterangan.
class LpjKeuanganRow {
  const LpjKeuanganRow({
    required this.kind,
    required this.kategori,
    required this.uraian,
    required this.jumlah,
    required this.keterangan,
  });

  final LpjKeuanganRowKind kind;
  final String kategori;
  final String uraian;
  final int jumlah;
  final String keterangan;

  bool get isTotal =>
      kind == LpjKeuanganRowKind.totalMasuk ||
      kind == LpjKeuanganRowKind.totalKeluar;
  bool get isBalance => kind == LpjKeuanganRowKind.sisaSaldo;
}

String _clean(String value) => value.trim();

String _transactionNote(TransactionItem transaction) {
  final String note = _clean(transaction.note);
  if (note.isNotEmpty) return note;

  final String payee = _clean(transaction.payee);
  if (payee.isNotEmpty) return payee;

  final List<String> parts = <String>[];
  for (final String value in <String>[
    transaction.category,
    transaction.division,
  ]) {
    final String cleaned = _clean(value);
    if (cleaned.isNotEmpty &&
        !parts.any(
          (String part) => part.toLowerCase() == cleaned.toLowerCase(),
        )) {
      parts.add(cleaned);
    }
  }
  return parts.isEmpty ? '-' : parts.join(' • ');
}

List<TransactionItem> _sortedGroup(
  List<TransactionItem> transactions,
  bool isIncome,
) {
  return transactions
      .where((TransactionItem transaction) => transaction.isIncome == isIncome)
      .toList()
    ..sort((TransactionItem a, TransactionItem b) {
      final int byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
}

/// Membentuk baris LPJ Keuangan dari transaksi yang sudah tercatat.
///
/// Kategori hanya ditulis pada baris pertama tiap kelompok, seperti
/// sistematika contoh. Total dan sisa saldo selalu dihitung dari nominal
/// transaksi, bukan diketik manual, agar tidak berbeda dari data keuangan.
List<LpjKeuanganRow> buildLpjKeuanganRows(
  List<TransactionItem> transactions, {
  String remainingFundNote = '',
  bool english = false,
}) {
  final List<TransactionItem> income = _sortedGroup(transactions, true);
  final List<TransactionItem> expense = _sortedGroup(transactions, false);
  final int totalIncome = income.fold<int>(
    0,
    (int sum, TransactionItem transaction) => sum + transaction.amount,
  );
  final int totalExpense = expense.fold<int>(
    0,
    (int sum, TransactionItem transaction) => sum + transaction.amount,
  );
  final int balance = totalIncome - totalExpense;

  List<LpjKeuanganRow> groupRows({
    required List<TransactionItem> group,
    required LpjKeuanganRowKind kind,
    required String kategori,
    required String emptyUraian,
  }) {
    if (group.isEmpty) {
      return <LpjKeuanganRow>[
        LpjKeuanganRow(
          kind: kind,
          kategori: kategori,
          uraian: emptyUraian,
          jumlah: 0,
          keterangan: '-',
        ),
      ];
    }
    return <LpjKeuanganRow>[
      for (int i = 0; i < group.length; i++)
        LpjKeuanganRow(
          kind: kind,
          kategori: i == 0 ? kategori : '',
          uraian: _clean(group[i].title).isEmpty
              ? _clean(group[i].category)
              : _clean(group[i].title),
          jumlah: group[i].amount,
          keterangan: _transactionNote(group[i]),
        ),
    ];
  }

  final String balanceNote = _clean(remainingFundNote).isNotEmpty
      ? _clean(remainingFundNote)
      : balance < 0
          ? (english
              ? 'Deficit balance; decide how to cover it'
              : 'Saldo defisit, perlu ditutup/diputuskan tindak lanjutnya')
          : (english
              ? 'Kept in the organization cash fund'
              : 'Disimpan untuk kas organisasi');

  return <LpjKeuanganRow>[
    ...groupRows(
      group: income,
      kind: LpjKeuanganRowKind.pemasukan,
      kategori: english ? 'Income' : 'Pemasukan',
      emptyUraian: english ? 'No income yet' : 'Belum ada pemasukan',
    ),
    LpjKeuanganRow(
      kind: LpjKeuanganRowKind.totalMasuk,
      kategori: english ? 'Total Income' : 'Total Masuk',
      uraian: '',
      jumlah: totalIncome,
      keterangan: '',
    ),
    ...groupRows(
      group: expense,
      kind: LpjKeuanganRowKind.pengeluaran,
      kategori: english ? 'Expenses' : 'Pengeluaran',
      emptyUraian: english ? 'No expenses yet' : 'Belum ada pengeluaran',
    ),
    LpjKeuanganRow(
      kind: LpjKeuanganRowKind.totalKeluar,
      kategori: english ? 'Total Expenses' : 'Total Keluar',
      uraian: '',
      jumlah: totalExpense,
      keterangan: '',
    ),
    LpjKeuanganRow(
      kind: LpjKeuanganRowKind.sisaSaldo,
      kategori: english ? 'Remaining Balance' : 'Sisa Saldo',
      uraian: '',
      jumlah: balance,
      keterangan: balanceNote,
    ),
  ];
}
