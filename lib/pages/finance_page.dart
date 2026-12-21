import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/models.dart';
import 'package:file_picker/file_picker.dart';
import 'package:kalaartha/services/excel_export.dart';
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
          title: 'Keuangan',
          subtitle: 'Saldo kas ${formatRupiah(store.balance)} • '
              '${store.transactions.length} transaksi tercatat',
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: store.canEditFinance
                  ? () => _downloadFinanceExcel(context)
                  : null,
              icon: Icon(
                store.canEditFinance ? Icons.download : Icons.lock,
              ),
              label: const Text('Unduh Excel'),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: store.canEditFinance
                  ? () => showAddTransactionDialog(context, store)
                  : null,
              icon: Icon(store.canEditFinance ? Icons.add : Icons.lock),
              label: const Text('Catat Transaksi'),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (!store.canEditFinance) ...<Widget>[
                  LockBanner(message: store.financeLockReason),
                  const SizedBox(height: 18),
                ],
                _financePasswordCard(context),
                const SizedBox(height: 18),
                _treasurerCard(context),
                const SizedBox(height: 18),
                _financeManagersCard(context),
                const SizedBox(height: 18),
                _budgetsCard(context),
                const SizedBox(height: 18),
                _fundRequestsCard(context),
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (
                    BuildContext context,
                    BoxConstraints constraints,
                  ) {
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
                          const SizedBox(height: 18),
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
                const SizedBox(height: 18),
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
                const SizedBox(height: 18),
                HoverCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SectionTitle(
                        title: 'Transaksi Terakhir',
                        icon: Icons.receipt_long,
                      ),
                      const SizedBox(height: 8),
                      if (store.transactions.isEmpty)
                        const EmptyState(
                          icon: Icons.receipt_long,
                          message: 'Belum ada transaksi. Catat pemasukan atau '
                              'pengeluaran pertamamu.',
                        )
                      else
                        for (final TransactionItem item
                            in store.transactions.take(15))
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
                              '${item.category} • '
                              '${formatTanggalSingkat(item.date)}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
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
                                      ? () => _deleteTransaction(context, item)
                                      : null,
                                ),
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
                  label: const Text('Buat Password Keuangan (Ketua)'),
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
                  label: const Text('Ganti Password (Ketua)'),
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
        transactions: store.transactions
            .where((TransactionItem t) => t.committeeId == committee.id)
            .toList(),
        fundRequests: committee.fundRequests,
      ),
      mimeType:
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    if (context.mounted && saved != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Laporan keuangan Excel diunduh.')),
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
                            content: Text(
                              'Keuangan terbuka selama 10 menit.',
                            ),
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
                    'Reset dilakukan Ketua. Password baru diberikan '
                    'hanya kepada Bendahara/tim keuangan.',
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
    return HoverCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ProfileAvatar(
            name: treasurer?.profileName ?? 'Bendahara',
            photoBase64: treasurer != null &&
                    store.activeCommittee != null &&
                    store.isCurrentMember(store.activeCommittee!, treasurer)
                ? store.profilePhotoBase64
                : treasurer?.photoBase64,
            photoUrl: treasurer?.photoUrl,
            size: 56,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Bendahara Utama: ${treasurer?.profileName ?? 'Belum ditunjuk'}',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Ketua menunjuk Bendahara dari anggota grup. Bendahara '
                  'adalah pemilik utama keuangan dan memilih siapa saja '
                  'yang boleh ikut mengedit keuangan. Ketua tidak '
                  'otomatis dapat mengedit keuangan kecuali dipilih '
                  'Bendahara sebagai editor.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
                Wrap(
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
                ),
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

  Widget _budgetsCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<DivisionBudget> budgets =
        store.activeCommittee?.budgets ?? <DivisionBudget>[];
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionTitle(
            title: 'Anggaran per Divisi',
            icon: Icons.pie_chart_outline,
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
    final TextEditingController amount =
        TextEditingController(text: budget.limitAmount.toString());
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
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant,
                  ),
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
                            FundRequestStatus.disetujuiKetua =>
                              AppColors.success,
                            FundRequestStatus.ditolak =>
                              theme.colorScheme.error,
                            FundRequestStatus.diperiksaBendahara =>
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
                  ],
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
    final int index = store.transactions.indexOf(item);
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
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        AnimatedNumber(
          value: value,
          formatter: formatRupiah,
          style:
              (bold ? theme.textTheme.titleLarge : theme.textTheme.titleMedium)
                  ?.copyWith(fontWeight: FontWeight.w800, color: color),
        ),
      ],
    );
  }
}
