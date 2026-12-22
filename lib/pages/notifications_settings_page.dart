import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/services/reminder_service.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/common.dart';
import 'package:kalaartha/widgets/logo.dart';

/// Halaman Notifikasi: pengingat jadwal/tugas/keuangan, tandai dibaca,
/// dan periksa jatuh tempo secara manual.
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PageHeader(
          title: 'Notifikasi',
          subtitle: '${store.unreadNotifications} belum dibaca dari '
              '${store.activeNotifications.length} notifikasi',
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: () {
                final int created = store.checkDueReminders();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      created == 0
                          ? 'Tidak ada jadwal/tugas jatuh tempo saat ini.'
                          : '$created pengingat jatuh tempo dibuat.',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.alarm),
              label: const Text('Periksa Jatuh Tempo'),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: store.unreadNotifications == 0
                  ? null
                  : store.markAllNotificationsRead,
              icon: const Icon(Icons.done_all),
              label: const Text('Tandai Semua Dibaca'),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
            child: HoverCard(
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 10,
              ),
              child: store.activeNotifications.isEmpty
                  ? const EmptyState(
                      icon: Icons.notifications_none,
                      message: 'Belum ada notifikasi. Notifikasi dibuat saat '
                          'jadwal, tugas, atau transaksi baru ditambahkan.',
                    )
                  : Column(
                      children: <Widget>[
                        for (int i = 0;
                            i < store.activeNotifications.length;
                            i++) ...<Widget>[
                          if (i > 0) const Divider(height: 1),
                          _notificationTile(
                            context,
                            store.activeNotifications[i],
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _notificationTile(BuildContext context, AppNotification item) {
    final ThemeData theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 6),
      leading: Stack(
        children: <Widget>[
          CircleAvatar(
            backgroundColor: theme.colorScheme.primary.withOpacity(
              item.read ? 0.07 : 0.16,
            ),
            child: Icon(
              item.icon,
              color: item.read
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.primary,
            ),
          ),
          if (!item.read)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: theme.colorScheme.error,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: theme.colorScheme.surface,
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
      title: Text(
        item.title,
        style: TextStyle(
          fontWeight: item.read ? FontWeight.w500 : FontWeight.w800,
        ),
      ),
      subtitle: Text(
        '${item.body}\n${formatTanggalSingkat(item.date)} • '
        '${labelRelatif(item.date)}',
      ),
      isThreeLine: true,
      trailing: item.read
          ? const Icon(Icons.done, size: 18)
          : TextButton(
              onPressed: () => store.markNotificationRead(item.id),
              child: const Text('Tandai dibaca'),
            ),
      onTap: () => store.markNotificationRead(item.id),
    );
  }
}

/// Halaman Pengaturan: tema terang/gelap, warna aksen, notifikasi,
/// dan pengelolaan data contoh.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.store, this.onOpenHelp});

  final AppStore store;

  /// Buka halaman Bantuan (dari kerangka utama).
  final VoidCallback? onOpenHelp;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const PageHeader(
          title: 'Pengaturan',
          subtitle: 'Tema, status koneksi, notifikasi, dan data aplikasi',
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                HoverCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SectionTitle(
                        title: 'Tampilan',
                        icon: Icons.palette,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Mode tema',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<ThemeMode>(
                        segments: const <ButtonSegment<ThemeMode>>[
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode),
                            label: Text('Terang'),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode),
                            label: Text('Gelap'),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto),
                            label: Text('Sistem'),
                          ),
                        ],
                        selected: <ThemeMode>{store.themeMode},
                        onSelectionChanged: (Set<ThemeMode> selection) {
                          store.setThemeMode(selection.first);
                        },
                      ),
                      const SizedBox(height: 22),
                      Text(
                        'Warna aksen',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: <Widget>[
                          for (int i = 0;
                              i < AppStore.accentChoices.length;
                              i++)
                            _AccentSwatch(
                              color: AppStore.accentChoices[i],
                              label: _accentNames[i],
                              selected:
                                  AppStore.accentChoices[i] == store.accent,
                              onTap: () => store.setAccent(
                                AppStore.accentChoices[i],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Perubahan tema dan aksen langsung diterapkan ke '
                        'seluruh aplikasi, termasuk grafik dan diagram.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                HoverCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SectionTitle(
                        title: 'Status Koneksi & Mode',
                        icon: Icons.wifi,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: store.isOnline == true
                                  ? AppColors.success
                                  : theme.colorScheme.outline,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  store.onlineLabel,
                                  style: theme.textTheme.titleSmall,
                                ),
                                Text(
                                  store.lastOnlineCheck == null
                                      ? 'Status diperiksa otomatis tiap '
                                          '30 detik.'
                                      : 'Terakhir diperiksa '
                                          '${formatWaktuLokal(store.lastOnlineCheck!)}'
                                          ' (jam perangkat Anda)'
                                          ' • otomatis tiap 30 detik.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: store.checkingOnline
                                ? null
                                : store.refreshOnlineStatus,
                            icon: store.checkingOnline
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.refresh),
                            label: const Text('Periksa Lagi'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          Chip(
                            avatar: const Icon(Icons.computer, size: 18),
                            label: Text(
                              store.realtimeEnabled
                                  ? 'Mode Real-Time'
                                  : 'Mode Lokal',
                            ),
                          ),
                          Chip(
                            avatar: const Icon(Icons.person_outline, size: 18),
                            label: Text(
                              store.currentUserName.isEmpty
                                  ? 'Belum masuk'
                                  : store.currentUserName,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _IntegrationSettingsCard(store: store),
                const SizedBox(height: 18),
                HoverCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SectionTitle(
                        title: 'Notifikasi',
                        icon: Icons.notifications,
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Aktifkan notifikasi aplikasi'),
                        subtitle: const Text(
                          'Notifikasi dibuat saat jadwal/tugas/transaksi '
                          'ditambahkan dan saat pemeriksaan jatuh tempo '
                          'dijalankan.',
                        ),
                        value: store.notificationsEnabled,
                        onChanged: store.setNotificationsEnabled,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _ReminderSettingsCard(store: store),
                const SizedBox(height: 18),
                HoverCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SectionTitle(
                        title: 'Data',
                        icon: Icons.storage,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Saat ini ada ${store.activeTeams.length} tim, '
                        '${store.activeSchedules.length} jadwal, '
                        '${store.activeTasks.length} tugas, dan '
                        '${store.activeTransactions.length} transaksi. Data '
                        'grup, kode invite, anggota, dan jabatan '
                        'tersimpan lokal di perangkat bersama profil '
                        'dan tema. Jadwal, tugas, dan keuangan contoh '
                        'tetap berada di sesi aplikasi.',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: <Widget>[
                          FilledButton.icon(
                            onPressed: () {
                              store.resetSampleData();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Data contoh direset ke data contoh awal.',
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.restart_alt),
                            label: const Text('Reset Data Contoh'),
                          ),
                          OutlinedButton.icon(
                            onPressed: store.requestOnboarding,
                            icon: const Icon(Icons.slideshow_outlined),
                            label: const Text('Lihat Onboarding Lagi'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _confirmClear(context),
                            icon: const Icon(Icons.delete_sweep),
                            label: const Text('Kosongkan Semua Data'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                HoverCard(
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.help_outline,
                        size: 40,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Bantuan & Glosarium',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'FAQ dan penjelasan istilah: panitia, '
                              'bendahara, koordinator, CPM, PERT, Kanban, '
                              'kode invite, WIP, Mode Lokal, dan deploy server sendiri.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        onPressed: onOpenHelp,
                        icon: const Icon(Icons.menu_book_outlined),
                        label: const Text('Buka Bantuan'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                HoverCard(
                  child: Row(
                    children: <Widget>[
                      const KalaArthaLogo(size: 56),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Tentang KalaArtha — versi 1.1.0',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Jadwal, Keuangan & Manajemen Proyek Tim '
                              'dalam Satu Aplikasi Desktop. Dibangun dengan '
                              'Dart & Flutter. Data lokal, server MCP dijalankan sendiri.',
                              style: theme.textTheme.bodySmall,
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

  Future<void> _confirmClear(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Kosongkan semua data?'),
          content: const Text(
            'Seluruh tim, jadwal, tugas, transaksi, dan notifikasi akan '
            'dihapus dari sesi ini. Tindakan ini tidak dapat dibatalkan.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Ya, Kosongkan'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      store.clearAllData();
    }
  }
}

const List<String> _accentNames = <String>[
  'Biru kepercayaan',
  'Teal',
  'Ungu',
  'Pink gelap',
  'Oranye gelap',
  'Hijau gelap',
];

class _AccentSwatch extends StatefulWidget {
  const _AccentSwatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_AccentSwatch> createState() => _AccentSwatchState();
}

class _AccentSwatchState extends State<_AccentSwatch> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    // Ukuran target tetap 48px (tidak menggeser layout saat hover);
    // semantik + fokus keyboard + label nama warna untuk aksesibilitas.
    return Tooltip(
      message: 'Warna aksen ${widget.label}',
      child: Semantics(
        button: true,
        selected: widget.selected,
        label: 'Warna aksen ${widget.label}',
        child: Focus(
          onFocusChange: (bool focused) {
            setState(() => _focused = focused);
          },
          onKeyEvent: (FocusNode node, KeyEvent event) {
            if (event is KeyDownEvent &&
                (event.logicalKey == LogicalKeyboardKey.enter ||
                    event.logicalKey == LogicalKeyboardKey.space)) {
              widget.onTap();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              onTap: widget.onTap,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AnimatedContainer(
                    duration: motionDuration(context, 180),
                    width: 48,
                    height: 48,
                    transform: Matrix4.diagonal3Values(
                      widget.selected || _hovered ? 1.08 : 1,
                      widget.selected || _hovered ? 1.08 : 1,
                      1,
                    ),
                    transformAlignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: widget.color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _focused
                            ? Theme.of(context).colorScheme.primary
                            : widget.selected
                                ? Theme.of(context).colorScheme.onSurface
                                : Colors.transparent,
                        width: 3,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: widget.color.withOpacity(0.45),
                          blurRadius: _hovered ? 16 : 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: widget.selected
                        ? const Icon(Icons.check, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: 84,
                    child: Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                            widget.selected ? FontWeight.w800 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pengaturan pengingat Telegram & Discord.
///
/// Token/webhook hanya disimpan di memori sesi ini: tidak ditulis ke
/// berkas dan tidak ikut ter-commit. Jangan bagikan token ke siapa pun.
class _ReminderSettingsCard extends StatefulWidget {
  const _ReminderSettingsCard({required this.store});

  final AppStore store;

  @override
  State<_ReminderSettingsCard> createState() => _ReminderSettingsCardState();
}

class _ReminderSettingsCardState extends State<_ReminderSettingsCard> {
  late final TextEditingController _discord;
  late final TextEditingController _telegramToken;
  late final TextEditingController _telegramChat;
  bool _sending = false;

  ReminderConfig get _config => widget.store.reminderConfig;

  @override
  void initState() {
    super.initState();
    _discord = TextEditingController(text: _config.discordWebhookUrl);
    _telegramToken = TextEditingController(text: _config.telegramBotToken);
    _telegramChat = TextEditingController(text: _config.telegramChatId);
  }

  @override
  void dispose() {
    _discord.dispose();
    _telegramToken.dispose();
    _telegramChat.dispose();
    super.dispose();
  }

  void _sync() {
    _config.discordWebhookUrl = _discord.text.trim();
    _config.telegramBotToken = _telegramToken.text.trim();
    _config.telegramChatId = _telegramChat.text.trim();
  }

  Future<void> _send({required bool test}) async {
    _sync();
    if (!_config.anyReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Aktifkan dan isi minimal satu kanal (Discord/Telegram) dulu.',
          ),
        ),
      );
      return;
    }
    setState(() => _sending = true);
    final String message = test
        ? 'Uji pengingat KalaArtha: koneksi berhasil.'
        : ReminderService.buildDueMessage(
            committeeName: widget.store.activeCommittee?.name ?? 'KalaArtha',
            lines: widget.store.dueReminderLines(),
          );
    try {
      final List<String> sent =
          await ReminderService().sendToAll(_config, message);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sent.isEmpty
                ? 'Gagal mengirim. Periksa webhook/token dan koneksi.'
                : 'Pengingat terkirim ke ${sent.join(' & ')}.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal mengirim. Periksa koneksi internet.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionTitle(
            title: 'Pengingat Telegram & Discord',
            icon: Icons.send,
          ),
          const SizedBox(height: 8),
          Text(
            'Kirim pengingat jadwal/tugas jatuh tempo ke grup Telegram '
            'atau kanal Discord panitia. Token hanya tersimpan di memori '
            'sesi ini — jangan bagikan token bot/webhook ke siapa pun.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Discord webhook'),
            value: _config.discordEnabled,
            onChanged: (bool v) => setState(() => _config.discordEnabled = v),
          ),
          TextField(
            controller: _discord,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'URL webhook Discord',
              hintText: 'https://discord.com/api/webhooks/...',
              prefixIcon: Icon(Icons.webhook),
            ),
            onChanged: (_) => _sync(),
          ),
          const SizedBox(height: 14),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Telegram bot'),
            value: _config.telegramEnabled,
            onChanged: (bool v) => setState(() => _config.telegramEnabled = v),
          ),
          TextField(
            controller: _telegramToken,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Token bot Telegram',
              hintText: 'dari @BotFather',
              prefixIcon: Icon(Icons.smart_toy_outlined),
            ),
            onChanged: (_) => _sync(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _telegramChat,
            decoration: const InputDecoration(
              labelText: 'Chat ID Telegram',
              hintText: 'mis. -1001234567890',
              prefixIcon: Icon(Icons.forum_outlined),
            ),
            onChanged: (_) => _sync(),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: _sending ? null : () => _send(test: true),
                icon: const Icon(Icons.computer_outlined),
                label: const Text('Kirim Uji'),
              ),
              FilledButton.icon(
                onPressed: _sending ? null : () => _send(test: false),
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.alarm),
                label: const Text('Kirim Pengingat Jatuh Tempo'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pengaturan integrasi: Real-Time/Database API dan MCP/AI.
///
/// Token hanya tersimpan lokal di perangkat, ditampilkan tersamar,
/// dan tidak masuk ekspor/backup/log. Izin keuangan untuk AI
/// terkunci permanen dan tidak dapat diaktifkan siapa pun.
class _IntegrationSettingsCard extends StatefulWidget {
  const _IntegrationSettingsCard({required this.store});

  final AppStore store;

  @override
  State<_IntegrationSettingsCard> createState() =>
      _IntegrationSettingsCardState();
}

class _IntegrationSettingsCardState extends State<_IntegrationSettingsCard> {
  late final TextEditingController _syncUrl;
  late final TextEditingController _syncToken;
  late final TextEditingController _mcpAddress;
  late final TextEditingController _mcpToken;
  bool _mcpBusy = false;

  AppStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    _syncUrl = TextEditingController(text: store.syncUrl);
    _syncToken = TextEditingController();
    _mcpAddress = TextEditingController(text: store.mcpAddress);
    _mcpToken = TextEditingController();
  }

  @override
  void dispose() {
    _syncUrl.dispose();
    _syncToken.dispose();
    _mcpAddress.dispose();
    _mcpToken.dispose();
    super.dispose();
  }

  void _saveSync() {
    store.updateIntegrationSettings(
      syncUrl: _syncUrl.text,
      syncToken: _syncToken.text,
    );
    _syncToken.clear();
  }

  void _saveMcp() {
    store.updateIntegrationSettings(
      mcpAddress: _mcpAddress.text,
      mcpToken: _mcpToken.text,
    );
    _mcpToken.clear();
  }

  Future<void> _testMcp() async {
    _saveMcp();
    final String address = store.mcpAddress.trim();
    if (address.isEmpty) {
      setState(() {
        store.mcpStatus =
            'Mode AI lokal (tanpa server MCP eksternal). Usulan AI '
            'tetap menunggu persetujuan manusia.';
      });
      return;
    }
    if (!address.startsWith('http://') && !address.startsWith('https://')) {
      setState(() {
        store.mcpStatus =
            'Konfigurasi perintah tersimpan. Tes koneksi perintah '
            'stdio dijalankan dari komputer server MCP, bukan dari '
            'aplikasi ini.';
      });
      return;
    }
    setState(() => _mcpBusy = true);
    try {
      final http.Response response = await http
          .post(
            Uri.parse(address),
            headers: <String, String>{
              'Content-Type': 'application/json',
              if (store.mcpToken.isNotEmpty)
                'Authorization': 'Bearer ${store.mcpToken}',
            },
            body: jsonEncode(<String, dynamic>{
              'jsonrpc': '2.0',
              'id': 1,
              'method': 'initialize',
              'params': <String, dynamic>{
                'protocolVersion': '2024-11-05',
                'capabilities': <String, dynamic>{},
                'clientInfo': <String, dynamic>{
                  'name': 'KalaArtha',
                  'version': '1.1.0',
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 10));
      setState(() {
        store.mcpStatus = response.statusCode == 200
            ? 'Server MCP menjawab (initialize OK). AI hanya membuat '
                'Usulan AI; keuangan tetap ditolak.'
            : 'Server MCP menjawab ${response.statusCode}.';
      });
    } on Object catch (error) {
      setState(() => store.mcpStatus = 'Tidak terhubung ke MCP: $error');
    }
    if (mounted) setState(() => _mcpBusy = false);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      children: <Widget>[
        HoverCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SectionTitle(
                title: 'Integrasi Real-Time / Database API',
                icon: Icons.sync_outlined,
              ),
              const SizedBox(height: 8),
              Text(
                'Mode Lokal: semua data di perangkat ini. Mode '
                'Real-Time: data acara tersinkron antar-perangkat '
                'lewat server pendamping yang Anda deploy sendiri '
                '(lihat docs/integrasi-realtime-mcp.md). Cukup salin '
                'URL + token server ke sini, tes koneksi, lalu '
                'sinkronkan. Perubahan saat offline masuk antrean '
                'dan tersinkron saat online lagi.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: const <ButtonSegment<String>>[
                  ButtonSegment<String>(
                    value: 'lokal',
                    icon: Icon(Icons.computer_outlined),
                    label: Text('Lokal'),
                  ),
                  ButtonSegment<String>(
                    value: 'realtime',
                    icon: Icon(Icons.cloud_sync_outlined),
                    label: Text('Real-Time'),
                  ),
                ],
                selected: <String>{store.syncMode},
                onSelectionChanged: (Set<String> value) {
                  _saveSync();
                  store.updateIntegrationSettings(syncMode: value.first);
                },
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _syncUrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'URL API database/server',
                  hintText: 'https://server-anda.example:8787',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _syncToken,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'API key / token server',
                  hintText: 'Token tersimpan: ${store.maskedSyncToken}. '
                      'Isi hanya untuk mengganti.',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Status: ${store.syncStatus}'
                '${store.syncLastAt == null ? '' : ' • terakhir sinkron ${formatTanggalSingkat(store.syncLastAt!)}'}'
                '${store.syncPending ? ' • ada antrean offline' : ''}',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  OutlinedButton.icon(
                    onPressed: store.syncBusy
                        ? null
                        : () async {
                            _saveSync();
                            await store.testSyncConnection();
                          },
                    icon: const Icon(Icons.network_check_outlined),
                    label: const Text('Tes Koneksi'),
                  ),
                  FilledButton.icon(
                    onPressed: store.syncBusy
                        ? null
                        : () async {
                            _saveSync();
                            await store.syncNow();
                          },
                    icon: const Icon(Icons.sync),
                    label: const Text('Sinkronkan Sekarang'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        HoverCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SectionTitle(
                title: 'MCP / AI',
                icon: Icons.smart_toy_outlined,
              ),
              const SizedBox(height: 8),
              Text(
                'AI membantu jadwal, tugas, dan struktur/pembagian '
                'tim sebagai Usulan AI yang menunggu persetujuan '
                'Ketua/Koordinator. AI tidak pernah memutuskan '
                'sendiri.',
                style: theme.textTheme.bodyMedium,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aktifkan AI/MCP'),
                value: store.mcpEnabled,
                onChanged: (bool value) =>
                    store.updateIntegrationSettings(mcpEnabled: value),
              ),
              TextField(
                controller: _mcpAddress,
                decoration: const InputDecoration(
                  labelText: 'Alamat server MCP (URL) atau perintah',
                  hintText: 'https://server-anda.example/mcp atau perintah '
                      'kalaartha-mcp serve',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _mcpToken,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Token MCP',
                  hintText: 'Token tersimpan: ${store.maskedMcpToken}. '
                      'Isi hanya untuk mengganti.',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Status MCP: ${store.mcpStatus}',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _mcpBusy ? null : _testMcp,
                icon: const Icon(Icons.network_check_outlined),
                label: const Text('Tes Koneksi MCP'),
              ),
              const SizedBox(height: 16),
              Text(
                'Izin AI per domain (diatur Ketua/Koordinator):',
                style: theme.textTheme.titleSmall,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Jadwal / rundown'),
                value: store.aiAllowSchedule,
                onChanged: store.mcpEnabled
                    ? (bool value) => store.updateIntegrationSettings(
                          aiAllowSchedule: value,
                        )
                    : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tugas / pembagian kerja'),
                value: store.aiAllowTask,
                onChanged: store.mcpEnabled
                    ? (bool value) =>
                        store.updateIntegrationSettings(aiAllowTask: value)
                    : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Struktur / pembagian tim'),
                value: store.aiAllowStructure,
                onChanged: store.mcpEnabled
                    ? (bool value) => store.updateIntegrationSettings(
                          aiAllowStructure: value,
                        )
                    : null,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.lock,
                  color: theme.colorScheme.error,
                ),
                title: const Text('Keuangan — DITOLAK untuk AI'),
                subtitle: const Text(
                  'Terkunci permanen dan tidak dapat diaktifkan '
                  'siapa pun, termasuk Ketua. AI tidak bisa membaca, '
                  'menulis, atau menyetujui keuangan, tidak ada tool '
                  'MCP keuangan, server menolak keras panggilan '
                  'keuangan apa pun, dan percobaannya dicatat di '
                  'audit. Keuangan hanya Bendahara/editor pilihan '
                  'Bendahara dengan password dari Ketua.',
                ),
                trailing: const Switch(value: false, onChanged: null),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
