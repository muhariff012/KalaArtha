import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/models.dart';
import 'package:file_picker/file_picker.dart';
import 'package:kalaartha/services/excel_export.dart';
import 'package:kalaartha/services/lpj_export.dart';
import 'package:kalaartha/services/lpj_keuangan.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/avatar.dart';
import 'package:kalaartha/widgets/charts.dart';
import 'package:kalaartha/widgets/common.dart';
import 'package:kalaartha/widgets/dialogs.dart';

/// Halaman Keuangan: Bendahara pemilik utama, editor pilihan Bendahara,
/// anggaran divisi, pengajuan dana, saldo, grafik, dan transaksi.
class FinancePage extends StatelessWidget {
  const FinancePage({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DateTime now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PageHeader(
          title: store.strings.destinations[3],
          subtitle: store.strings.t(
            'Saldo kas ${formatRupiah(store.balance)} • '
                '${store.activeTransactions.length} transaksi tercatat',
            'Cash balance ${formatRupiah(store.balance)} • '
                '${store.activeTransactions.length} recorded transactions',
          ),
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: store.canEditFinance
                  ? () => _downloadFinanceExcel(context)
                  : null,
              icon: Icon(store.canEditFinance ? Icons.download : Icons.lock),
              label: Text(store.strings.t('Unduh Excel', 'Download Excel')),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed:
                  store.canEditFinance ? () => _downloadLpj(context) : null,
              icon: Icon(
                store.canEditFinance ? Icons.description_outlined : Icons.lock,
              ),
              label: Text(store.strings.t('Unduh LPJ', 'Download Report')),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: store.canEditFinance
                  ? () => showAddTransactionDialog(context, store)
                  : null,
              icon: Icon(store.canEditFinance ? Icons.add : Icons.lock),
              label: Text(
                store.strings.t('Catat Transaksi', 'Record Transaction'),
              ),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (!store.canEditFinance) ...<Widget>[
                  LockBanner(message: store.financeLockReason),
                  const SizedBox(height: 14),
                ],
                _financePasswordCard(context),
                const SizedBox(height: 14),
                _treasurerCard(context),
                const SizedBox(height: 14),
                _financeManagersCard(context),
                const SizedBox(height: 14),
                _lpjKeuanganCard(context),
                const SizedBox(height: 14),
                _budgetsCard(context),
                const SizedBox(height: 14),
                _fundRequestsCard(context),
                const SizedBox(height: 14),
                _rabCard(context),
                const SizedBox(height: 14),
                _auditCard(context),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final bool wide = constraints.maxWidth > 980;
                    final Widget summary = HoverCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const SectionTitle(
                            title: 'Ringkasan Bulan Ini',
                            icon: Icons.account_balance_wallet,
                          ),
                          const SizedBox(height: 16),
                          _summaryRow(
                            context,
                            'Saldo kas keseluruhan',
                            store.balance,
                            theme.colorScheme.primary,
                            bold: true,
                          ),
                          const Divider(height: 26),
                          _summaryRow(
                            context,
                            'Pemasukan ${namaBulanSingkat(now.month)}',
                            store.incomeInMonth(now),
                            Colors.green,
                          ),
                          const SizedBox(height: 10),
                          _summaryRow(
                            context,
                            'Pengeluaran ${namaBulanSingkat(now.month)}',
                            -store.expenseInMonth(now),
                            theme.colorScheme.error,
                          ),
                          const SizedBox(height: 10),
                          _summaryRow(
                            context,
                            'Selisih bulan ini',
                            store.incomeInMonth(now) -
                                store.expenseInMonth(now),
                            theme.colorScheme.secondary,
                          ),
                        ],
                      ),
                    );
                    final Widget chart = HoverCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const SectionTitle(
                            title: 'Arus Kas 6 Bulan',
                            icon: Icons.bar_chart,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Arahkan kursor ke bulan untuk melihat detail.',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 14),
                          CashflowChart(data: store.cashflow6Months),
                        ],
                      ),
                    );
                    if (!wide) {
                      return Column(
                        children: <Widget>[
                          summary,
                          const SizedBox(height: 14),
                          chart,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(flex: 2, child: summary),
                        const SizedBox(width: 18),
                        Expanded(flex: 3, child: chart),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                HoverCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SectionTitle(
                        title: 'Pengeluaran per Kategori',
                        icon: Icons.donut_large,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Klik irisan donat atau nama kategori untuk detail.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      DonutChart(data: store.expenseByCategory),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                HoverCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SectionTitle(
                        title: 'Transaksi Terakhir',
                        icon: Icons.receipt_long,
                      ),
                      const SizedBox(height: 8),
                      if (store.activeTransactions.isEmpty)
                        const EmptyState(
                          icon: Icons.receipt_long,
                          message: 'Belum ada transaksi. Catat pemasukan atau '
                              'pengeluaran pertamamu.',
                        )
                      else
                        for (final TransactionItem item
                            in store.activeTransactions.take(15))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: (item.isIncome
                                      ? Colors.green
                                      : theme.colorScheme.error)
                                  .withOpacity(0.13),
                              child: Icon(
                                item.isIncome
                                    ? Icons.arrow_downward
                                    : Icons.arrow_upward,
                                color: item.isIncome
                                    ? Colors.green
                                    : theme.colorScheme.error,
                              ),
                            ),
                            title: Text(
                              item.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${item.category} • ${item.division} • '
                              '${formatTanggalSingkat(item.date)} • '
                              '${item.proofStatus.label}'
                              '${item.recordedBy.isEmpty ? '' : ' • dicatat ${item.recordedBy}'}'
                              // Di ponsel nominal tampil di subjudul agar
                              // judul transaksi tidak terjepit menu aksi.
                              '${MediaQuery.sizeOf(context).width < 600 ? ' • ${item.isIncome ? '+' : '−'}${formatRupiah(item.amount)}' : ''}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                if (MediaQuery.sizeOf(context).width >= 600)
                                  Text(
                                    '${item.isIncome ? '+' : '−'}'
                                    '${formatRupiah(item.amount)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: item.isIncome
                                          ? Colors.green
                                          : theme.colorScheme.error,
                                    ),
                                  ),
                                if (MediaQuery.sizeOf(context).width < 600)
                                  PopupMenuButton<String>(
                                    tooltip: 'Aksi transaksi',
                                    enabled: store.canEditFinance,
                                    onSelected: (String action) {
                                      if (action == 'verifikasi') {
                                        store.verifyTransactionProof(
                                          item.id,
                                          ProofStatus.terverifikasi,
                                        );
                                      } else if (action == 'ubah') {
                                        showAddTransactionDialog(
                                          context,
                                          store,
                                          existing: item,
                                        );
                                      } else if (action == 'hapus') {
                                        _deleteTransaction(context, item);
                                      }
                                    },
                                    itemBuilder: (BuildContext context) =>
                                        <PopupMenuEntry<String>>[
                                      if (!item.isIncome &&
                                          item.proofStatus !=
                                              ProofStatus.terverifikasi)
                                        const PopupMenuItem<String>(
                                          value: 'verifikasi',
                                          child: Text('Verifikasi bukti'),
                                        ),
                                      const PopupMenuItem<String>(
                                        value: 'ubah',
                                        child: Text('Ubah transaksi'),
                                      ),
                                      const PopupMenuItem<String>(
                                        value: 'hapus',
                                        child: Text('Hapus transaksi'),
                                      ),
                                    ],
                                  )
                                else ...<Widget>[
                                  if (!item.isIncome &&
                                      item.proofStatus !=
                                          ProofStatus.terverifikasi)
                                    IconButton(
                                      tooltip: 'Verifikasi bukti',
                                      icon: const Icon(Icons.verified_outlined),
                                      onPressed: store.canEditFinance
                                          ? () => store.verifyTransactionProof(
                                                item.id,
                                                ProofStatus.terverifikasi,
                                              )
                                          : null,
                                    ),
                                  IconButton(
                                    tooltip: store.canEditFinance
                                        ? 'Ubah transaksi'
                                        : 'Terkunci: hanya Bendahara/editor '
                                            'pilihan Bendahara yang dapat mengubah '
                                            'keuangan',
                                    icon: Icon(
                                      Icons.edit_outlined,
                                      color: store.canEditFinance
                                          ? null
                                          : theme.colorScheme.outlineVariant,
                                    ),
                                    onPressed: store.canEditFinance
                                        ? () => showAddTransactionDialog(
                                              context,
                                              store,
                                              existing: item,
                                            )
                                        : null,
                                  ),
                                  IconButton(
                                    tooltip: store.canEditFinance
                                        ? 'Hapus transaksi'
                                        : 'Terkunci: hanya Bendahara/editor '
                                            'pilihan Bendahara yang dapat mengubah '
                                            'keuangan',
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: store.canEditFinance
                                          ? theme.colorScheme.error
                                          : theme.colorScheme.outlineVariant,
                                    ),
                                    onPressed: store.canEditFinance
                                        ? () =>
                                            _deleteTransaction(context, item)
                                        : null,
                                  ),
                                ],
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _financePasswordCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final GroupMember? treasurer = store.treasurer;
    final bool canSetup = store.actingRole == CommitteeRole.ketua;
    final bool unlocked = store.isFinanceUnlocked;
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionTitle(
            title: 'Password Keuangan Grup',
            icon: unlocked ? Icons.lock_open_outlined : Icons.lock_outline,
            trailing: TagChip(
              label: !store.hasFinancePassword
                  ? 'Belum dibuat'
                  : unlocked
                      ? 'Sesi edit terbuka'
                      : 'Terkunci',
              color: unlocked ? AppColors.success : theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            treasurer == null
                ? 'Ketua membuat password keuangan saat pertama membuat '
                    'project acara, lalu menunjuk Bendahara dan '
                    'memberikan password itu hanya kepada Bendahara/tim '
                    'keuangan.'
                : !store.hasFinancePassword
                    ? 'Password belum dibuat. Ketua membuatnya, lalu '
                        'memberikannya hanya kepada Bendahara '
                        '(${treasurer.profileName})/tim keuangan.'
                    : unlocked
                        ? 'Sesi edit keuangan terbuka sampai '
                            '${formatJamMenit(store.financeUnlockedUntil!)}. '
                            'Sesudah itu keuangan terkunci lagi otomatis.'
                        : 'Bendahara dan editor pilihan Bendahara perlu '
                            'memasukkan password untuk membuka sesi edit '
                            'selama 10 menit. Anggota biasa hanya melihat '
                            'ringkasan.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              if (!store.hasFinancePassword)
                FilledButton.icon(
                  onPressed: canSetup
                      ? () => _showSetupFinancePassword(context)
                      : null,
                  icon: const Icon(Icons.password_outlined),
                  label: const Text('Buat Password Keuangan (Ketua)',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              if (store.hasFinancePassword && !unlocked)
                FilledButton.icon(
                  onPressed: store.hasFinancePermission
                      ? () => _showUnlockFinance(context)
                      : null,
                  icon: const Icon(Icons.lock_open_outlined),
                  label: const Text('Buka Kunci Keuangan'),
                ),
              if (unlocked)
                OutlinedButton.icon(
                  onPressed: store.lockFinanceNow,
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Kunci Sekarang'),
                ),
              if (store.hasFinancePassword && canSetup) ...<Widget>[
                OutlinedButton.icon(
                  onPressed: () => _showChangeFinancePassword(context),
                  icon: const Icon(Icons.key_outlined),
                  label: const Text('Ganti Password (Ketua)',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                TextButton.icon(
                  onPressed: () => _showResetFinancePassword(context),
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Lupa Password'),
                ),
              ],
            ],
          ),
          if (!store.hasFinancePermission &&
              store.hasFinancePassword) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Anda belum diberi izin editor oleh Bendahara, jadi tombol '
              'buka kunci tidak tersedia walaupun Anda mengetahui password.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _passwordDecoration(String label, String helper) {
    return InputDecoration(
      labelText: label,
      helperText: helper,
      prefixIcon: const Icon(Icons.password_outlined),
    );
  }

  Future<void> _downloadFinanceExcel(BuildContext context) async {
    final Committee? committee = store.activeCommittee;
    if (committee == null || !store.canEditFinance) return;
    final Uri? saved = await FilePicker.saveFile(
      dialogTitle: 'Unduh laporan keuangan Excel',
      fileName: financeExcelFileName(committee, DateTime.now()),
      bytes: buildFinanceWorkbook(
        committee: committee,
        transactions: store.activeTransactions,
        fundRequests: committee.fundRequests,
        auditLog: store.activeAuditLog,
        english: store.isEnglish,
      ),
      mimeType:
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    if (context.mounted && saved != null) {
      store.recordExportAudit('Excel keuangan');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Laporan keuangan Excel diunduh.')),
      );
    }
  }

  Future<void> _downloadLpj(BuildContext context) async {
    final Committee? committee = store.activeCommittee;
    if (committee == null || !store.canEditFinance) return;
    final Uri? saved = await FilePicker.saveFile(
      dialogTitle: 'Unduh dokumen LPJ siap cetak',
      fileName: lpjFileName(committee, DateTime.now()),
      bytes: buildLpjHtml(
        committee: committee,
        transactions: store.activeTransactions,
        tasks: store.activeTasks,
        schedules: store.activeSchedules,
        auditLog: store.activeAuditLog,
        english: store.isEnglish,
      ),
      mimeType: 'text/html',
    );
    if (context.mounted && saved != null) {
      store.recordExportAudit('Dokumen LPJ');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('LPJ diunduh. Buka di browser lalu Cetak untuk PDF.'),
        ),
      );
    }
  }

  Future<void> _downloadLpjKeuangan(BuildContext context) async {
    final Committee? committee = store.activeCommittee;
    if (committee == null || !store.canEditFinance) return;
    final Uri? saved = await FilePicker.saveFile(
      dialogTitle: 'Unduh LPJ Keuangan siap cetak',
      fileName: lpjKeuanganFileName(committee, DateTime.now()),
      bytes: buildLpjKeuanganHtml(
        committee: committee,
        transactions: store.activeTransactions,
        english: store.isEnglish,
      ),
      mimeType: 'text/html',
    );
    if (context.mounted && saved != null) {
      store.recordExportAudit('Dokumen LPJ Keuangan');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'LPJ Keuangan diunduh. Buka di browser lalu Cetak untuk PDF.',
          ),
        ),
      );
    }
  }

  Future<void> _showSetupFinancePassword(BuildContext context) async {
    final TextEditingController chair = TextEditingController();
    final TextEditingController confirm = TextEditingController();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    String? error;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) => AlertDialog(
          title: const Text('Buat Password Keuangan oleh Ketua'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Ketua membuat password keuangan. Minimal 8 '
                      'karakter, memuat huruf dan angka. Password ini '
                      'untuk Bendahara/tim keuangan.',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: chair,
                      obscureText: true,
                      autofocus: true,
                      decoration: _passwordDecoration(
                        'Password dari Ketua',
                        'Jangan bagikan ke anggota lain atau AI.',
                      ),
                      validator: (String? value) => (value?.isEmpty ?? true)
                          ? 'Password wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: confirm,
                      obscureText: true,
                      decoration: _passwordDecoration(
                        'Ulangi password Ketua',
                        'Harus sama persis.',
                      ),
                      validator: (String? value) => value != chair.text
                          ? 'Konfirmasi password tidak sama.'
                          : null,
                    ),
                    if (error != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed:
                  saving ? null : () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton.icon(
              onPressed: saving
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) {
                        return;
                      }
                      setState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        error = store.setupFinancePassword(
                          chairPassword: chair.text,
                          chairConfirmation: confirm.text,
                        );
                      } on Object {
                        error =
                            'Password belum dapat dibuat. Periksa status Ketua dan konfirmasi password.';
                      }
                      if (!dialogContext.mounted) return;
                      if (error != null) {
                        setState(() => saving = false);
                        return;
                      }
                      Navigator.of(dialogContext).pop();
                      if (context.mounted) {
                        await showFinancePasswordAlert(context);
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Password keuangan berhasil dibuat Ketua.',
                            ),
                          ),
                        );
                      }
                    },
              icon: const Icon(Icons.password_outlined),
              label: const Text('Simpan Password'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showUnlockFinance(BuildContext context) async {
    final TextEditingController password = TextEditingController();
    String? error;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) => AlertDialog(
          title: const Text('Buka Kunci Keuangan'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'Masukkan password keuangan yang dibuat Ketua dan '
                  'Bendahara. Sesi edit terbuka 10 menit. AI tidak '
                  'pernah meminta atau mengetahui password ini.',
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: password,
                  obscureText: true,
                  autofocus: true,
                  decoration: _passwordDecoration(
                    'Password keuangan',
                    'Percobaan salah dibatasi dan tercatat.',
                  ),
                  onFieldSubmitted: (_) {
                    if (!saving) {
                      // Tombol utama tetap menjadi jalur submit yang jelas.
                    }
                  },
                ),
                if (error != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed:
                  saving ? null : () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton.icon(
              onPressed: saving
                  ? null
                  : () async {
                      setState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        error = store.unlockFinance(password.text);
                      } on Object {
                        error = 'Password salah atau sesi tidak dapat '
                            'dibuka. Periksa kembali dan coba lagi.';
                      }
                      if (!dialogContext.mounted) return;
                      if (error != null) {
                        setState(() => saving = false);
                        return;
                      }
                      Navigator.of(dialogContext).pop();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Keuangan terbuka selama 10 menit.'),
                          ),
                        );
                      }
                    },
              icon: const Icon(Icons.lock_open_outlined),
              label: const Text('Buka Kunci'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showChangeFinancePassword(BuildContext context) async {
    final TextEditingController oldPassword = TextEditingController();
    final TextEditingController newPassword = TextEditingController();
    final TextEditingController treasurer = TextEditingController();
    String? error;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) => AlertDialog(
          title: const Text('Ganti Password oleh Ketua'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextFormField(
                    controller: oldPassword,
                    obscureText: true,
                    autofocus: true,
                    decoration: _passwordDecoration(
                      'Password lama',
                      'Password yang berlaku sekarang.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: newPassword,
                    obscureText: true,
                    decoration: _passwordDecoration(
                      'Password baru dari Ketua',
                      'Minimal 8 karakter, huruf dan angka.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: treasurer,
                    obscureText: true,
                    decoration: _passwordDecoration(
                      'Ulangi password baru',
                      'Harus sama persis.',
                    ),
                  ),
                  if (error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed:
                  saving ? null : () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        error = store.changeFinancePassword(
                          oldPassword: oldPassword.text,
                          newPassword: newPassword.text,
                          newConfirmation: treasurer.text,
                        );
                      } on Object {
                        error = 'Password belum dapat diganti. Periksa '
                            'password lama dan konfirmasi.';
                      }
                      if (!dialogContext.mounted) return;
                      if (error != null) {
                        setState(() => saving = false);
                        return;
                      }
                      Navigator.of(dialogContext).pop();
                      if (context.mounted) {
                        await showFinancePasswordAlert(context);
                      }
                    },
              child: const Text('Ganti Password'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showResetFinancePassword(BuildContext context) async {
    final TextEditingController oldPassword = TextEditingController();
    final TextEditingController newPassword = TextEditingController();
    final TextEditingController treasurer = TextEditingController();
    bool chairConfirmed = false;
    String? error;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) => AlertDialog(
          title: const Text('Reset Password oleh Ketua'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Reset dilakukan Ketua dan wajib memasukkan '
                    'password lama. Password baru diberikan hanya '
                    'kepada Bendahara/tim keuangan.',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: oldPassword,
                    obscureText: true,
                    decoration: _passwordDecoration(
                      'Password lama',
                      'Wajib untuk membuktikan hak reset.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: newPassword,
                    obscureText: true,
                    autofocus: true,
                    decoration: _passwordDecoration(
                      'Password baru dari Ketua',
                      'Minimal 8 karakter, huruf dan angka.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: treasurer,
                    obscureText: true,
                    decoration: _passwordDecoration(
                      'Ulangi password baru',
                      'Harus sama persis.',
                    ),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ketua menyetujui reset ini'),
                    value: chairConfirmed,
                    onChanged: (bool? value) =>
                        setState(() => chairConfirmed = value ?? false),
                  ),
                  if (error != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed:
                  saving ? null : () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        error = store.resetFinancePassword(
                          oldPassword: oldPassword.text,
                          newPassword: newPassword.text,
                          newConfirmation: treasurer.text,
                          chairConfirmed: chairConfirmed,
                        );
                      } on Object {
                        error = 'Reset belum dapat dilakukan. Pastikan '
                            'Ketua menyetujui dan konfirmasi sama.';
                      }
                      if (!dialogContext.mounted) return;
                      if (error != null) {
                        setState(() => saving = false);
                        return;
                      }
                      Navigator.of(dialogContext).pop();
                      if (context.mounted) {
                        await showFinancePasswordAlert(context);
                      }
                    },
              child: const Text('Reset Password'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _treasurerCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final GroupMember? treasurer = store.treasurer;
    final List<GroupMember> editors = store.financeEditors;
    final bool phone = MediaQuery.sizeOf(context).width < 600;
    final Widget avatar = ProfileAvatar(
      name: treasurer?.profileName ?? 'Bendahara',
      photoBase64: treasurer != null &&
              store.activeCommittee != null &&
              store.isCurrentMember(store.activeCommittee!, treasurer)
          ? store.profilePhotoBase64
          : treasurer?.photoBase64,
      photoUrl: treasurer?.photoUrl,
      size: phone ? 46 : 56,
    );
    final Widget title = Text(
      'Bendahara Utama: ${treasurer?.profileName ?? 'Belum ditunjuk'}',
      style: theme.textTheme.titleMedium,
    );
    final Widget description = Text(
      'Ketua menunjuk Bendahara dari anggota grup. Bendahara '
      'adalah pemilik utama keuangan dan memilih siapa saja '
      'yang boleh ikut mengedit keuangan. Ketua tidak '
      'otomatis dapat mengedit keuangan kecuali dipilih '
      'Bendahara sebagai editor.',
      style: theme.textTheme.bodyMedium,
    );
    final Widget chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        TagChip(
          label: treasurer == null
              ? 'Bendahara belum ditunjuk Ketua'
              : 'Pemilik utama keuangan',
          color: theme.colorScheme.primary,
        ),
        TagChip(
          label: editors.isEmpty
              ? 'Belum ada editor tambahan'
              : '${editors.length} editor pilihan Bendahara',
          color: AppColors.success,
        ),
        for (final GroupMember editor in editors)
          TagChip(
            label: editor.profileName,
            color: theme.colorScheme.secondary,
          ),
      ],
    );
    return HoverCard(
      // Di ponsel avatar+judul sebaris, penjelasan selebar kartu di
      // bawahnya agar teks tidak terjepit kolom sempit di samping
      // avatar (terutama saat font sistem diperbesar).
      child: phone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    avatar,
                    const SizedBox(width: 12),
                    Expanded(child: title),
                  ],
                ),
                const SizedBox(height: 10),
                description,
                const SizedBox(height: 10),
                chips,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                avatar,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      title,
                      const SizedBox(height: 4),
                      description,
                      const SizedBox(height: 10),
                      chips,
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _financeManagersCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Committee? committee = store.activeCommittee;
    final List<GroupMember> members = committee?.sortedMembers
            .where(
              (GroupMember member) => member.role != CommitteeRole.bendahara,
            )
            .toList() ??
        <GroupMember>[];
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionTitle(
            title: 'Pengelola Keuangan',
            icon: Icons.manage_accounts_outlined,
          ),
          const SizedBox(height: 6),
          Text(
            store.isActingTreasurer
                ? 'Sebagai Bendahara, pilih anggota yang boleh ikut '
                    'mengedit keuangan. Anggota lain hanya melihat '
                    'ringkasan.'
                : 'Daftar editor ditentukan Bendahara. Anggota biasa '
                    'dan Ketua hanya melihat ringkasan, kecuali dipilih '
                    'Bendahara sebagai editor.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (members.isEmpty)
            const EmptyState(
              icon: Icons.group_outlined,
              message: 'Belum ada anggota lain di grup ini.',
            )
          else
            for (final GroupMember member in members)
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: ProfileAvatar(
                    name: member.profileName,
                    photoBase64: committee != null &&
                            store.isCurrentMember(committee, member)
                        ? store.profilePhotoBase64
                        : member.photoBase64,
                    photoUrl: member.photoUrl,
                    size: 42,
                  ),
                  title: Text(member.profileName),
                  subtitle: Text(
                    '${member.jabatanLabel} • '
                    '${member.canEditFinance ? 'Editor keuangan' : 'Hanya melihat ringkasan'}',
                  ),
                  value: member.canEditFinance,
                  onChanged: store.isActingTreasurer
                      ? (bool value) =>
                          _toggleFinanceEditor(context, member, value)
                      : null,
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _toggleFinanceEditor(
    BuildContext context,
    GroupMember member,
    bool granted,
  ) async {
    try {
      if (!store.setFinanceEditor(member.id, granted)) {
        throw StateError('Hanya Bendahara yang dapat memilih editor.');
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              granted
                  ? '${member.profileName} kini editor keuangan.'
                  : '${member.profileName} tidak lagi editor keuangan.',
            ),
          ),
        );
      }
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Editor keuangan belum dapat diubah. Periksa koneksi '
              'dan status Bendahara Anda.',
            ),
          ),
        );
      }
    }
  }

  /// Tabel LPJ Keuangan Bendahara/Divisi Dana.
  ///
  /// Sistematikanya sama dengan dokumen LPJ: Kategori, Uraian,
  /// Jumlah (Rp), Keterangan; pemasukan ditutup Total Masuk,
  /// pengeluaran ditutup Total Keluar, lalu Sisa Saldo.
  Widget _lpjKeuanganCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final List<LpjKeuanganRow> rows = buildLpjKeuanganRows(
      store.activeTransactions,
      remainingFundNote: store.activeCommittee?.remainingFundDecision ?? '',
      english: store.isEnglish,
    );

    Widget cell(
      String text, {
      bool bold = false,
      bool alignRight = false,
      Color? color,
    }) {
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width < 600 ? 5 : 7,
          vertical: 9,
        ),
        child: Text(
          text,
          textAlign: alignRight ? TextAlign.right : TextAlign.left,
          style: theme.textTheme.bodySmall?.copyWith(
            color: color ?? scheme.onSurface,
            fontSize: MediaQuery.sizeOf(context).width < 600 ? 11 : 13,
            height: 1.3,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      );
    }

    TableRow tableRow(LpjKeuanganRow row, int index) {
      final bool emphasized = row.isTotal || row.isBalance;
      final Color? background = row.isBalance
          ? scheme.secondaryContainer.withOpacity(0.72)
          : row.isTotal
              ? scheme.primaryContainer.withOpacity(0.58)
              : index.isOdd
                  ? scheme.surfaceContainerHighest.withOpacity(0.42)
                  : null;
      return TableRow(
        decoration:
            background == null ? null : BoxDecoration(color: background),
        children: <Widget>[
          cell(row.kategori, bold: emphasized || row.kategori.isNotEmpty),
          cell(row.uraian, bold: emphasized),
          cell(
            formatAngkaRupiah(row.jumlah),
            bold: emphasized,
            alignRight: true,
            color: row.isBalance && row.jumlah < 0 ? scheme.error : null,
          ),
          cell(row.keterangan, bold: row.isBalance),
        ],
      );
    }

    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionTitle(
            title: store.strings.t(
              '2. LPJ Keuangan (Bendahara/Divisi Dana)',
              '2. Financial Report (Treasurer/Fund Division)',
            ),
            icon: Icons.table_chart_outlined,
            trailing: OutlinedButton.icon(
              onPressed: store.canEditFinance
                  ? () => _downloadLpjKeuangan(context)
                  : null,
              icon: Icon(
                store.canEditFinance ? Icons.description_outlined : Icons.lock,
              ),
              label: Text(
                store.strings.t(
                  'Unduh LPJ Keuangan',
                  'Download Financial Report',
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            store.strings.t(
              'Otomatis dari transaksi tercatat. Total masuk, total keluar, '
                  'dan sisa saldo dihitung aplikasi agar tidak berbeda dari data '
                  'keuangan. Periksa uraian dan keterangan sebelum diunduh.',
              'Generated from recorded transactions. Total income, total '
                  'expenses, and remaining balance are calculated by the app. '
                  'Check descriptions and notes before downloading.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Semantics(
            label: store.strings.t(
              'Tabel LPJ Keuangan Bendahara Divisi Dana',
              'Financial report table for Treasurer Fund Division',
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Table(
                border: TableBorder.all(color: scheme.outlineVariant),
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                columnWidths: const <int, TableColumnWidth>{
                  0: FlexColumnWidth(1.2),
                  1: FlexColumnWidth(1.25),
                  2: FlexColumnWidth(1.2),
                  3: FlexColumnWidth(1.35),
                },
                children: <TableRow>[
                  TableRow(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                    ),
                    children: <Widget>[
                      cell(store.strings.t('Kategori', 'Category'), bold: true),
                      cell(
                        store.strings.t('Uraian', 'Description'),
                        bold: true,
                      ),
                      cell(
                        store.strings.t('Jumlah (Rp)', 'Amount (IDR)'),
                        bold: true,
                        alignRight: true,
                      ),
                      cell(store.strings.t('Keterangan', 'Notes'), bold: true),
                    ],
                  ),
                  for (int i = 0; i < rows.length; i++) tableRow(rows[i], i),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            store.strings.t(
              'Keterangan memakai catatan transaksi; bila kosong, aplikasi '
                  'memakai sumber dana/penerima, lalu kategori atau divisi. '
                  'Unduh LPJ Keuangan hanya aktif saat sesi keuangan '
                  'Bendahara/editor terbuka.',
              'Notes use the transaction note; if empty, the app uses '
                  'the funding source/payee, then category or division. '
                  'Download is available only during an open Treasurer/editor '
                  'finance session.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _budgetsCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<DivisionBudget> budgets =
        store.activeCommittee?.budgets ?? <DivisionBudget>[];
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionTitle(
            title: 'Anggaran per Divisi',
            icon: Icons.pie_chart_outline,
            trailing: OutlinedButton.icon(
              onPressed: store.canEditFinance
                  ? () => _showAddDivisionBudgetDialog(context)
                  : null,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Divisi/Pagu',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pagu ditetapkan Bendahara. Peringatan muncul bila '
            'pemakaian mencapai 80% atau melewati pagu.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          if (budgets.isEmpty)
            const EmptyState(
              icon: Icons.pie_chart_outline,
              message: 'Belum ada anggaran divisi.',
            )
          else
            for (final DivisionBudget budget in budgets) ...<Widget>[
              Builder(
                builder: (BuildContext context) {
                  final int spent = store.divisionSpent(budget.division);
                  final int remaining = budget.limitAmount - spent;
                  final double ratio = budget.limitAmount <= 0
                      ? 0
                      : (spent / budget.limitAmount).clamp(0, 1).toDouble();
                  final bool warning = budget.limitAmount > 0 &&
                      spent >= budget.limitAmount * 0.8;
                  final bool over = remaining < 0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              divisionIcon(budget.division),
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                budget.division,
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            if (warning)
                              TagChip(
                                label:
                                    over ? 'Melewati pagu' : 'Mendekati pagu',
                                color: over
                                    ? theme.colorScheme.error
                                    : Colors.orange.shade800,
                              ),
                            if (store.isActingTreasurer)
                              IconButton(
                                tooltip: 'Ubah pagu ${budget.division}',
                                onPressed: () =>
                                    _showBudgetDialog(context, budget),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: ratio,
                          minHeight: 10,
                          borderRadius: BorderRadius.circular(999),
                          color: over
                              ? theme.colorScheme.error
                              : warning
                                  ? Colors.orange.shade800
                                  : theme.colorScheme.primary,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Terpakai ${formatRupiah(spent)} dari '
                          '${formatRupiah(budget.limitAmount)} • '
                          'sisa ${formatRupiah(remaining)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
        ],
      ),
    );
  }

  Future<void> _showBudgetDialog(
    BuildContext context,
    DivisionBudget budget,
  ) async {
    final TextEditingController amount = TextEditingController(
      text: budget.limitAmount.toString(),
    );
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text('Pagu ${budget.division}'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: const InputDecoration(
              labelText: 'Pagu anggaran (Rp)',
              prefixIcon: Icon(Icons.account_balance_wallet_outlined),
            ),
            validator: (String? value) {
              final int? parsed = int.tryParse(value ?? '');
              return parsed == null || parsed < 0
                  ? 'Isi nominal pagu yang valid.'
                  : null;
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                store.setDivisionBudget(
                  budget.division,
                  int.parse(amount.text),
                );
                Navigator.of(dialogContext).pop();
              }
            },
            child: const Text('Simpan Pagu'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddDivisionBudgetDialog(BuildContext context) async {
    final TextEditingController division = TextEditingController();
    final TextEditingController amount = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Tambah Divisi / Pagu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: division,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nama divisi'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: const InputDecoration(
                labelText: 'Pagu anggaran (Rp)',
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (division.text.trim().isNotEmpty) {
                store.setDivisionBudget(
                  division.text.trim(),
                  int.tryParse(amount.text) ?? 0,
                );
              }
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Widget _fundRequestsCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<FundRequest> requests =
        store.activeCommittee?.fundRequests ?? <FundRequest>[];
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionTitle(
            title: 'Pengajuan Dana Divisi',
            icon: Icons.request_quote_outlined,
            trailing: FilledButton.icon(
              onPressed: () => _showFundRequestDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Ajukan Dana'),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Alur: divisi mengajukan, Bendahara memeriksa, lalu Ketua '
            'menyetujui atau menolak.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (requests.isEmpty)
            const EmptyState(
              icon: Icons.request_quote_outlined,
              message: 'Belum ada pengajuan dana.',
            )
          else
            for (final FundRequest request in requests)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          divisionIcon(request.division),
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                request.title,
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                '${request.division} • diajukan '
                                '${request.requesterName} • '
                                '${formatTanggalSingkat(request.createdAt)}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          formatRupiah(request.amount),
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        TagChip(
                          label: request.status.label,
                          color: switch (request.status) {
                            FundRequestStatus.disetujuiKetua ||
                            FundRequestStatus.selesai =>
                              AppColors.success,
                            FundRequestStatus.ditolak =>
                              theme.colorScheme.error,
                            FundRequestStatus.diperiksaBendahara ||
                            FundRequestStatus.dicairkan ||
                            FundRequestStatus.realisasi =>
                              theme.colorScheme.primary,
                            FundRequestStatus.diajukan =>
                              Colors.orange.shade800,
                          },
                        ),
                        if (request.status == FundRequestStatus.diajukan &&
                            store.isActingTreasurer) ...<Widget>[
                          OutlinedButton.icon(
                            onPressed: () => store.reviewFundRequest(
                              request.id,
                              approve: false,
                            ),
                            icon: const Icon(Icons.close),
                            label: const Text('Tolak'),
                          ),
                          FilledButton.icon(
                            onPressed: () => store.reviewFundRequest(
                              request.id,
                              approve: true,
                            ),
                            icon: const Icon(Icons.fact_check_outlined),
                            label: const Text('Periksa & Teruskan'),
                          ),
                        ],
                        if (request.status ==
                                FundRequestStatus.disetujuiKetua &&
                            store.isActingTreasurer)
                          FilledButton.icon(
                            onPressed: store.canEditFinance
                                ? () => store.disburseFundRequest(request.id)
                                : null,
                            icon: const Icon(Icons.payments_outlined),
                            label: const Text('Cairkan Uang Muka'),
                          ),
                        if ((request.status == FundRequestStatus.dicairkan ||
                                request.status ==
                                    FundRequestStatus.realisasi) &&
                            store.canEditFinance)
                          FilledButton.icon(
                            onPressed: () =>
                                _showSettleDialog(context, request),
                            icon: const Icon(Icons.receipt_long_outlined),
                            label: const Text('Laporkan Realisasi'),
                          ),
                        if (request.status ==
                                FundRequestStatus.diperiksaBendahara &&
                            store.actingRole ==
                                CommitteeRole.ketua) ...<Widget>[
                          OutlinedButton.icon(
                            onPressed: () => store.decideFundRequest(
                              request.id,
                              approve: false,
                            ),
                            icon: const Icon(Icons.close),
                            label: const Text('Tolak'),
                          ),
                          FilledButton.icon(
                            onPressed: () => store.decideFundRequest(
                              request.id,
                              approve: true,
                            ),
                            icon: const Icon(Icons.check_circle_outline),
                            label: const Text('Setujui Ketua'),
                          ),
                        ],
                      ],
                    ),
                    if (request.disbursedAmount > 0) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        'Dicairkan ${formatRupiah(request.disbursedAmount)}'
                        '${request.disbursedBy.isEmpty ? '' : ' oleh ${request.disbursedBy}'}'
                        ' • realisasi ${formatRupiah(request.realizedAmount)}'
                        ' • kembalian ${formatRupiah(request.returnedAmount)}'
                        ' • sisa belum beres ${formatRupiah(request.outstanding)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _showSettleDialog(
    BuildContext context,
    FundRequest request,
  ) async {
    final TextEditingController realized = TextEditingController(
      text:
          request.realizedAmount == 0 ? '' : request.realizedAmount.toString(),
    );
    final TextEditingController returned = TextEditingController(
      text:
          request.returnedAmount == 0 ? '' : request.returnedAmount.toString(),
    );
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Laporkan Realisasi & Kembalian'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Dicairkan ${formatRupiah(request.disbursedAmount)}. '
                'Realisasi kosong berarti dihitung dari transaksi '
                'terhubung. Realisasi + kembalian harus sama dengan '
                'pencairan agar pengajuan selesai.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: realized,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: const InputDecoration(
                  labelText: 'Realisasi belanja (Rp)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: returned,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: const InputDecoration(
                  labelText: 'Selisih dikembalikan (Rp)',
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final bool ok = store.settleFundRequest(
                request.id,
                realizedAmount: realized.text.trim().isEmpty
                    ? null
                    : int.tryParse(realized.text),
                returnedAmount: int.tryParse(returned.text) ?? 0,
              );
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'Realisasi pengajuan tercatat.'
                        : 'Realisasi + kembalian melebihi pencairan.',
                  ),
                ),
              );
            },
            child: const Text('Simpan Realisasi'),
          ),
        ],
      ),
    );
  }

  Widget _rabCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Committee? committee = store.activeCommittee;
    final List<RabItem> items = committee?.rabItems ?? <RabItem>[];
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionTitle(
            title: 'RAB per Item',
            icon: Icons.list_alt_outlined,
            trailing: FilledButton.icon(
              onPressed:
                  store.canEditFinance ? () => _showRabDialog(context) : null,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Item RAB',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Total RAB ${formatRupiah(committee?.rabTotal ?? 0)}. '
            'Pagu divisi adalah ringkasannya; LPJ membandingkan '
            'RAB dengan realisasi.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const EmptyState(
              icon: Icons.list_alt_outlined,
              message: 'Belum ada item RAB. Bendahara menambahkan '
                  'rincian item per divisi.',
            )
          else
            for (final RabItem rab in items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(divisionIcon(rab.division)),
                title: Text('${rab.division}: ${rab.item}'),
                subtitle: Text(
                  '${rab.quantity} ${rab.unit} × '
                  '${formatRupiah(rab.unitPrice)}'
                  '${rab.fundingSource.isEmpty ? '' : ' • ${rab.fundingSource}'}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      formatRupiah(rab.total),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      tooltip: 'Hapus item RAB',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: store.canEditFinance
                          ? () => store.deleteRabItem(rab.id)
                          : null,
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _showRabDialog(BuildContext context) async {
    final List<String> divisions = <String>{
      for (final DivisionBudget b
          in store.activeCommittee?.budgets ?? <DivisionBudget>[])
        b.division,
      'Umum',
    }.toList();
    String division = divisions.first;
    final TextEditingController item = TextEditingController();
    final TextEditingController qty = TextEditingController(text: '1');
    final TextEditingController unit = TextEditingController(text: 'paket');
    final TextEditingController price = TextEditingController();
    final TextEditingController source = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) => AlertDialog(
          title: const Text('Tambah Item RAB'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  DropdownButtonFormField<String>(
                    initialValue: division,
                    decoration: const InputDecoration(labelText: 'Divisi'),
                    items: <DropdownMenuItem<String>>[
                      for (final String d in divisions)
                        DropdownMenuItem<String>(value: d, child: Text(d)),
                    ],
                    onChanged: (String? v) {
                      if (v != null) setState(() => division = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: item,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: 'Item'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: qty,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Jumlah',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: unit,
                          decoration: const InputDecoration(
                            labelText: 'Satuan',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: price,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Harga satuan (Rp)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: source,
                    decoration: const InputDecoration(labelText: 'Sumber dana'),
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                store.addRabItem(
                  division: division,
                  item: item.text,
                  quantity: int.tryParse(qty.text) ?? 1,
                  unit: unit.text,
                  unitPrice: int.tryParse(price.text) ?? 0,
                  fundingSource: source.text,
                );
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Simpan RAB'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _auditCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<FinanceAuditEntry> entries =
        store.activeAuditLog.take(12).toList();
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionTitle(
            title: 'Jejak Audit',
            icon: Icons.fact_check_outlined,
          ),
          const SizedBox(height: 6),
          Text(
            'Transaksi, pagu, pengajuan, ekspor, dan penutupan '
            'tercatat dengan pelakunya. AI tidak mempunyai akses '
            'keuangan sama sekali.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (entries.isEmpty)
            const EmptyState(
              icon: Icons.fact_check_outlined,
              message: 'Belum ada catatan audit acara ini.',
            )
          else
            for (final FinanceAuditEntry e in entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text('${e.action} • ${e.result}'),
                subtitle: Text(
                  '${e.actor} • ${formatTanggalSingkat(e.at)}'
                  '${e.detail.isEmpty ? '' : ' • ${e.detail}'}',
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _showFundRequestDialog(BuildContext context) async {
    final List<String> divisions = <String>{
      for (final DivisionBudget budget
          in store.activeCommittee?.budgets ?? <DivisionBudget>[])
        budget.division,
      'Umum',
    }.toList();
    String division = divisions.first;
    final TextEditingController title = TextEditingController();
    final TextEditingController amount = TextEditingController();
    final TextEditingController note = TextEditingController();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) => AlertDialog(
          title: const Text('Ajukan Dana Divisi'),
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  DropdownButtonFormField<String>(
                    initialValue: division,
                    decoration: const InputDecoration(
                      labelText: 'Divisi',
                      prefixIcon: Icon(Icons.groups_outlined),
                    ),
                    items: <DropdownMenuItem<String>>[
                      for (final String value in divisions)
                        DropdownMenuItem<String>(
                          value: value,
                          child: Text(value),
                        ),
                    ],
                    onChanged: (String? value) {
                      if (value != null) setState(() => division = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: title,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Keperluan',
                      hintText: 'mis. Sewa sound system',
                    ),
                    validator: (String? value) =>
                        (value?.trim().isEmpty ?? true)
                            ? 'Keperluan wajib diisi.'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: amount,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Nominal (Rp)',
                      prefixIcon: Icon(Icons.payments_outlined),
                    ),
                    validator: (String? value) {
                      final int? parsed = int.tryParse(value ?? '');
                      return parsed == null || parsed <= 0
                          ? 'Nominal harus lebih dari 0.'
                          : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: note,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton.icon(
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) return;
                store.submitFundRequest(
                  division: division,
                  title: title.text,
                  amount: int.parse(amount.text),
                  note: note.text,
                );
                Navigator.of(dialogContext).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Pengajuan terkirim ke Bendahara untuk diperiksa.',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.send_outlined),
              label: const Text('Kirim Pengajuan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteTransaction(
    BuildContext context,
    TransactionItem item,
  ) async {
    final int index = store.activeTransactions.indexOf(item);
    final bool confirmed = await confirmDelete(
      context,
      title: 'Hapus transaksi?',
      itemName: item.title,
      detail: '${item.isIncome ? 'Pemasukan' : 'Pengeluaran'} '
          '${formatRupiah(item.amount)} • ${item.category} • '
          '${formatTanggalSingkat(item.date)}.',
    );
    if (!confirmed || !context.mounted) return;
    if (store.deleteTransaction(item.id)) {
      showUndoSnackBar(
        context,
        message: 'Transaksi "${item.title}" dihapus.',
        onUndo: () => store.restoreTransaction(item, index),
      );
    }
  }

  Widget _summaryRow(
    BuildContext context,
    String label,
    int value,
    Color color, {
    bool bold = false,
  }) {
    final ThemeData theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 10),
        // Nominal besar/font besar menyusut halus, tidak overflow.
        Flexible(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: AnimatedNumber(
              value: value,
              formatter: formatRupiah,
              style: (bold
                      ? theme.textTheme.titleLarge
                      : theme.textTheme.titleMedium)
                  ?.copyWith(fontWeight: FontWeight.w800, color: color),
            ),
          ),
        ),
      ],
    );
  }
}
