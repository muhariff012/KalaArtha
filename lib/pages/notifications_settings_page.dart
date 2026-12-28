import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/l10n/app_strings.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/services/reminder_service.dart';
import 'package:kalaartha/services/sync_service.dart';
import 'package:kalaartha/state.dart';
import 'package:kalaartha/widgets/common.dart';
import 'package:kalaartha/widgets/logo.dart';
import 'package:kalaartha/widgets/realtime_status_indicator.dart';

/// Halaman Notifikasi: pengingat jadwal/tugas/keuangan/diskusi, tandai dibaca,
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
            padding: pagePadding(context),
            child: HoverCard(
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 10,
              ),
              child: store.activeNotifications.isEmpty
                  ? const EmptyState(
                      icon: Icons.notifications_none,
                      message: 'Belum ada notifikasi. Notifikasi dibuat saat '
                          'jadwal, tugas, transaksi, atau pesan diskusi '
                          'baru ditambahkan.',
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
    return Material(
      color: Colors.transparent,
      child: ListTile(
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
            : MediaQuery.sizeOf(context).width < 600
                ? Icon(
                    Icons.circle,
                    size: 11,
                    color: theme.colorScheme.error,
                  )
                : TextButton(
                    onPressed: () => store.markNotificationRead(item.id),
                    child: const Text('Tandai dibaca'),
                  ),
        onTap: () => store.markNotificationRead(item.id),
      ),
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
        PageHeader(
          title: store.strings.settings,
          subtitle: store.strings.t(
            'Tema, bahasa, status koneksi, notifikasi, dan data aplikasi',
            'Theme, language, connection status, notifications, and app data',
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                HoverCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SectionTitle(
                        title: store.strings
                            .t('Tampilan & Bahasa', 'Appearance & Language'),
                        icon: Icons.palette,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        store.strings.languageLabel,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<AppLanguage>(
                        segments: const <ButtonSegment<AppLanguage>>[
                          ButtonSegment<AppLanguage>(
                            value: AppLanguage.indonesian,
                            icon: Icon(Icons.language),
                            label: Text('Bahasa Indonesia'),
                          ),
                          ButtonSegment<AppLanguage>(
                            value: AppLanguage.english,
                            icon: Icon(Icons.translate),
                            label: Text('English'),
                          ),
                        ],
                        selected: <AppLanguage>{store.language},
                        onSelectionChanged: (Set<AppLanguage> selection) {
                          store.setLanguage(selection.first);
                        },
                      ),
                      const SizedBox(height: 8),
                      Text(
                        store.strings.languageHelp,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        store.strings.t('Mode tema', 'Theme mode'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<ThemeMode>(
                        segments: <ButtonSegment<ThemeMode>>[
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode),
                            label: Text(store.strings.t('Terang', 'Light')),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode),
                            label: Text(store.strings.t('Gelap', 'Dark')),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto),
                            label: Text(store.strings.t('Sistem', 'System')),
                          ),
                        ],
                        selected: <ThemeMode>{store.themeMode},
                        onSelectionChanged: (Set<ThemeMode> selection) {
                          store.setThemeMode(selection.first);
                        },
                      ),
                      const SizedBox(height: 22),
                      Text(
                        store.strings.t('Warna aksen', 'Accent color'),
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
                              label: store.isEnglish
                                  ? _accentNamesEnglish[i]
                                  : _accentNames[i],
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
                        store.strings.t(
                          'Perubahan tema, bahasa, dan aksen langsung '
                              'diterapkan ke seluruh aplikasi.',
                          'Theme, language, and accent changes apply '
                              'immediately across the app.',
                        ),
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
                      SectionTitle(
                        title: store.strings.t(
                          'Status Koneksi & Mode',
                          'Connection Status & Mode',
                        ),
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
                                      ? store.strings.t(
                                          'Status diperiksa otomatis tiap 30 detik.',
                                          'Status is checked automatically every 30 seconds.',
                                        )
                                      : store.strings.t(
                                          'Terakhir diperiksa '
                                              '${formatWaktuLokal(store.lastOnlineCheck!)}'
                                              ' (jam perangkat Anda)'
                                              ' • otomatis tiap 30 detik.',
                                          'Last checked '
                                              '${formatWaktuLokal(store.lastOnlineCheck!)}'
                                              ' (device time)'
                                              ' • automatically every 30 seconds.',
                                        ),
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
                            label: Text(
                                store.strings.t('Periksa Lagi', 'Check Again')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          RealtimeStatusIndicator(store: store),
                          Chip(
                            avatar: const Icon(Icons.computer, size: 18),
                            label: Text(
                              store.syncMode == 'realtime'
                                  ? store.strings
                                      .t('Mode Real-Time', 'Real-Time Mode')
                                  : store.strings.t('Mode Lokal', 'Local Mode'),
                            ),
                          ),
                          Chip(
                            avatar: const Icon(Icons.person_outline, size: 18),
                            label: Text(
                              store.currentUserName.isEmpty
                                  ? store.strings
                                      .t('Belum masuk', 'Not signed in')
                                  : store.currentUserName,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        store.realtimeConnectionDetail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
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
                      SectionTitle(
                        title: store.strings.notifications,
                        icon: Icons.notifications,
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(store.strings.t(
                            'Aktifkan notifikasi aplikasi',
                            'Enable app notifications')),
                        subtitle: Text(
                          store.strings.t(
                            'Notifikasi dibuat saat jadwal/tugas/transaksi '
                                'ditambahkan dan saat pemeriksaan jatuh tempo '
                                'dijalankan.',
                            'Notifications are created when schedules, tasks, '
                                'or transactions are added and when due checks run.',
                          ),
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
                        store.strings.t(
                          'Saat ini ada ${store.activeTeams.length} tim, '
                              '${store.activeSchedules.length} jadwal, '
                              '${store.activeTasks.length} tugas, dan '
                              '${store.activeTransactions.length} transaksi. Data '
                              'grup, kode invite, anggota, dan jabatan '
                              'tersimpan lokal di perangkat bersama profil, '
                              'bahasa, dan tema.',
                          'There are currently ${store.activeTeams.length} teams, '
                              '${store.activeSchedules.length} schedules, '
                              '${store.activeTasks.length} tasks, and '
                              '${store.activeTransactions.length} transactions. '
                              'Group, invite code, member, and role data is '
                              'stored locally with your profile, language, and theme.',
                        ),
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
                                SnackBar(
                                  content: Text(
                                    store.strings.t(
                                      'Data contoh direset ke data contoh awal.',
                                      'Sample data has been reset.',
                                    ),
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.restart_alt),
                            label: Text(store.strings
                                .t('Reset Data Contoh', 'Reset Sample Data')),
                          ),
                          OutlinedButton.icon(
                            onPressed: store.requestOnboarding,
                            icon: const Icon(Icons.slideshow_outlined),
                            label: Text(store.strings.t('Lihat Onboarding Lagi',
                                'View Onboarding Again')),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _confirmClear(context),
                            icon: const Icon(Icons.delete_sweep),
                            label: Text(store.strings
                                .t('Kosongkan Semua Data', 'Clear All Data')),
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
                              store.strings
                                  .t('Bantuan & Glosarium', 'Help & Glossary'),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              store.strings.t(
                                'FAQ dan penjelasan istilah: panitia, '
                                    'bendahara, koordinator, CPM, PERT, Kanban, '
                                    'kode invite, WIP, Mode Lokal, dan server real-time.',
                                'FAQ and glossary: committee, treasurer, '
                                    'coordinator, CPM, PERT, Kanban, invite code, '
                                    'WIP, Local Mode, and the real-time server.',
                              ),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        onPressed: onOpenHelp,
                        icon: const Icon(Icons.menu_book_outlined),
                        label:
                            Text(store.strings.t('Buka Bantuan', 'Open Help')),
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
                              store.strings.t('Tentang KalaArtha — versi 1.1.0',
                                  'About KalaArtha — version 1.1.0'),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              store.strings.t(
                                'Jadwal, Keuangan & Manajemen Proyek Tim '
                                    'dalam Satu Aplikasi. Dibangun dengan '
                                    'Dart & Flutter. Data lokal, server dijalankan sendiri.',
                                'Schedules, Finance & Team Project Management '
                                    'in One App. Built with Dart & Flutter. '
                                    'Local data, self-hosted server.',
                              ),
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

const List<String> _accentNamesEnglish = <String>[
  'Trust blue',
  'Teal',
  'Purple',
  'Dark pink',
  'Dark orange',
  'Dark green',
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

class _RealtimeGuideStep extends StatelessWidget {
  const _RealtimeGuideStep({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CircleAvatar(
            radius: 13,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Text(
              number,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: theme.textTheme.bodyMedium),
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
    final String? urlError = validateServerUrl(address);
    if (urlError != null) {
      setState(() => store.mcpStatus = urlError);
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
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  RealtimeStatusIndicator(store: store),
                  Text(
                    store.realtimeConnectionDetail,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                store.strings.t('Cara menyambungkan server real-time',
                    'How to connect the real-time server'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              _RealtimeGuideStep(
                number: '1',
                text: store.strings.t(
                  'Siapkan satu komputer/server yang menyala saat '
                      'panitia bekerja. Jalankan server pendamping '
                      'KalaArtha (sync-serve) dan buat token sinkronisasi. '
                      'Panduan perintahnya ada di '
                      'docs/PANDUAN-SERVER-REALTIME.md.',
                  'Prepare a computer/server that stays on while the '
                      'committee works. Run the KalaArtha companion '
                      'server (sync-serve) and create a sync token. '
                      'Commands are in docs/PANDUAN-SERVER-REALTIME.md.',
                ),
              ),
              _RealtimeGuideStep(
                number: '2',
                text: store.strings.t(
                  'Salin URL server dan tokennya. Token itu seperti '
                      'kunci rumah: hanya untuk panitia, jangan kirim ke '
                      'grup publik atau GitHub.',
                  'Copy the server URL and token. The token is like a '
                      'house key: committee only, never send it to a '
                      'public group or GitHub.',
                ),
              ),
              _RealtimeGuideStep(
                number: '3',
                text: store.strings.t(
                  'Di bawah ini pilih Real-Time, tempel URL + token, '
                      'lalu tekan Tes Koneksi. Berhasil bila indikator '
                      'menjadi hijau bertuliskan Server terhubung.',
                  'Below, choose Real-Time, paste the URL + token, '
                      'then tap Test Connection. Success means the '
                      'indicator turns green and says Server connected.',
                ),
              ),
              _RealtimeGuideStep(
                number: '4',
                text: store.strings.t(
                  'Tekan Sinkronkan Sekarang. Untuk HP lain, '
                      'restore Backup Acara dari perangkat pertama dulu '
                      'agar identitas acaranya sama, lalu isi URL + token '
                      'yang sama dan sinkronkan.',
                  'Tap Sync Now. On another phone, first restore the '
                      'Event Backup from the first device so the event '
                      'identity matches, then enter the same URL + token '
                      'and sync.',
                ),
              ),
              _RealtimeGuideStep(
                number: '5',
                text: store.strings.t(
                  'Sesudah itu perubahan tersinkron saat aplikasi '
                      'aktif. Bila indikator Menunggu sinkron atau Server '
                      'tidak terhubung, data tetap aman di HP dan masuk '
                      'antrean; periksa jaringan/server lalu sinkronkan '
                      'lagi.',
                  'After that, changes sync while the app is active. '
                      'If the indicator says Waiting to sync or Server '
                      'disconnected, data stays safe on the phone in a '
                      'queue; check the network/server and sync again.',
                ),
              ),
              Text(
                store.strings.t(
                  'Catatan: Online di aplikasi hanya berarti HP punya '
                      'internet. Indikator server terpisah menunjukkan server '
                      'KalaArtha Anda benar-benar menjawab. Server internet '
                      'wajib HTTPS; HTTP hanya untuk Wi-Fi/jaringan lokal.',
                  'Note: Online only means the phone has internet. The '
                      'separate server indicator shows whether your '
                      'KalaArtha server actually responds. Internet '
                      'servers require HTTPS; HTTP is only for local Wi-Fi.',
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: <ButtonSegment<String>>[
                  ButtonSegment<String>(
                    value: 'lokal',
                    icon: Icon(Icons.computer_outlined),
                    label: Text(store.strings.t('Lokal', 'Local')),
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
                decoration: InputDecoration(
                  labelText: store.strings.t(
                    'URL API database/server',
                    'Database/server API URL',
                  ),
                  hintText: 'https://server-anda.example:8787',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _syncToken,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: store.strings
                      .t('API key / token server', 'Server API key / token'),
                  hintText: store.strings.t(
                    'Token tersimpan: ${store.maskedSyncToken}. '
                        'Isi hanya untuk mengganti.',
                    'Saved token: ${store.maskedSyncToken}. '
                        'Fill only to replace it.',
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Indikator: ${store.realtimeConnectionLabel}\n'
                'Status: ${store.syncStatus}'
                '${store.syncLastCheckedAt == null ? '' : ' • terakhir dites ${formatTanggalSingkat(store.syncLastCheckedAt!)} ${formatJamMenit(store.syncLastCheckedAt!)}'}'
                '${store.syncLastAt == null ? '' : ' • terakhir sinkron ${formatTanggalSingkat(store.syncLastAt!)} ${formatJamMenit(store.syncLastAt!)}'}'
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
                    label:
                        Text(store.strings.t('Tes Koneksi', 'Test Connection')),
                  ),
                  FilledButton.icon(
                    onPressed: store.syncBusy
                        ? null
                        : () async {
                            _saveSync();
                            await store.syncNow();
                          },
                    icon: const Icon(Icons.sync),
                    label: Text(
                        store.strings.t('Sinkronkan Sekarang', 'Sync Now')),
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
                store.strings.t(
                  'AI membantu jadwal, tugas, dan struktur/pembagian '
                      'tim sebagai Usulan AI yang menunggu persetujuan '
                      'Ketua/Koordinator. AI tidak pernah memutuskan '
                      'sendiri.',
                  'AI helps with schedules, tasks, and team structure '
                      'as AI Proposals awaiting Chair/Coordinator '
                      'approval. AI never decides on its own.',
                ),
                style: theme.textTheme.bodyMedium,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title:
                    Text(store.strings.t('Aktifkan AI/MCP', 'Enable AI/MCP')),
                value: store.mcpEnabled,
                onChanged: (bool value) =>
                    store.updateIntegrationSettings(mcpEnabled: value),
              ),
              TextField(
                controller: _mcpAddress,
                decoration: InputDecoration(
                  labelText: store.strings.t(
                    'Alamat server MCP (URL) atau perintah',
                    'MCP server address (URL) or command',
                  ),
                  hintText: store.strings.t(
                    'https://server-anda.example/mcp atau perintah '
                        'kalaartha-mcp serve',
                    'https://your-server.example/mcp or command '
                        'kalaartha-mcp serve',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _mcpToken,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Token MCP',
                  hintText: store.strings.t(
                    'Token tersimpan: ${store.maskedMcpToken}. '
                        'Isi hanya untuk mengganti.',
                    'Saved token: ${store.maskedMcpToken}. '
                        'Fill only to replace it.',
                  ),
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
                label: Text(
                    store.strings.t('Tes Koneksi MCP', 'Test MCP Connection')),
              ),
              const SizedBox(height: 16),
              Text(
                store.strings.t(
                    'Izin AI per domain (diatur Ketua/Koordinator):',
                    'AI permissions by domain (set by Chair/Coordinator):'),
                style: theme.textTheme.titleSmall,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                    store.strings.t('Jadwal / rundown', 'Schedule / rundown')),
                value: store.aiAllowSchedule,
                onChanged: store.mcpEnabled
                    ? (bool value) => store.updateIntegrationSettings(
                          aiAllowSchedule: value,
                        )
                    : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(store.strings
                    .t('Tugas / pembagian kerja', 'Tasks / work assignment')),
                value: store.aiAllowTask,
                onChanged: store.mcpEnabled
                    ? (bool value) =>
                        store.updateIntegrationSettings(aiAllowTask: value)
                    : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(store.strings.t(
                    'Struktur / pembagian tim', 'Structure / team assignment')),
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
