import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/finance_password.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/l10n/app_strings.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/services/ai_team_service.dart';
import 'package:kalaartha/services/connectivity_service.dart';
import 'package:kalaartha/services/reminder_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'services/sync_service.dart';

enum JoinGroupStatus { joined, alreadyMember, invalidCode, nameRequired }

/// Hasil mencoba bergabung ke grup dengan kode invite.
class JoinGroupResult {
  const JoinGroupResult({
    required this.status,
    required this.message,
    this.committee,
    this.member,
  });

  final JoinGroupStatus status;
  final String message;
  final Committee? committee;
  final GroupMember? member;

  bool get isSuccess =>
      status == JoinGroupStatus.joined ||
      status == JoinGroupStatus.alreadyMember;
}

/// Catatan audit aksi keuangan dan percobaan buka kunci.
class FinanceAuditEntry {
  FinanceAuditEntry({
    String? id,
    required this.at,
    required this.actor,
    required this.action,
    required this.result,
    this.committeeId,
    this.detail = '',
  }) : id = id ?? 'audit-${at.microsecondsSinceEpoch}-${action.hashCode}';

  final String id;

  final DateTime at;
  final String actor;
  final String action;
  final String result;
  final String? committeeId;
  final String detail;

  Map<String, Object?> toJson() => <String, Object?>{
        'at': at.toIso8601String(),
        'actor': actor,
        'action': action,
        'result': result,
        'committeeId': committeeId,
        'detail': detail,
      };

  factory FinanceAuditEntry.fromJson(Map<String, dynamic> json) =>
      FinanceAuditEntry(
        id: json['id'] as String?,
        at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
        actor: json['actor'] as String? ?? 'Pengguna',
        action: json['action'] as String? ?? '',
        result: json['result'] as String? ?? '',
        committeeId: json['committeeId'] as String?,
        detail: json['detail'] as String? ?? '',
      );
}

/// Pusat data aplikasi.
///
/// Menggunakan [ChangeNotifier] bawaan Flutter (tanpa paket state
/// management eksternal). UI mendengarkan perubahan lewat `AnimatedBuilder`
/// / `ListenableBuilder`.
class AppStore extends ChangeNotifier {
  AppStore({
    bool seedSample = true,
    ConnectivityChecker connectivityChecker = defaultConnectivityChecker,
    DateTime Function()? nowProvider,
  })  : _connectivityChecker = connectivityChecker,
        _nowProvider = nowProvider ?? DateTime.now {
    if (seedSample) {
      loadSampleData(notify: false);
    }
  }

  final ConnectivityChecker _connectivityChecker;
  final DateTime Function() _nowProvider;
  bool _disposed = false;

  DateTime _now() => _nowProvider();

  /// Audit lokal aksi keuangan, termasuk password salah.
  final List<FinanceAuditEntry> financeAuditLog = <FinanceAuditEntry>[];
  DateTime? financeUnlockedUntil;
  DateTime? financeLockoutUntil;
  int _financeFailedAttempts = 0;
  int _financeLockoutCount = 0;

  final List<Team> teams = <Team>[];
  final List<ScheduleItem> schedules = <ScheduleItem>[];
  final List<TaskItem> tasks = <TaskItem>[];
  final List<TransactionItem> transactions = <TransactionItem>[];
  final List<AppNotification> notifications = <AppNotification>[];

  /// Pesan Diskusi semua acara; tampilan menyaring acara aktif.
  final List<DiscussionMessage> discussions = <DiscussionMessage>[];
  final List<Committee> committees = <Committee>[];

  /// Draft usulan AI yang menunggu persetujuan manusia. Belum menjadi
  /// tugas/jadwal resmi dan belum tampil di Kanban/jadwal/pengingat.
  final List<AiProposal> aiProposals = <AiProposal>[];

  /// Panitia aktif & jabatan yang sedang "diperankan" (pemilih peran untuk mencoba).
  String? activeCommitteeId;
  String? actingPositionId;

  /// Identitas anggota pengguna ini pada tiap grup (committeeId -> memberId).
  final Map<String, String> currentMemberIds = <String, String>{};

  /// Konfigurasi pengingat Telegram/Discord (hanya memori sesi).
  final ReminderConfig reminderConfig = ReminderConfig();

  // Sesi login ---------------------------------------------------------------
  bool loggedIn = false;

  /// Aplikasi selalu berjalan lokal di perangkat pengguna.
  bool get localMode => true;
  String currentUserName = '';

  // Preferensi persisten (shared_preferences) --------------------------------
  // Disimpan lokal di perangkat: flag onboarding, profil (nama + foto
  // base64 maksimal 2 MB agar tidak membengkak), tema, aksen, dan
  // toggle notifikasi. Tidak ada password/token yang disimpan di sini.
  static const String _kOnboardingDone = 'onboarding_done';
  static const String _kProfileName = 'profile_name';
  static const String _kProfilePhoto = 'profile_photo_base64';
  static const String _kThemeMode = 'theme_mode';
  static const String _kAccent = 'accent_color';
  static const String _kNotifications = 'notifications_enabled';
  static const String _kLanguage = 'app_language';
  static const String _kGroupState = 'group_state_v1';
  static const String _kIntegration = 'integration_settings_v1';
  bool _groupPersistenceReady = false;

  /// True setelah preferensi selesai dimuat (atau gagal dimuat).
  bool prefsLoaded = false;

  /// Onboarding hanya tampil pertama kali; dapat dibuka lagi dari
  /// Pengaturan lewat [requestOnboarding].
  bool onboardingDone = false;
  bool onboardingRequested = false;

  /// Profil tampil pengguna (nama + foto base64; null = inisial).
  String profileName = '';
  String? profilePhotoBase64;

  bool get showOnboarding =>
      prefsLoaded && (!onboardingDone || onboardingRequested);

  Future<void> loadPreferences() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      onboardingDone = prefs.getBool(_kOnboardingDone) ?? false;
      profileName = prefs.getString(_kProfileName) ?? '';
      profilePhotoBase64 = prefs.getString(_kProfilePhoto);
      notificationsEnabled = prefs.getBool(_kNotifications) ?? true;
      language = AppLanguage.fromCode(prefs.getString(_kLanguage));
      final String? mode = prefs.getString(_kThemeMode);
      themeMode = ThemeMode.values.firstWhere(
        (ThemeMode m) => m.name == mode,
        orElse: () => ThemeMode.light,
      );
      final int? accentValue = prefs.getInt(_kAccent);
      if (accentValue != null) accent = Color(accentValue);
      if (profileName.isNotEmpty && currentUserName.isEmpty) {
        currentUserName = profileName;
      }
      _restoreIntegrationSettings(prefs.getString(_kIntegration));
      _restoreGroupState(prefs.getString(_kGroupState));
    } on Object {
      // Preferensi tidak tersedia (mis. platform tanpa plugin):
      // aplikasi tetap jalan dengan nilai bawaan sesi ini.
    }
    prefsLoaded = true;
    _groupPersistenceReady = true;
    _persistGroupState();
    // Tunda notifikasi keluar dari fase build (dimuat dari initState).
    scheduleMicrotask(() {
      if (!_disposed) notifyListeners();
    });
  }

  void _persist(Future<void> Function(SharedPreferences prefs) write) {
    unawaited(() async {
      try {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await write(prefs);
      } on Object {
        // Gagal menyimpan preferensi tidak boleh mengganggu aplikasi.
      }
    }());
  }

  void _restoreGroupState(String? encoded) {
    if (encoded == null || encoded.isEmpty) return;
    final Object? decoded = jsonDecode(encoded);
    if (decoded is! Map<String, dynamic>) return;
    final List<dynamic> rawCommittees =
        decoded['committees'] as List<dynamic>? ?? <dynamic>[];
    committees
      ..clear()
      ..addAll(<Committee>[
        for (final Object? item in rawCommittees)
          if (item is Map<String, dynamic>) Committee.fromJson(item),
      ]);
    currentMemberIds.clear();
    final Object? rawCurrent = decoded['currentMemberIds'];
    if (rawCurrent is Map<String, dynamic>) {
      rawCurrent.forEach((String key, dynamic value) {
        if (value is String) currentMemberIds[key] = value;
      });
    }
    activeCommitteeId = decoded['activeCommitteeId'] as String?;
    if (activeCommittee == null && committees.isNotEmpty) {
      activeCommitteeId = committees.first.id;
    }
    actingPositionId = decoded['actingPositionId'] as String?;
    if (activeCommittee?.positionById(actingPositionId) == null) {
      actingPositionId =
          currentMember?.positionId ?? activeCommittee?.chair?.id;
    }
    financeAuditLog
      ..clear()
      ..addAll(<FinanceAuditEntry>[
        for (final Object? item
            in (decoded['financeAuditLog'] as List<dynamic>? ?? <dynamic>[]))
          if (item is Map<String, dynamic>) FinanceAuditEntry.fromJson(item),
      ]);
    aiProposals
      ..clear()
      ..addAll(<AiProposal>[
        for (final Object? item
            in (decoded['aiProposals'] as List<dynamic>? ?? <dynamic>[]))
          if (item is Map<String, dynamic>) AiProposal.fromJson(item),
      ]);
    void restoreList<T>(
      String key,
      List<T> target,
      T Function(Map<String, dynamic>) fromJson,
    ) {
      final Object? raw = decoded[key];
      if (raw is! List<dynamic>) return;
      target
        ..clear()
        ..addAll(<T>[
          for (final Object? item in raw)
            if (item is Map<String, dynamic>) fromJson(item),
        ]);
    }

    restoreList<Team>('teams', teams, Team.fromJson);
    restoreList<ScheduleItem>('schedules', schedules, ScheduleItem.fromJson);
    restoreList<TaskItem>('tasks', tasks, TaskItem.fromJson);
    restoreList<TransactionItem>(
      'transactions',
      transactions,
      TransactionItem.fromJson,
    );
    restoreList<AppNotification>(
      'notifications',
      notifications,
      AppNotification.fromJson,
    );
    restoreList<DiscussionMessage>(
      'discussions',
      discussions,
      DiscussionMessage.fromJson,
    );
    final int savedSeq = decoded['seq'] as int? ?? 0;
    if (savedSeq > _seq) _seq = savedSeq;
  }

  /// Simpan seluruh data inti lokal: grup, anggota, jabatan, tim,
  /// jadwal, tugas, transaksi keuangan, notifikasi, diskusi, audit, dan
  /// usulan AI. Tidak memerlukan database server.
  void _persistGroupState() {
    if (!_groupPersistenceReady) return;
    final String encoded = jsonEncode(<String, Object?>{
      'committees': committees.map((Committee c) => c.toJson()).toList(),
      'activeCommitteeId': activeCommitteeId,
      'actingPositionId': actingPositionId,
      'currentMemberIds': currentMemberIds,
      'financeAuditLog':
          financeAuditLog.map((FinanceAuditEntry e) => e.toJson()).toList(),
      'aiProposals': aiProposals.map((AiProposal p) => p.toJson()).toList(),
      'teams': teams.map((Team t) => t.toJson()).toList(),
      'schedules': schedules.map((ScheduleItem e) => e.toJson()).toList(),
      'tasks': tasks.map((TaskItem e) => e.toJson()).toList(),
      'transactions':
          transactions.map((TransactionItem e) => e.toJson()).toList(),
      'notifications':
          notifications.map((AppNotification e) => e.toJson()).toList(),
      'discussions':
          discussions.map((DiscussionMessage e) => e.toJson()).toList(),
      'seq': _seq,
    });
    _persist(
      (SharedPreferences prefs) => prefs.setString(_kGroupState, encoded),
    );
    _queueSync();
  }

  /// Selesaikan onboarding menuju halaman login lokal.
  void finishOnboardingToLogin() {
    onboardingDone = true;
    onboardingRequested = false;
    _persist(
      (SharedPreferences prefs) => prefs.setBool(_kOnboardingDone, true),
    );
    notifyListeners();
  }

  /// Buka lagi onboarding dari Pengaturan.
  void requestOnboarding() {
    onboardingRequested = true;
    notifyListeners();
  }

  /// Selesaikan onboarding: cukup nama + peran, tanpa login/password,
  /// langsung masuk mode lokal. Bila sudah login (dibuka lagi dari
  /// Pengaturan), nama/peran diterapkan ke sesi yang berjalan.
  void completeOnboarding({required String name, required CommitteeRole role}) {
    onboardingDone = true;
    onboardingRequested = false;
    _persist(
      (SharedPreferences prefs) => prefs.setBool(_kOnboardingDone, true),
    );
    if (loggedIn) {
      updateProfile(name: name);
      final Committee? committee = activeCommittee;
      if (committee != null) {
        for (final Position p in committee.positions) {
          if (p.role == role) {
            actingPositionId = p.id;
            p.personName = currentUserName;
            _ensureCurrentMember(committee, p, currentUserName);
            break;
          }
        }
      }
      _persistGroupState();
      notifyListeners();
    } else {
      loginLocal(name: name, role: role);
    }
  }

  /// Perbarui profil tampil dan simpan persisten. Foto disimpan
  /// sebagai base64 (dibatasi 2 MB di UI) agar portabel di desktop
  /// tanpa bergantung path berkas asal yang bisa berpindah/dihapus.
  void updateProfile({
    String? name,
    String? photoBase64,
    bool clearPhoto = false,
  }) {
    if (name != null && name.trim().isNotEmpty) {
      profileName = name.trim();
      currentUserName = profileName;
      final Position? acting = actingPosition;
      if (localMode && acting != null) acting.personName = profileName;
      for (final Committee committee in committees) {
        final GroupMember? member = committee.memberById(
          currentMemberIds[committee.id],
        );
        if (member != null) {
          member.profileName = profileName;
          final Position? position = committee.positionById(member.positionId);
          if (position != null) position.personName = profileName;
        }
      }
      _persistGroupState();
      _persist(
        (SharedPreferences prefs) =>
            prefs.setString(_kProfileName, profileName),
      );
    }
    if (clearPhoto) {
      profilePhotoBase64 = null;
      _persist((SharedPreferences prefs) => prefs.remove(_kProfilePhoto));
    } else if (photoBase64 != null) {
      profilePhotoBase64 = photoBase64;
      _persist(
        (SharedPreferences prefs) =>
            prefs.setString(_kProfilePhoto, photoBase64),
      );
    }
    notifyListeners();
  }

  // Status online --------------------------------------------------------------
  /// null = belum/sedang diperiksa pertama kali.
  bool? isOnline;
  bool checkingOnline = false;
  DateTime? lastOnlineCheck;
  Timer? _onlineTimer;

  String get onlineLabel {
    if (isOnline == null) {
      return strings.t('Memeriksa koneksi…', 'Checking connection…');
    }
    return isOnline! ? 'Online' : 'Offline';
  }

  Future<void> refreshOnlineStatus() async {
    if (checkingOnline) return;
    checkingOnline = true;
    notifyListeners();
    bool result;
    try {
      result = await _connectivityChecker();
    } on Object {
      result = false;
    }
    isOnline = result;
    lastOnlineCheck = DateTime.now();
    checkingOnline = false;
    if (!_disposed) notifyListeners();
  }

  /// Periksa sekarang lalu berkala tiap 30 detik selama aplikasi
  /// terbuka (dipanggil kerangka utama, dihentikan saat dispose).
  void startConnectivityMonitoring() {
    if (_onlineTimer != null) return;
    // Pemeriksaan pertama setelah frame pertama agar notifikasi
    // tidak terjadi di tengah fase build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) unawaited(refreshOnlineStatus());
    });
    _onlineTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(refreshOnlineStatus()),
    );
  }

  void stopConnectivityMonitoring() {
    _onlineTimer?.cancel();
    _onlineTimer = null;
  }

  @override
  void dispose() {
    _disposed = true;
    stopConnectivityMonitoring();
    _syncDebounce?.cancel();
    super.dispose();
  }

  /// Login lokal: nama + peran menentukan jabatan yang diperankan pada
  /// panitia aktif, sehingga aturan akses langsung berlaku.
  void loginLocal({required String name, required CommitteeRole role}) {
    currentUserName = name.trim().isEmpty ? 'Pengguna' : name.trim();
    profileName = currentUserName;
    _persist(
      (SharedPreferences prefs) => prefs.setString(_kProfileName, profileName),
    );
    final Committee? committee = activeCommittee;
    if (committee != null) {
      Position? match;
      for (final Position p in committee.positions) {
        if (p.role == role) {
          match = p;
          break;
        }
      }
      match ??= committee.chair;
      if (match != null) {
        actingPositionId = match.id;
        match.personName = currentUserName;
        _ensureCurrentMember(committee, match, currentUserName);
      }
    }
    loggedIn = true;
    _persistGroupState();
    notifyListeners();
  }

  void logout() {
    loggedIn = false;
    financeUnlockedUntil = null;
    for (final Committee committee in committees) {
      committee.memberById(currentMemberIds[committee.id])?.isOnline = false;
    }
    _persistGroupState();
    // Profil (nama/foto) dan flag onboarding tetap tersimpan lokal;
    // keluar hanya mengakhiri sesi, kembali ke halaman login.
    currentUserName = profileName;
    notifyListeners();
  }

  // Pengaturan
  ThemeMode themeMode = ThemeMode.light;
  Color accent = const Color(0xFF2563EB);
  bool notificationsEnabled = true;
  AppLanguage language = AppLanguage.indonesian;

  AppStrings get strings => AppStrings(language);
  bool get isEnglish => language == AppLanguage.english;

  // --- Integrasi Real-Time/Database API & MCP/AI (Pengaturan) ---
  /// 'lokal' atau 'realtime'.
  String syncMode = 'lokal';
  String syncUrl = '';
  String syncToken = '';
  String syncStatus = 'Mode lokal';
  DateTime? syncLastAt;
  bool syncPending = false;
  bool syncBusy = false;

  /// Hasil pemeriksaan server terakhir pada sesi ini.
  /// Null berarti belum dites; jangan mengklaim terhubung hanya
  /// karena URL sudah diisi atau perangkat sedang online.
  bool? syncConnected;
  DateTime? syncLastCheckedAt;
  bool _syncChecking = false;
  bool _syncConflict = false;
  final Map<String, int> _syncRevisions = <String, int>{};
  Timer? _syncDebounce;

  bool mcpEnabled = true;
  String mcpAddress = '';
  String mcpToken = '';
  String mcpStatus = 'Belum dites';
  bool aiAllowSchedule = true;
  bool aiAllowTask = true;
  bool aiAllowStructure = true;

  /// Izin keuangan untuk AI terkunci permanen: tidak ada pengaturan,
  /// peran, atau token yang dapat mengaktifkannya.
  static const bool aiFinanceAllowed = false;

  bool get realtimeEnabled =>
      syncMode == 'realtime' && syncUrl.trim().isNotEmpty;

  /// Keadaan untuk indikator server real-time di kerangka aplikasi,
  /// Pengaturan, dan Bantuan.
  RealtimeConnectionState get realtimeConnectionState {
    if (syncMode != 'realtime') return RealtimeConnectionState.local;
    if (syncUrl.trim().isEmpty || syncToken.trim().isEmpty) {
      return RealtimeConnectionState.notConfigured;
    }
    if (_syncConflict) return RealtimeConnectionState.conflict;
    if (syncBusy) {
      return _syncChecking
          ? RealtimeConnectionState.checking
          : RealtimeConnectionState.syncing;
    }
    if (syncPending) return RealtimeConnectionState.pending;
    if (syncConnected == true) return RealtimeConnectionState.connected;
    if (syncConnected == false) {
      return RealtimeConnectionState.disconnected;
    }
    return RealtimeConnectionState.notChecked;
  }

  String get realtimeConnectionLabel =>
      realtimeConnectionState.labelFor(isEnglish);

  String get realtimeConnectionDetail {
    switch (realtimeConnectionState) {
      case RealtimeConnectionState.local:
        return strings.t(
          'Data hanya di perangkat ini. Nyalakan Real-Time di '
              'Pengaturan bila ingin tersinkron antar-perangkat.',
          'Data is only on this device. Turn on Real-Time in '
              'Settings to sync across devices.',
        );
      case RealtimeConnectionState.notConfigured:
        return strings.t(
          'Isi URL dan token server di Pengaturan, lalu tekan '
              'Tes Koneksi.',
          'Enter the server URL and token in Settings, then tap '
              'Test Connection.',
        );
      case RealtimeConnectionState.notChecked:
        return strings.t(
          'URL dan token sudah diisi, tetapi server belum dites '
              'pada sesi ini.',
          'The URL and token are filled in, but the server has not '
              'been tested in this session.',
        );
      case RealtimeConnectionState.checking:
        return strings.t(
          'Aplikasi sedang menghubungi server KalaArtha Anda.',
          'The app is contacting your KalaArtha server.',
        );
      case RealtimeConnectionState.connected:
        return syncLastAt == null
            ? strings.t(
                'Server menjawab. Tekan Sinkronkan Sekarang untuk '
                    'memastikan data acara sama.',
                'The server responded. Tap Sync Now to make sure the '
                    'event data matches.',
              )
            : strings.t(
                'Server menjawab dan data terakhir tersinkron '
                    '${formatTanggalSingkat(syncLastAt!)} '
                    '${formatJamMenit(syncLastAt!)}.',
                'The server responded and data last synced on '
                    '${formatTanggalSingkat(syncLastAt!)} '
                    '${formatJamMenit(syncLastAt!)}.',
              );
      case RealtimeConnectionState.syncing:
        return strings.t(
          'Data acara sedang dikirim dan diambil dari server.',
          'Event data is being sent to and fetched from the server.',
        );
      case RealtimeConnectionState.pending:
        return strings.t(
          'Ada perubahan yang belum sampai ke server. Periksa '
              'koneksi, lalu tekan Sinkronkan Sekarang.',
          'Some changes have not reached the server. Check the '
              'connection, then tap Sync Now.',
        );
      case RealtimeConnectionState.disconnected:
        return strings.t(
          'Server belum menjawab. Periksa server menyala, URL, '
              'token, dan jaringan, lalu Tes Koneksi lagi.',
          'The server is not responding. Check that it is running, '
              'then verify the URL, token, and network and test again.',
        );
      case RealtimeConnectionState.conflict:
        return strings.t(
          'Data keuangan berbeda di dua perangkat dan tidak '
              'ditimpa otomatis. Samakan bersama Bendahara.',
          'Finance data differs between two devices and was not '
              'overwritten automatically. Reconcile it with the treasurer.',
        );
    }
  }

  String get maskedSyncToken => _maskToken(syncToken);
  String get maskedMcpToken => _maskToken(mcpToken);

  static String _maskToken(String token) {
    if (token.isEmpty) return 'belum diisi';
    if (token.length <= 6) return '••••••';
    return '${token.substring(0, 3)}••••${token.substring(token.length - 3)}';
  }

  void _restoreIntegrationSettings(String? encoded) {
    if (encoded == null || encoded.isEmpty) return;
    try {
      final Map<String, dynamic> json =
          jsonDecode(encoded) as Map<String, dynamic>;
      syncMode = json['syncMode'] as String? ?? 'lokal';
      syncUrl = json['syncUrl'] as String? ?? '';
      syncToken = json['syncToken'] as String? ?? '';
      mcpEnabled = json['mcpEnabled'] as bool? ?? true;
      mcpAddress = json['mcpAddress'] as String? ?? '';
      mcpToken = json['mcpToken'] as String? ?? '';
      aiAllowSchedule = json['aiAllowSchedule'] as bool? ?? true;
      aiAllowTask = json['aiAllowTask'] as bool? ?? true;
      aiAllowStructure = json['aiAllowStructure'] as bool? ?? true;
      final Map<String, dynamic> revisions =
          json['syncRevisions'] as Map<String, dynamic>? ?? <String, dynamic>{};
      revisions.forEach((String k, dynamic v) {
        if (v is num) _syncRevisions[k] = v.toInt();
      });
      syncConnected = null;
      syncLastCheckedAt = null;
      _syncConflict = false;
      syncStatus = syncMode != 'realtime'
          ? 'Mode lokal'
          : syncUrl.trim().isEmpty || syncToken.trim().isEmpty
              ? 'Server belum diatur: isi URL dan token'
              : 'Server belum dites pada sesi ini';
    } on Object {
      // Pengaturan integrasi rusak: kembali ke mode lokal aman.
    }
  }

  void _persistIntegrationSettings() {
    final String encoded = jsonEncode(<String, Object?>{
      'syncMode': syncMode,
      'syncUrl': syncUrl,
      'syncToken': syncToken,
      'mcpEnabled': mcpEnabled,
      'mcpAddress': mcpAddress,
      'mcpToken': mcpToken,
      'aiAllowSchedule': aiAllowSchedule,
      'aiAllowTask': aiAllowTask,
      'aiAllowStructure': aiAllowStructure,
      'syncRevisions': _syncRevisions,
    });
    _persist(
      (SharedPreferences prefs) => prefs.setString(_kIntegration, encoded),
    );
  }

  void updateIntegrationSettings({
    String? syncMode,
    String? syncUrl,
    String? syncToken,
    bool? mcpEnabled,
    String? mcpAddress,
    String? mcpToken,
    bool? aiAllowSchedule,
    bool? aiAllowTask,
    bool? aiAllowStructure,
  }) {
    final bool syncConfigChanged =
        (syncMode != null && syncMode != this.syncMode) ||
            (syncUrl != null && syncUrl.trim() != this.syncUrl) ||
            (syncToken != null &&
                syncToken.trim().isNotEmpty &&
                syncToken.trim() != this.syncToken);
    if (syncMode != null) this.syncMode = syncMode;
    if (syncUrl != null) this.syncUrl = syncUrl.trim();
    if (syncToken != null && syncToken.isNotEmpty) {
      this.syncToken = syncToken.trim();
    }
    if (syncConfigChanged) {
      syncConnected = null;
      syncLastCheckedAt = null;
      _syncConflict = false;
    }
    if (mcpEnabled != null) this.mcpEnabled = mcpEnabled;
    if (mcpAddress != null) this.mcpAddress = mcpAddress.trim();
    if (mcpToken != null && mcpToken.isNotEmpty) {
      this.mcpToken = mcpToken.trim();
    }
    if (aiAllowSchedule != null) this.aiAllowSchedule = aiAllowSchedule;
    if (aiAllowTask != null) this.aiAllowTask = aiAllowTask;
    if (aiAllowStructure != null) {
      this.aiAllowStructure = aiAllowStructure;
    }
    if (syncConfigChanged || this.syncMode != 'realtime') {
      syncStatus = this.syncMode != 'realtime'
          ? 'Mode lokal'
          : this.syncUrl.trim().isEmpty || this.syncToken.trim().isEmpty
              ? 'Server belum diatur: isi URL dan token'
              : syncPending
                  ? 'Ada perubahan menunggu sinkron'
                  : 'Server belum dites pada sesi ini';
    }
    _persistIntegrationSettings();
    notifyListeners();
  }

  SyncApiClient get _syncClient =>
      SyncApiClient(baseUrl: syncUrl, token: syncToken);

  Future<String> testSyncConnection() async {
    final String? urlError = validateServerUrl(syncUrl);
    if (urlError != null) {
      syncConnected = false;
      syncLastCheckedAt = DateTime.now();
      syncStatus = urlError;
      notifyListeners();
      return syncStatus;
    }
    if (syncToken.trim().isEmpty) {
      syncConnected = false;
      syncLastCheckedAt = DateTime.now();
      syncStatus = 'Isi token server dulu, lalu Tes Koneksi lagi.';
      notifyListeners();
      return syncStatus;
    }
    syncBusy = true;
    _syncChecking = true;
    notifyListeners();
    try {
      final Map<String, dynamic> health = await _syncClient.health();
      syncConnected = true;
      _syncConflict = false;
      syncStatus = 'Terhubung ke ${health['service'] ?? 'server'} '
          'v${health['version'] ?? '?'}';
    } on Object catch (error) {
      syncConnected = false;
      syncStatus = 'Tidak terhubung: $error';
    }
    syncLastCheckedAt = DateTime.now();
    syncBusy = false;
    _syncChecking = false;
    notifyListeners();
    return syncStatus;
  }

  /// Sinkronkan acara aktif dengan server pendamping.
  ///
  /// Alur: ambil keadaan server, gabungkan (tugas/jadwal
  /// last-write-wins; keuangan tidak pernah ditimpa diam-diam),
  /// lalu kirim hasil gabungan. Gagal jaringan = perubahan tetap
  /// di antrean offline ([syncPending]) dan dicoba lagi otomatis
  /// saat perubahan berikutnya atau tombol Sinkronkan Sekarang.
  Future<String> syncNow() async {
    final Committee? committee = activeCommittee;
    if (!realtimeEnabled) {
      syncStatus = 'Mode lokal: sinkronisasi nonaktif';
      notifyListeners();
      return syncStatus;
    }
    if (committee == null || committee.isSample) {
      syncStatus = 'Pilih acara nyata dulu untuk sinkronisasi';
      notifyListeners();
      return syncStatus;
    }
    final String? urlError = validateServerUrl(syncUrl);
    if (urlError != null) {
      syncConnected = false;
      syncLastCheckedAt = DateTime.now();
      syncStatus = urlError;
      syncPending = true;
      notifyListeners();
      return syncStatus;
    }
    if (syncToken.trim().isEmpty) {
      syncConnected = false;
      syncLastCheckedAt = DateTime.now();
      syncStatus = 'Isi token server dulu, lalu sinkronkan lagi.';
      syncPending = true;
      notifyListeners();
      return syncStatus;
    }
    if (syncBusy) return syncStatus;
    syncBusy = true;
    _syncChecking = false;
    syncStatus = 'Menyinkronkan...';
    notifyListeners();
    try {
      final String? localEncoded = exportEventBackup();
      if (localEncoded == null) {
        throw const SyncException('Tidak ada acara aktif.');
      }
      Map<String, dynamic> local =
          jsonDecode(localEncoded) as Map<String, dynamic>;
      final RemoteEventState? remote =
          await _syncClient.fetchState(committee.id);
      int baseRevision = remote?.revision ?? 0;
      if (remote != null) {
        final MergeResult merged = mergeEventStates(local, remote.state);
        if (merged.financeConflicts > 0) {
          syncStatus = 'Konflik keuangan (${merged.financeConflicts} data): '
              'tidak ditimpa otomatis. Samakan manual bersama '
              'bendahara, lalu sinkronkan lagi.';
          syncConnected = true;
          syncLastCheckedAt = DateTime.now();
          _syncConflict = true;
          syncPending = true;
          syncBusy = false;
          notifyListeners();
          return syncStatus;
        }
        local = merged.state;
        _applySyncedState(local, committee.id);
      }
      final int revision = await _syncClient.pushState(
        committee.id,
        baseRevision: baseRevision,
        state: local,
        clientId: currentUserName.isEmpty ? 'perangkat' : currentUserName,
      );
      _syncRevisions[committee.id] = revision;
      syncConnected = true;
      syncLastCheckedAt = DateTime.now();
      _syncConflict = false;
      syncPending = false;
      syncLastAt = DateTime.now();
      syncStatus = 'Tersinkron (revisi $revision)';
      _persistIntegrationSettings();
      _persistGroupState();
    } on SyncConflictException {
      syncConnected = true;
      syncLastCheckedAt = DateTime.now();
      _syncConflict = true;
      syncStatus = 'Server berubah saat sinkron; coba lagi.';
      syncPending = true;
    } on Object catch (error) {
      syncConnected = false;
      syncLastCheckedAt = DateTime.now();
      syncStatus = 'Offline/gagal: perubahan di antrean. $error';
      syncPending = true;
    }
    syncBusy = false;
    notifyListeners();
    return syncStatus;
  }

  void _applySyncedState(Map<String, dynamic> state, String committeeId) {
    List<Map<String, dynamic>> rows(String key) =>
        (state[key] as List<dynamic>? ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .toList();
    final Map<String, dynamic> committeeJson =
        state['committee'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final Committee merged = Committee.fromJson(committeeJson);
    // Password keuangan perangkat ini dipertahankan; tidak pernah
    // datang dari server.
    final Committee? current = activeCommittee;
    if (current != null) {
      merged.financePasswordSalt = current.financePasswordSalt;
      merged.financePasswordHash = current.financePasswordHash;
      merged.financePasswordIterations = current.financePasswordIterations;
    }
    final int index =
        committees.indexWhere((Committee c) => c.id == committeeId);
    if (index >= 0) committees[index] = merged;
    void replace<T>(
      List<T> target,
      String key,
      T Function(Map<String, dynamic>) fromJson,
      String? Function(T) owner,
    ) {
      target.removeWhere((T item) => owner(item) == committeeId);
      target.addAll(rows(key).map(fromJson));
    }

    replace<Team>(teams, 'teams', Team.fromJson, (Team t) => t.committeeId);
    replace<ScheduleItem>(
      schedules,
      'schedules',
      ScheduleItem.fromJson,
      (ScheduleItem e) => e.committeeId,
    );
    replace<TaskItem>(
      tasks,
      'tasks',
      TaskItem.fromJson,
      (TaskItem e) => e.committeeId,
    );
    replace<TransactionItem>(
      transactions,
      'transactions',
      TransactionItem.fromJson,
      (TransactionItem e) => e.committeeId,
    );
    replace<AiProposal>(
      aiProposals,
      'aiProposals',
      AiProposal.fromJson,
      (AiProposal e) => e.committeeId,
    );
    // Pesan diskusi baru dari anggota lain yang tiba lewat server
    // dibuatkan notifikasi, agar lonceng Diskusi/Notifikasi ber-badge.
    // Pesan sendiri tidak menotifikasi diri sendiri.
    final Set<String> knownDiscussionIds = discussions
        .where((DiscussionMessage e) => e.committeeId == committeeId)
        .map((DiscussionMessage e) => e.id)
        .toSet();
    replace<DiscussionMessage>(
      discussions,
      'discussions',
      DiscussionMessage.fromJson,
      (DiscussionMessage e) => e.committeeId,
    );
    if (notificationsEnabled) {
      for (final DiscussionMessage message in discussions.where(
        (DiscussionMessage e) =>
            e.committeeId == committeeId &&
            !knownDiscussionIds.contains(e.id) &&
            e.author.trim().toLowerCase() != actorName.trim().toLowerCase(),
      )) {
        notifications.insert(
          0,
          AppNotification(
            id: _nextId('notif-diskusi'),
            title: strings.t(
              'Pesan diskusi baru dari ${message.author}',
              'New discussion message from ${message.author}',
            ),
            body: message.body,
            date: message.createdAt,
            kind: NotifKind.diskusi,
            committeeId: committeeId,
          ),
        );
      }
    }
    financeAuditLog.removeWhere(
      (FinanceAuditEntry e) => e.committeeId == committeeId,
    );
    financeAuditLog.addAll(
      rows('auditLog').map(FinanceAuditEntry.fromJson),
    );
  }

  void _queueSync() {
    if (!realtimeEnabled) return;
    syncPending = true;
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(seconds: 5), () {
      unawaited(syncNow());
    });
  }

  int _seq = 0;
  String _nextId(String prefix) => '$prefix-${++_seq}';

  // Pilihan aksen memakai rona cukup gelap agar teks putih di atasnya
  // tetap kontras; biru kepercayaan adalah bawaan.
  static const List<Color> accentChoices = <Color>[
    Color(0xFF2563EB), // biru kepercayaan
    Color(0xFF0F766E), // teal
    Color(0xFF7C3AED), // ungu
    Color(0xFFBE185D), // pink gelap
    Color(0xFFC2410C), // oranye gelap
    Color(0xFF15803D), // hijau gelap
  ];

  static const List<Color> teamColors = <Color>[
    Color(0xFF0F766E),
    Color(0xFF2563EB),
    Color(0xFF7C3AED),
    Color(0xFFDB2777),
    Color(0xFFEA580C),
    Color(0xFF0891B2),
  ];

  // ---------------------------------------------------------------------------
  // Turunan / ringkasan
  // ---------------------------------------------------------------------------

  Team? teamById(String id) {
    for (final Team team in teams) {
      if (team.id == id) {
        return team;
      }
    }
    return null;
  }

  String teamName(String id) => teamById(id)?.name ?? 'Tanpa Tim';

  // Isolasi multi-acara: tampilan & ringkasan hanya data panitia aktif.
  // Data contoh bertanda panitia contoh, jadi tidak mencemari acara nyata.
  bool _inActive(String? committeeId) => activeCommittee == null
      ? committeeId == null
      : committeeId == activeCommittee!.id;

  List<Team> get activeTeams =>
      teams.where((Team t) => _inActive(t.committeeId)).toList();
  List<ScheduleItem> get activeSchedules =>
      schedules.where((ScheduleItem e) => _inActive(e.committeeId)).toList();
  List<TaskItem> get activeTasks =>
      tasks.where((TaskItem e) => _inActive(e.committeeId)).toList();
  List<TransactionItem> get activeTransactions => transactions
      .where((TransactionItem e) => _inActive(e.committeeId))
      .toList();
  List<AppNotification> get activeNotifications => notifications
      .where((AppNotification e) => _inActive(e.committeeId))
      .toList();

  /// Pesan Diskusi acara aktif, lama ke baru seperti percakapan.
  List<DiscussionMessage> get activeDiscussionMessages {
    final List<DiscussionMessage> result = discussions
        .where((DiscussionMessage e) => _inActive(e.committeeId))
        .toList()
      ..sort(
        (DiscussionMessage a, DiscussionMessage b) =>
            a.createdAt.compareTo(b.createdAt),
      );
    return result;
  }

  List<AiProposal> get activeAiProposals =>
      aiProposals.where((AiProposal e) => _inActive(e.committeeId)).toList();
  List<FinanceAuditEntry> get activeAuditLog => financeAuditLog
      .where((FinanceAuditEntry e) => _inActive(e.committeeId))
      .toList();

  /// Nama pelaku sebenarnya untuk audit & kolom Dicatat Oleh.
  String get actorName => currentUserName.trim().isNotEmpty
      ? currentUserName.trim()
      : (actingPosition?.personName ?? 'Pengguna');

  /// Acara yang sudah ditutup terkunci read-only.
  bool get activeEventLocked => activeCommittee?.isClosed ?? false;

  String get eventLockedReason =>
      'Acara sudah ditutup dan datanya terkunci. Ketua dapat membuka '
      'kembali dari kartu Penutupan Acara bila ada revisi resmi.';

  int get balance {
    int total = 0;
    for (final TransactionItem t in activeTransactions) {
      total += t.isIncome ? t.amount : -t.amount;
    }
    return total;
  }

  int incomeInMonth(DateTime month) => _sumMonth(month, true);
  int expenseInMonth(DateTime month) => _sumMonth(month, false);

  int _sumMonth(DateTime month, bool income) {
    int total = 0;
    for (final TransactionItem t in activeTransactions) {
      if (t.isIncome == income &&
          t.date.year == month.year &&
          t.date.month == month.month) {
        total += t.amount;
      }
    }
    return total;
  }

  /// Arus kas 6 bulan terakhir (termasuk bulan ini), urut lama -> baru.
  List<({DateTime month, int income, int expense})> get cashflow6Months {
    final DateTime now = DateTime.now();
    return List<({DateTime month, int income, int expense})>.generate(6, (
      int i,
    ) {
      final DateTime month = DateTime(now.year, now.month - (5 - i));
      return (
        month: month,
        income: incomeInMonth(month),
        expense: expenseInMonth(month),
      );
    });
  }

  /// Total pengeluaran per kategori, urut terbesar.
  List<({String category, int total})> get expenseByCategory {
    final Map<String, int> map = <String, int>{};
    for (final TransactionItem t in activeTransactions) {
      if (!t.isIncome) {
        map[t.category] = (map[t.category] ?? 0) + t.amount;
      }
    }
    final List<({String category, int total})> result = map.entries
        .map((MapEntry<String, int> e) => (category: e.key, total: e.value))
        .toList()
      ..sort((a, b) => b.total.compareTo(a.total));
    return result;
  }

  List<ScheduleItem> get todaySchedules {
    final DateTime now = DateTime.now();
    final List<ScheduleItem> result = activeSchedules
        .where((ScheduleItem s) => isSameDay(s.date, now))
        .toList()
      ..sort((a, b) => a.startHour.compareTo(b.startHour));
    return result;
  }

  List<ScheduleItem> get upcomingSchedules {
    final DateTime now = DateTime.now();
    final DateTime start = DateTime(now.year, now.month, now.day);
    final List<ScheduleItem> result = activeSchedules
        .where((ScheduleItem s) => !s.date.isBefore(start))
        .toList()
      ..sort((a, b) => a.startDateTime.compareTo(b.startDateTime));
    return result;
  }

  /// Tugas belum selesai, paling mendesak (tenggat terdekat) di depan.
  List<TaskItem> get urgentTasks {
    final List<TaskItem> result = activeTasks
        .where((TaskItem t) => t.status != TaskStatus.done)
        .toList()
      ..sort((a, b) => a.due.compareTo(b.due));
    return result;
  }

  double get taskProgress {
    final List<TaskItem> items = activeTasks;
    if (items.isEmpty) {
      return 0;
    }
    final int done =
        items.where((TaskItem t) => t.status == TaskStatus.done).length;
    return done / items.length;
  }

  int get unreadNotifications =>
      activeNotifications.where((AppNotification n) => !n.read).length;

  /// Jumlah pemberitahuan diskusi belum dibaca untuk badge lonceng
  /// di halaman Diskusi dan menu Diskusi.
  int get unreadDiscussionNotifications => activeNotifications
      .where(
        (AppNotification n) => !n.read && n.kind == NotifKind.diskusi,
      )
      .length;

  // ---------------------------------------------------------------------------
  // Panitia & peran akses
  // ---------------------------------------------------------------------------

  Committee? get activeCommittee {
    for (final Committee c in committees) {
      if (c.id == activeCommitteeId) return c;
    }
    return committees.isEmpty ? null : committees.first;
  }

  /// Jabatan yang sedang diperankan pengguna pada panitia aktif.
  Position? get actingPosition =>
      activeCommittee?.positionById(actingPositionId) ?? activeCommittee?.chair;

  CommitteeRole? get actingRole => actingPosition?.role;

  /// Bendahara adalah pemilik utama keuangan. Ketua menunjuk Bendahara;
  /// Bendahara memilih editor keuangan lain. Ketua tidak otomatis bisa
  /// mengedit keuangan kecuali dipilih Bendahara.
  bool get hasFinancePermission => actingPosition?.mayEditFinance ?? false;

  bool get isFinanceUnlocked =>
      financeUnlockedUntil != null && _now().isBefore(financeUnlockedUntil!);

  /// Mengedit keuangan mensyaratkan izin Bendahara/editor DAN sesi
  /// keuangan yang sudah dibuka manusia dengan password.
  bool get canEditFinance => hasFinancePermission && isFinanceUnlocked;

  GroupMember? get treasurer => activeCommittee?.treasurer;
  List<GroupMember> get financeEditors =>
      activeCommittee?.financeEditors ?? <GroupMember>[];
  bool get isActingTreasurer => actingRole == CommitteeRole.bendahara;
  bool get hasFinancePassword => activeCommittee?.hasFinancePassword ?? false;

  void _auditFinance(String action, String result, {String detail = ''}) {
    financeAuditLog.insert(
      0,
      FinanceAuditEntry(
        at: _now(),
        actor: actorName,
        action: action,
        result: result,
        committeeId: activeCommittee?.id,
        detail: detail,
      ),
    );
    if (financeAuditLog.length > 500) {
      financeAuditLog.removeRange(500, financeAuditLog.length);
    }
  }

  /// Catat ekspor dokumen ke audit (dipanggil UI sesudah unduh berhasil).
  void recordExportAudit(String documentName) {
    _auditFinance('ekspor_dokumen', 'berhasil', detail: documentName);
    _persistGroupState();
    notifyListeners();
  }

  /// Password keuangan dibuat Ketua saat pertama membuat project acara.
  /// Bendahara/tim keuangan memakai password itu untuk membuka sesi.
  String? setupFinancePassword({
    required String chairPassword,
    required String chairConfirmation,
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null) return 'Grup belum tersedia.';
    if (committee.hasFinancePassword) {
      return 'Password keuangan sudah dibuat Ketua. Gunakan ganti password.';
    }
    if (actingRole != CommitteeRole.ketua) {
      return 'Password keuangan hanya dibuat oleh Ketua saat membuat '
          'project acara.';
    }
    final String? strength = validateFinancePasswordStrength(chairPassword);
    if (strength != null) return strength;
    if (chairPassword != chairConfirmation) {
      return 'Konfirmasi password Ketua tidak sama.';
    }
    final FinancePasswordHash hashed = hashFinancePassword(chairPassword);
    committee
      ..financePasswordSalt = hashed.saltBase64
      ..financePasswordHash = hashed.hashBase64
      ..financePasswordIterations = hashed.iterations;
    _auditFinance('setup_password_keuangan', 'berhasil');
    _persistGroupState();
    notifyListeners();
    return null;
  }

  /// Buka sesi keuangan 10 menit. Hanya Bendahara/editor berizin;
  /// mengetahui password saja tidak cukup tanpa izin Bendahara.
  String? unlockFinance(String password) {
    final Committee? committee = activeCommittee;
    if (committee == null || !committee.hasFinancePassword) {
      return 'Password keuangan belum dibuat Ketua.';
    }
    if (!hasFinancePermission) {
      _auditFinance('buka_kunci_keuangan', 'ditolak_tanpa_izin_editor');
      _persistGroupState();
      return 'Anda belum diberi izin editor oleh Bendahara. '
          'Mengetahui password saja tidak cukup.';
    }
    if (financeLockoutUntil != null && _now().isBefore(financeLockoutUntil!)) {
      final int seconds = financeLockoutUntil!.difference(_now()).inSeconds + 1;
      return 'Terlalu banyak percobaan salah. Coba lagi dalam '
          '$seconds detik.';
    }
    final bool valid = verifyFinancePassword(
      password,
      saltBase64: committee.financePasswordSalt,
      hashBase64: committee.financePasswordHash,
      iterations: committee.financePasswordIterations,
    );
    if (!valid) {
      _financeFailedAttempts++;
      _auditFinance('buka_kunci_keuangan', 'password_salah');
      if (_financeFailedAttempts >= 5) {
        _financeLockoutCount++;
        final int minutes = switch (_financeLockoutCount) {
          1 => 1,
          2 => 5,
          _ => 15,
        };
        financeLockoutUntil = _now().add(Duration(minutes: minutes));
        _financeFailedAttempts = 0;
        _auditFinance('buka_kunci_keuangan', 'terkunci_sementara');
        _persistGroupState();
        notifyListeners();
        return 'Password salah. Keuangan terkunci sementara selama '
            '$minutes menit.';
      }
      _persistGroupState();
      notifyListeners();
      return 'Password keuangan salah. Periksa kembali dan coba lagi.';
    }
    _financeFailedAttempts = 0;
    financeLockoutUntil = null;
    financeUnlockedUntil = _now().add(const Duration(minutes: 10));
    _auditFinance('buka_kunci_keuangan', 'berhasil');
    _persistGroupState();
    notifyListeners();
    return null;
  }

  void lockFinanceNow() {
    if (financeUnlockedUntil != null) {
      _auditFinance('kunci_keuangan', 'manual');
    }
    financeUnlockedUntil = null;
    _persistGroupState();
    notifyListeners();
  }

  /// Ganti password oleh Ketua dengan password lama + konfirmasi baru.
  String? changeFinancePassword({
    required String oldPassword,
    required String newPassword,
    required String newConfirmation,
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null || !committee.hasFinancePassword) {
      return 'Password keuangan belum dibuat.';
    }
    if (actingRole != CommitteeRole.ketua) {
      return 'Password keuangan hanya diganti oleh Ketua.';
    }
    if (!verifyFinancePassword(
      oldPassword,
      saltBase64: committee.financePasswordSalt,
      hashBase64: committee.financePasswordHash,
      iterations: committee.financePasswordIterations,
    )) {
      _auditFinance('ganti_password_keuangan', 'password_lama_salah');
      _persistGroupState();
      return 'Password lama salah.';
    }
    final String? strength = validateFinancePasswordStrength(newPassword);
    if (strength != null) return strength;
    if (newPassword != newConfirmation) {
      return 'Konfirmasi password baru tidak sama.';
    }
    final FinancePasswordHash hashed = hashFinancePassword(newPassword);
    committee
      ..financePasswordSalt = hashed.saltBase64
      ..financePasswordHash = hashed.hashBase64
      ..financePasswordIterations = hashed.iterations;
    financeUnlockedUntil = null;
    _auditFinance('ganti_password_keuangan', 'berhasil');
    _persistGroupState();
    notifyListeners();
    return null;
  }

  /// Reset password oleh Ketua: wajib password lama + konfirmasi
  /// eksplisit, agar pemegang perangkat tidak dapat mengambil alih
  /// keuangan hanya dengan mengganti peran lokal.
  String? resetFinancePassword({
    required String oldPassword,
    required String newPassword,
    required String newConfirmation,
    required bool chairConfirmed,
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null) return 'Grup belum tersedia.';
    if (!chairConfirmed) {
      return 'Reset password wajib dikonfirmasi Ketua.';
    }
    if (actingRole != CommitteeRole.ketua) {
      return 'Reset password hanya dilakukan Ketua.';
    }
    if (committee.hasFinancePassword &&
        !verifyFinancePassword(
          oldPassword,
          saltBase64: committee.financePasswordSalt,
          hashBase64: committee.financePasswordHash,
          iterations: committee.financePasswordIterations,
        )) {
      _auditFinance('reset_password_keuangan', 'password_lama_salah');
      _persistGroupState();
      return 'Password lama salah. Reset ditolak.';
    }
    final String? strength = validateFinancePasswordStrength(newPassword);
    if (strength != null) return strength;
    if (newPassword != newConfirmation) {
      return 'Konfirmasi password baru tidak sama.';
    }
    final FinancePasswordHash hashed = hashFinancePassword(newPassword);
    committee
      ..financePasswordSalt = hashed.saltBase64
      ..financePasswordHash = hashed.hashBase64
      ..financePasswordIterations = hashed.iterations;
    financeUnlockedUntil = null;
    _financeFailedAttempts = 0;
    financeLockoutUntil = null;
    _auditFinance('reset_password_keuangan', 'berhasil_ketua');
    _persistGroupState();
    notifyListeners();
    return null;
  }

  /// Jadwal: hanya Koordinator atau Ketua.
  bool get canEditSchedule => actingPosition?.mayEditSchedule ?? false;

  String get financeLockReason {
    final String name = treasurer?.profileName ?? 'Bendahara';
    if (!hasFinancePassword) {
      return 'Password keuangan belum dibuat. Ketua membuatnya saat '
          'membuat project acara, lalu memberikannya hanya kepada '
          'Bendahara/tim keuangan.';
    }
    if (hasFinancePermission && !isFinanceUnlocked) {
      return 'Keuangan terkunci. Bendahara/editor perlu memasukkan '
          'password keuangan untuk membuka sesi edit 10 menit.';
    }
    return 'Terkunci: keuangan dikelola Bendahara ($name) dan editor '
        'yang dipilih Bendahara, sesudah password keuangan dimasukkan. '
        'Ketua menunjuk Bendahara, tetapi tidak otomatis dapat '
        'mengedit keuangan.';
  }

  String get scheduleLockReason =>
      'Terkunci: jadwal berasal dari Koordinator (atau Ketua). Anggota '
      'lain hanya dapat melihat jadwal.';

  /// Anggota pengguna ini pada grup aktif, bila sudah bergabung.
  GroupMember? get currentMember =>
      activeCommittee?.memberById(currentMemberIds[activeCommittee?.id]);

  GroupMember? memberForCommittee(Committee committee) =>
      committee.memberById(currentMemberIds[committee.id]);

  bool isCurrentMember(Committee committee, GroupMember member) =>
      currentMemberIds[committee.id] == member.id;

  String _uniqueInviteCode({String? exceptCommitteeId}) {
    String code = generateInviteCode();
    while (committees.any(
      (Committee c) => c.id != exceptCommitteeId && c.inviteCode == code,
    )) {
      code = generateInviteCode();
    }
    return code;
  }

  GroupMember _ensureCurrentMember(
    Committee committee,
    Position position,
    String profileName,
  ) {
    GroupMember? member = committee.memberById(currentMemberIds[committee.id]);
    member ??= committee.members
        .where((GroupMember m) => m.positionId == position.id)
        .firstOrNull;
    if (member == null) {
      member = GroupMember(
        id: _nextId('anggota'),
        profileName: profileName,
        role: position.role,
        positionId: position.id,
        positionTitle: position.title,
        canEditFinance: position.canEditFinance,
        isOnline: true,
      );
      committee.members.add(member);
    } else {
      member
        ..profileName = profileName
        ..role = position.role
        ..positionId = position.id
        ..positionTitle = position.title
        ..canEditFinance = position.canEditFinance
        ..isOnline = true;
    }
    currentMemberIds[committee.id] = member.id;
    return member;
  }

  Position _syncMemberPosition(Committee committee, GroupMember member) {
    Position? position = committee.positionById(member.positionId);
    // Bila node saat ini generik (hasil bergabung sebagai Anggota)
    // dan ada placeholder "Belum diisi" yang cocok dengan jabatan
    // baru, klaim placeholder itu dan hapus node generik agar pohon
    // tidak menggandakan orang.
    if (position != null &&
        member.role != CommitteeRole.anggota &&
        position.role == CommitteeRole.anggota) {
      final Position? placeholder = committee.positions
          .where(
            (Position p) =>
                p.personName.trim().toLowerCase() == 'belum diisi' &&
                p.role == member.role &&
                (member.division.trim().isEmpty ||
                    p.division.trim().toLowerCase() ==
                        member.division.trim().toLowerCase()) &&
                !committee.members.any(
                  (GroupMember m) => m.positionId == p.id && m.id != member.id,
                ),
          )
          .firstOrNull;
      if (placeholder != null) {
        for (final Position child in committee.positions) {
          if (child.parentId == position.id) {
            child.parentId = placeholder.id;
          }
        }
        committee.positions.remove(position);
        position = placeholder;
      }
    }
    position ??= committee.positions
        .where(
          (Position p) =>
              p.personName.toLowerCase() == member.profileName.toLowerCase() &&
              p.role == member.role,
        )
        .firstOrNull;
    // Klaim node placeholder "Belum diisi" yang sesuai peran/divisi agar
    // pohon tidak menggandakan orang (temuan uji studi kasus).
    if (position == null) {
      final List<Position> placeholders = committee.positions
          .where(
            (Position p) =>
                p.personName.trim().toLowerCase() == 'belum diisi' &&
                p.role == member.role &&
                !committee.members.any(
                  (GroupMember m) => m.positionId == p.id && m.id != member.id,
                ),
          )
          .toList();
      position = placeholders
              .where(
                (Position p) =>
                    member.division.trim().isNotEmpty &&
                    p.division.trim().toLowerCase() ==
                        member.division.trim().toLowerCase(),
              )
              .firstOrNull ??
          placeholders
              .where((Position p) => p.division.trim().isEmpty)
              .firstOrNull ??
          (member.role == CommitteeRole.anggota
              ? null
              : placeholders.firstOrNull);
    }
    if (position == null) {
      final Position? chair = committee.chair;
      position = Position(
        id: _nextId('jabatan'),
        title: member.jabatanLabel,
        personName: member.profileName,
        role: member.role,
        parentId: member.role == CommitteeRole.ketua ? null : chair?.id,
        description: member.role.description,
        canEditFinance: member.canEditFinance,
      );
      committee.positions.add(position);
    } else {
      position
        ..personName = member.profileName
        ..role = member.role
        ..canEditFinance = member.canEditFinance;
      if (member.division.trim().isNotEmpty) {
        position.division = member.division.trim();
      }
      if (member.positionTitle.trim().isNotEmpty &&
          member.positionTitle.trim() != member.role.label) {
        position.title = member.positionTitle.trim();
      }
      if (member.role == CommitteeRole.ketua) position.parentId = null;
    }
    member
      ..positionId = position.id
      ..positionTitle = position.title;
    return position;
  }

  /// Divisi yang mempunyai anggota/tugas/usulan tetapi belum ada
  /// ketua divisinya — memicu alert untuk Ketua Panitia.
  List<String> divisionsWithoutHead(Committee committee) {
    final Map<String, String> divisions = <String, String>{};
    void note(String division) {
      final String value = division.trim();
      if (value.isNotEmpty) divisions[value.toLowerCase()] = value;
    }

    for (final GroupMember member in committee.members) {
      note(member.division);
    }
    for (final TaskItem task in tasks) {
      if (task.committeeId == committee.id) {
        note(committee.positionById(task.positionId)?.division ?? '');
      }
    }
    for (final AiProposal proposal in aiProposals) {
      if (proposal.committeeId == committee.id && proposal.isPending) {
        note(proposal.division);
      }
    }
    bool hasHead(String key) {
      for (final GroupMember member in committee.members) {
        if (member.role == CommitteeRole.koordinator &&
            member.division.trim().toLowerCase() == key) {
          return true;
        }
      }
      for (final Position position in committee.positions) {
        if (position.role == CommitteeRole.koordinator &&
            position.division.trim().toLowerCase() == key &&
            position.personName.trim().toLowerCase() != 'belum diisi') {
          return true;
        }
      }
      return false;
    }

    return <String>[
      for (final MapEntry<String, String> entry in divisions.entries)
        if (!hasHead(entry.key)) entry.value,
    ]..sort();
  }

  void _notifyMissingDivisionHeads(Committee committee) {
    final List<String> missing = divisionsWithoutHead(committee);
    if (missing.isEmpty) return;
    _notify(
      'Alert: divisi belum ada ketua divisinya',
      'Divisi ${missing.join(', ')} mempunyai anggota/tugas tetapi '
          'belum ada ketua divisi. Ketua Panitia perlu menunjuknya '
          'dari halaman Panitia.',
      NotifKind.sistem,
    );
  }

  /// Bangun ulang pohon otomatis dari akun anggota: tiap akun yang
  /// join dan diberi jabatan/divisi langsung berada di cabang yang
  /// benar tanpa menggambar pohon manual.
  void rebuildTreeFromMembers(Committee committee) {
    for (final GroupMember member in committee.sortedMembers) {
      _syncMemberPosition(committee, member);
    }
    Position? chair;
    Position? wakil;
    for (final Position position in committee.positions) {
      if (position.role == CommitteeRole.ketua) chair ??= position;
      if (position.role == CommitteeRole.wakilKetua) wakil ??= position;
    }
    Position? headOf(String division, String exceptId) {
      for (final GroupMember member in committee.members) {
        if (member.id != exceptId &&
            member.role == CommitteeRole.koordinator &&
            member.division.trim().toLowerCase() ==
                division.trim().toLowerCase()) {
          return committee.positionById(member.positionId);
        }
      }
      return null;
    }

    for (final GroupMember member in committee.members) {
      final Position? position = committee.positionById(member.positionId);
      if (position == null) continue;
      position
        ..personName = member.profileName
        ..role = member.role
        ..division = member.division.trim();
      switch (member.role) {
        case CommitteeRole.ketua:
          position.parentId = null;
        case CommitteeRole.wakilKetua:
        case CommitteeRole.sekretaris:
        case CommitteeRole.bendahara:
          position.parentId = chair?.id == position.id ? null : chair?.id;
        case CommitteeRole.koordinator:
          position.parentId = wakil?.id ?? chair?.id;
        case CommitteeRole.anggota:
          position.parentId = member.division.trim().isEmpty
              ? chair?.id
              : headOf(member.division, member.id)?.id ??
                  wakil?.id ??
                  chair?.id;
      }
      if (position.parentId == position.id) position.parentId = chair?.id;
    }
  }

  /// Ketua menunjuk ketua divisi dari anggota divisi tersebut;
  /// alert divisi tanpa ketua hilang otomatis sesudahnya.
  bool appointDivisionHead({
    required String memberId,
    required String division,
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        !_canManageGroup(committee)) {
      return false;
    }
    final GroupMember? member = committee.memberById(memberId);
    if (member == null || division.trim().isEmpty) return false;
    member
      ..role = CommitteeRole.koordinator
      ..division = division.trim()
      ..positionTitle = 'Koordinator ${division.trim()}';
    _syncMemberPosition(committee, member);
    rebuildTreeFromMembers(committee);
    _notify(
      'Ketua divisi ditunjuk',
      '${member.profileName} kini Ketua Divisi ${division.trim()}.',
      NotifKind.sistem,
    );
    _persistGroupState();
    notifyListeners();
    return true;
  }

  void _enterGroupSession(
    Committee committee,
    GroupMember member, {
    required String profileName,
  }) {
    final Position position = _syncMemberPosition(committee, member);
    profileName = profileName.trim();
    this.profileName = profileName;
    currentUserName = profileName;
    currentMemberIds[committee.id] = member.id;
    member
      ..profileName = profileName
      ..isOnline = true;
    position.personName = profileName;
    activeCommitteeId = committee.id;
    actingPositionId = position.id;
    loggedIn = true;
    onboardingDone = true;
    onboardingRequested = false;
    _persist((SharedPreferences prefs) async {
      await prefs.setString(_kProfileName, profileName);
      await prefs.setBool(_kOnboardingDone, true);
    });
    _persistGroupState();
  }

  /// Gabung ke grup lokal dengan kode invite. Nama diambil dari profil;
  /// parameter [name] hanya dipakai bila profil belum mempunyai nama.
  JoinGroupResult joinGroupWithCode(String code, {String? name}) {
    final String normalized = normalizeInviteCode(code);
    Committee? committee;
    for (final Committee candidate in committees) {
      if (candidate.inviteCode == normalized) {
        committee = candidate;
        break;
      }
    }
    if (!isValidInviteCode(normalized) || committee == null) {
      return const JoinGroupResult(
        status: JoinGroupStatus.invalidCode,
        message: 'Kode invite tidak ditemukan. Periksa kembali huruf '
            'dan angkanya, lalu coba lagi.',
      );
    }
    final String profile = (name?.trim().isNotEmpty ?? false)
        ? name!.trim()
        : (profileName.trim().isNotEmpty
            ? profileName.trim()
            : currentUserName.trim());
    if (profile.isEmpty) {
      return JoinGroupResult(
        status: JoinGroupStatus.nameRequired,
        message: 'Isi nama profil Anda dulu agar anggota grup tahu '
            'siapa yang bergabung.',
        committee: committee,
      );
    }

    GroupMember? existing = committee.memberById(
      currentMemberIds[committee.id],
    );
    existing ??= committee.members
        .where(
          (GroupMember m) =>
              m.profileName.trim().toLowerCase() == profile.toLowerCase(),
        )
        .firstOrNull;
    if (existing != null) {
      _enterGroupSession(committee, existing, profileName: profile);
      notifyListeners();
      return JoinGroupResult(
        status: JoinGroupStatus.alreadyMember,
        message: 'Anda sudah tergabung di ${committee.name}.',
        committee: committee,
        member: existing,
      );
    }

    Position? position;
    for (final Position candidate in committee.positions) {
      if (candidate.role == CommitteeRole.anggota &&
          candidate.personName.trim().toLowerCase() == 'belum diisi') {
        position = candidate;
        break;
      }
    }
    position ??= Position(
      id: _nextId('jabatan'),
      title: 'Anggota',
      personName: profile,
      role: CommitteeRole.anggota,
      parentId: committee.chair?.id,
      description: CommitteeRole.anggota.description,
    );
    if (!committee.positions.contains(position)) {
      committee.positions.add(position);
    }
    position.personName = profile;
    final GroupMember member = GroupMember(
      id: _nextId('anggota'),
      profileName: profile,
      role: CommitteeRole.anggota,
      positionId: position.id,
      positionTitle: position.title,
      isOnline: true,
    );
    committee.members.add(member);
    _enterGroupSession(committee, member, profileName: profile);
    rebuildTreeFromMembers(committee);
    _notifyMissingDivisionHeads(committee);
    _notify(
      'Anggota baru bergabung',
      '$profile bergabung ke ${committee.name} sebagai Anggota.',
      NotifKind.sistem,
    );
    notifyListeners();
    return JoinGroupResult(
      status: JoinGroupStatus.joined,
      message: 'Selamat datang di ${committee.name}, $profile!',
      committee: committee,
      member: member,
    );
  }

  bool _canManageGroup(Committee committee) {
    final GroupMember? member = memberForCommittee(committee);
    if (member?.role == CommitteeRole.ketua) return true;
    return committee.id == activeCommittee?.id &&
        actingRole == CommitteeRole.ketua;
  }

  /// Buat kode invite baru. Hanya Ketua; kode lama langsung tidak berlaku.
  String? resetInviteCode(String committeeId) {
    Committee? committee;
    for (final Committee candidate in committees) {
      if (candidate.id == committeeId) committee = candidate;
    }
    if (committee == null || !_canManageGroup(committee)) return null;
    committee.inviteCode = _uniqueInviteCode(exceptCommitteeId: committee.id);
    _persistGroupState();
    notifyListeners();
    return committee.inviteCode;
  }

  /// Ketua mengubah status jabatan anggota grup aktif, termasuk
  /// menunjuk Bendahara. Editor keuangan ditentukan Bendahara sendiri,
  /// bukan Ketua.
  /// Mengembalikan false bila bukan Ketua atau mencoba menurunkan diri
  /// sendiri dari Ketua (gunakan penyerahan Ketua ke anggota lain).
  bool updateGroupMember({
    required String memberId,
    required CommitteeRole role,
    String? division,
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        !_canManageGroup(committee)) {
      return false;
    }
    final GroupMember? member = committee.memberById(memberId);
    if (member == null) return false;
    final bool isSelf = isCurrentMember(committee, member);
    if (isSelf &&
        member.role == CommitteeRole.ketua &&
        role != CommitteeRole.ketua) {
      return false;
    }

    final bool treasurerChanges = (role == CommitteeRole.bendahara &&
            member.role != CommitteeRole.bendahara) ||
        (member.role == CommitteeRole.bendahara &&
            role != CommitteeRole.bendahara);
    if (role == CommitteeRole.bendahara &&
        member.role != CommitteeRole.bendahara) {
      // Satu Bendahara utama: Bendahara lama kembali menjadi Anggota,
      // dan daftar editor dikosongkan agar Bendahara baru memilih sendiri.
      for (final GroupMember other in committee.members) {
        if (other.id != member.id && other.role == CommitteeRole.bendahara) {
          other
            ..role = CommitteeRole.anggota
            ..positionTitle = 'Anggota'
            ..canEditFinance = false;
          _syncMemberPosition(committee, other);
        }
      }
    }
    if (treasurerChanges) {
      for (final GroupMember other in committee.members) {
        other.canEditFinance = false;
        final Position? otherPosition = committee.positionById(
          other.positionId,
        );
        if (otherPosition != null) otherPosition.canEditFinance = false;
      }
    }
    if (role == CommitteeRole.ketua && member.role != CommitteeRole.ketua) {
      for (final GroupMember other in committee.members) {
        if (other.id != member.id && other.role == CommitteeRole.ketua) {
          other
            ..role = CommitteeRole.wakilKetua
            ..positionTitle = 'Wakil Ketua';
          _syncMemberPosition(committee, other);
        }
      }
    }
    final Set<String> genericTitles = <String>{
      for (final CommitteeRole r in CommitteeRole.values) r.label,
      'Anggota Acara',
      'Anggota Perlengkapan',
      'Anggota Humas',
    };
    member
      ..role = role
      ..division = division?.trim() ?? member.division
      ..canEditFinance =
          role == CommitteeRole.bendahara ? false : member.canEditFinance;
    if (member.positionTitle.trim().isEmpty ||
        genericTitles.contains(member.positionTitle.trim()) ||
        member.positionTitle.trim().startsWith('Koordinator ') ||
        member.positionTitle.trim().startsWith('Anggota ')) {
      member.positionTitle = switch (role) {
        CommitteeRole.koordinator => member.division.trim().isEmpty
            ? role.label
            : 'Koordinator ${member.division.trim()}',
        CommitteeRole.anggota => member.division.trim().isEmpty
            ? role.label
            : 'Anggota ${member.division.trim()}',
        _ => role.label,
      };
    }
    final Position position = _syncMemberPosition(committee, member);
    if (role == CommitteeRole.ketua) {
      for (final Position other in committee.positions) {
        if (other.id != position.id && other.role == CommitteeRole.wakilKetua) {
          other.parentId = position.id;
        }
      }
    }
    if (isSelf) actingPositionId = position.id;
    rebuildTreeFromMembers(committee);
    _notifyMissingDivisionHeads(committee);
    _notify(
      'Jabatan anggota diperbarui',
      '${member.profileName} kini berstatus ${member.jabatanLabel}'
          '${role == CommitteeRole.bendahara ? ' dan menjadi pemilik utama keuangan' : ''}.',
      NotifKind.sistem,
    );
    _persistGroupState();
    notifyListeners();
    return true;
  }

  void setActiveCommittee(String committeeId) {
    if (activeCommitteeId != committeeId) financeUnlockedUntil = null;
    activeCommitteeId = committeeId;
    actingPositionId = currentMember?.positionId ?? activeCommittee?.chair?.id;
    _persistGroupState();
    notifyListeners();
  }

  void setActingPosition(String positionId) {
    actingPositionId = positionId;
    _persistGroupState();
    notifyListeners();
  }

  /// Buat panitia baru dengan struktur awal otomatis; pembuat menjadi
  /// Ketua dan langsung bertindak sebagai Ketua panitia tersebut.
  Committee createCommittee({
    required String name,
    String eventName = '',
    DateTime? eventDate,
    String chairName = 'Ketua Panitia',
    String financePassword = '',
  }) {
    final Committee committee = Committee(
      id: _nextId('panitia'),
      name: name.trim().isEmpty ? 'Panitia Baru' : name.trim(),
      eventName: eventName.trim(),
      eventDate: eventDate,
      inviteCode: _uniqueInviteCode(),
    );
    final Map<String, String> idByTitle = <String, String>{};
    for (final ({
      String title,
      CommitteeRole role,
      String division,
      String? parentTitle,
    }) spec in defaultStructure()) {
      final Position position = Position(
        id: _nextId('jabatan'),
        title: spec.title,
        personName:
            spec.role == CommitteeRole.ketua ? chairName : 'Belum diisi',
        role: spec.role,
        division: spec.division,
        parentId: spec.parentTitle == null ? null : idByTitle[spec.parentTitle],
        description: spec.role.description,
      );
      idByTitle[spec.title] = position.id;
      committee.positions.add(position);
    }
    // Pagu awal 0: Bendahara menetapkan sesuai skala acara/RAB,
    // bukan angka besar bawaan yang tidak bermakna.
    committee.budgets.addAll(<DivisionBudget>[
      for (final String division in <String>[
        'Acara',
        'Perlengkapan',
        'Humas',
        'Konsumsi',
        'Dokumentasi',
      ])
        DivisionBudget(division: division, limitAmount: 0),
    ]);
    // Ketua membuat password keuangan saat pertama membuat project;
    // hanya hash yang disimpan, password diberikan ke Bendahara.
    if (financePassword.isNotEmpty &&
        validateFinancePasswordStrength(financePassword) == null) {
      final FinancePasswordHash hashed = hashFinancePassword(financePassword);
      committee
        ..financePasswordSalt = hashed.saltBase64
        ..financePasswordHash = hashed.hashBase64
        ..financePasswordIterations = hashed.iterations;
    }
    committees.add(committee);
    activeCommitteeId = committee.id;
    actingPositionId = committee.chair?.id;
    if (committee.chair != null) {
      _ensureCurrentMember(committee, committee.chair!, chairName);
    }
    _notify(
      'Panitia baru',
      'Panitia "${committee.name}" dibuat dengan struktur awal otomatis.',
      NotifKind.sistem,
    );
    _persistGroupState();
    notifyListeners();
    return committee;
  }

  Position? addPosition({
    required String title,
    required String personName,
    required CommitteeRole role,
    String division = '',
    String? parentId,
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null || committee.isClosed || title.trim().isEmpty) {
      return null;
    }
    final Position position = Position(
      id: _nextId('jabatan'),
      title: title.trim(),
      personName: personName.trim().isEmpty ? 'Belum diisi' : personName.trim(),
      role: role,
      division: division.trim(),
      parentId: parentId ?? committee.chair?.id,
      description: role.description,
    );
    committee.positions.add(position);
    _persistGroupState();
    notifyListeners();
    return position;
  }

  void renamePositionPerson(String positionId, String personName) {
    if (activeEventLocked) return;
    final Position? position = activeCommittee?.positionById(positionId);
    if (position == null || personName.trim().isEmpty) return;
    position.personName = personName.trim();
    for (final GroupMember member in activeCommittee!.members) {
      if (member.positionId == position.id) {
        member.profileName = position.personName;
      }
    }
    _persistGroupState();
    notifyListeners();
  }

  /// Hapus jabatan (Ketua/akar tidak dapat dihapus); anak jabatan
  /// dipindah ke atasan jabatan yang dihapus agar pohon tidak putus.
  bool deletePosition(String positionId) {
    final Committee? committee = activeCommittee;
    final Position? position = committee?.positionById(positionId);
    if (committee == null ||
        committee.isClosed ||
        position == null ||
        position.role == CommitteeRole.ketua) {
      return false;
    }
    for (final Position child in committee.positions) {
      if (child.parentId == positionId) child.parentId = position.parentId;
    }
    committee.positions.remove(position);
    for (final GroupMember member in committee.members) {
      if (member.positionId == positionId) {
        member
          ..positionId = null
          ..positionTitle = member.role.label;
      }
    }
    if (actingPositionId == positionId) {
      actingPositionId = committee.chair?.id;
    }
    _persistGroupState();
    notifyListeners();
    return true;
  }

  /// Kembalikan jabatan yang baru dihapus (aksi Urungkan): jabatan
  /// dimasukkan lagi di posisi semula dan anak-anaknya yang sempat
  /// dipindah ke atasan dikembalikan ke bawah jabatan ini.
  void restorePosition(
    Position position,
    int index, {
    List<String> childIds = const <String>[],
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        committee.positionById(position.id) != null) {
      return;
    }
    committee.positions.insert(
      index.clamp(0, committee.positions.length),
      position,
    );
    for (final Position child in committee.positions) {
      if (childIds.contains(child.id)) child.parentId = position.id;
    }
    for (final GroupMember member in committee.members) {
      if (member.profileName == position.personName &&
          member.role == position.role) {
        member
          ..positionId = position.id
          ..positionTitle = position.title;
      }
    }
    _persistGroupState();
    notifyListeners();
  }

  /// Bendahara memilih/mencabut editor keuangan. Ketua tidak dapat
  /// memberi akses ini; Ketua hanya menunjuk siapa Bendahara.
  bool setFinanceAccess(String positionId, bool granted) {
    if (activeEventLocked || !isActingTreasurer || !isFinanceUnlocked) {
      return false;
    }
    final Position? position = activeCommittee?.positionById(positionId);
    if (position == null) return false;
    position.canEditFinance = granted;
    for (final GroupMember member in activeCommittee!.members) {
      if (member.positionId == position.id) {
        member.canEditFinance = granted;
      }
    }
    _notify(
      granted ? 'Editor keuangan dipilih' : 'Editor keuangan dicabut',
      '${position.personName} (${position.title}) '
      '${granted ? 'kini dapat' : 'tidak lagi dapat'} mengedit keuangan '
      'atas pilihan Bendahara.',
      NotifKind.keuangan,
    );
    _persistGroupState();
    notifyListeners();
    return true;
  }

  /// Bendahara memilih editor keuangan dari daftar anggota grup.
  bool setFinanceEditor(String memberId, bool granted) {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        !isActingTreasurer ||
        !isFinanceUnlocked) {
      return false;
    }
    final GroupMember? member = committee.memberById(memberId);
    if (member == null || member.role == CommitteeRole.bendahara) {
      return false;
    }
    member.canEditFinance = granted;
    final Position position = _syncMemberPosition(committee, member);
    position.canEditFinance = granted;
    _notify(
      granted ? 'Editor keuangan dipilih' : 'Editor keuangan dicabut',
      '${member.profileName} ${granted ? 'kini dapat' : 'tidak lagi dapat'} '
      'mengedit keuangan atas pilihan Bendahara.',
      NotifKind.keuangan,
    );
    _persistGroupState();
    notifyListeners();
    return true;
  }

  int divisionSpent(String division) {
    int total = 0;
    for (final TransactionItem transaction in activeTransactions) {
      if (!transaction.isIncome &&
          transaction.division.toLowerCase() == division.toLowerCase()) {
        total += transaction.amount;
      }
    }
    return total;
  }

  /// Hanya Bendahara yang menetapkan pagu anggaran divisi.
  bool setDivisionBudget(String division, int limitAmount) {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        !isActingTreasurer ||
        !isFinanceUnlocked ||
        limitAmount < 0) {
      return false;
    }
    DivisionBudget? budget;
    for (final DivisionBudget candidate in committee.budgets) {
      if (candidate.division.toLowerCase() == division.toLowerCase()) {
        budget = candidate;
      }
    }
    if (budget == null) {
      committee.budgets.add(
        DivisionBudget(division: division, limitAmount: limitAmount),
      );
    } else {
      budget.limitAmount = limitAmount;
    }
    _auditFinance(
      'tetapkan_pagu',
      'berhasil',
      detail: '$division: ${formatRupiah(limitAmount)}',
    );
    _persistGroupState();
    notifyListeners();
    return true;
  }

  FundRequest? submitFundRequest({
    required String division,
    required String title,
    required int amount,
    String note = '',
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        division.trim().isEmpty ||
        title.trim().isEmpty ||
        amount <= 0) {
      return null;
    }
    final FundRequest request = FundRequest(
      id: _nextId('pengajuan'),
      division: division.trim(),
      title: title.trim(),
      amount: amount,
      requesterName: actorName,
      note: note.trim(),
    );
    committee.fundRequests.insert(0, request);
    _auditFinance(
      'ajukan_dana',
      'berhasil',
      detail: '${request.division}: ${request.title} '
          '${formatRupiah(amount)}',
    );
    _notify(
      'Pengajuan dana baru',
      '${request.requesterName} mengajukan ${formatRupiah(amount)} untuk '
          '${request.division}: ${request.title}. Bendahara perlu '
          'memeriksanya.',
      NotifKind.keuangan,
    );
    _persistGroupState();
    notifyListeners();
    return request;
  }

  /// Tahap pertama: Bendahara memeriksa pengajuan dana.
  bool reviewFundRequest(
    String requestId, {
    required bool approve,
    String note = '',
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        !isActingTreasurer ||
        !isFinanceUnlocked) {
      return false;
    }
    for (final FundRequest request in committee.fundRequests) {
      if (request.id != requestId) continue;
      if (request.status != FundRequestStatus.diajukan) return false;
      request
        ..status = approve
            ? FundRequestStatus.diperiksaBendahara
            : FundRequestStatus.ditolak
        ..reviewNote = note.trim()
        ..reviewedBy = actorName
        ..reviewedAt = _now();
      _auditFinance(
        approve ? 'periksa_pengajuan' : 'tolak_pengajuan_bendahara',
        'berhasil',
        detail: '${request.title} ${formatRupiah(request.amount)}',
      );
      _notify(
        approve ? 'Pengajuan diperiksa Bendahara' : 'Pengajuan ditolak',
        '${request.title} (${formatRupiah(request.amount)}) '
        '${approve ? 'menunggu persetujuan Ketua' : 'ditolak Bendahara'}.',
        NotifKind.keuangan,
      );
      _persistGroupState();
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Tahap kedua: Ketua menyetujui/menolak setelah pemeriksaan Bendahara.
  bool decideFundRequest(
    String requestId, {
    required bool approve,
    String note = '',
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        actingRole != CommitteeRole.ketua) {
      return false;
    }
    for (final FundRequest request in committee.fundRequests) {
      if (request.id != requestId) continue;
      if (request.status != FundRequestStatus.diperiksaBendahara) {
        return false;
      }
      request
        ..status = approve
            ? FundRequestStatus.disetujuiKetua
            : FundRequestStatus.ditolak
        ..decisionNote = note.trim()
        ..decidedBy = actorName
        ..decidedAt = _now();
      _auditFinance(
        approve ? 'setujui_pengajuan_ketua' : 'tolak_pengajuan_ketua',
        'berhasil',
        detail: '${request.title} ${formatRupiah(request.amount)}',
      );
      _notify(
        approve ? 'Pengajuan dana disetujui' : 'Pengajuan dana ditolak',
        '${request.title} (${formatRupiah(request.amount)}) '
        '${approve ? 'disetujui Ketua' : 'ditolak Ketua'}.',
        NotifKind.keuangan,
      );
      _persistGroupState();
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Bendahara mencairkan uang muka pengajuan yang disetujui Ketua.
  bool disburseFundRequest(String requestId, {int? amount}) {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        !isActingTreasurer ||
        !isFinanceUnlocked) {
      return false;
    }
    for (final FundRequest request in committee.fundRequests) {
      if (request.id != requestId) continue;
      if (request.status != FundRequestStatus.disetujuiKetua) return false;
      final int value = amount ?? request.amount;
      if (value <= 0 || value > request.amount) return false;
      request
        ..status = FundRequestStatus.dicairkan
        ..disbursedAmount = value
        ..disbursedBy = actorName
        ..disbursedAt = _now();
      _auditFinance(
        'cairkan_pengajuan',
        'berhasil',
        detail: '${request.title} ${formatRupiah(value)} '
            'ke ${request.requesterName}',
      );
      _notify(
        'Dana dicairkan',
        '${request.title} sebesar ${formatRupiah(value)} dicairkan '
            'Bendahara ke ${request.requesterName}. Laporkan realisasi '
            'beserta bukti setelah belanja.',
        NotifKind.keuangan,
      );
      _persistGroupState();
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Laporkan realisasi + kembalian pengajuan. Bila realisasi +
  /// kembalian sama dengan pencairan, pengajuan selesai.
  bool settleFundRequest(
    String requestId, {
    int? realizedAmount,
    int returnedAmount = 0,
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null || committee.isClosed || !canEditFinance) {
      return false;
    }
    for (final FundRequest request in committee.fundRequests) {
      if (request.id != requestId) continue;
      if (request.status != FundRequestStatus.dicairkan &&
          request.status != FundRequestStatus.realisasi) {
        return false;
      }
      final int linked = activeTransactions
          .where(
            (TransactionItem t) => !t.isIncome && t.fundRequestId == request.id,
          )
          .fold<int>(0, (int sum, TransactionItem t) => sum + t.amount);
      final int realized = realizedAmount ?? linked;
      if (realized < 0 || returnedAmount < 0) return false;
      if (realized + returnedAmount > request.disbursedAmount) return false;
      request
        ..realizedAmount = realized
        ..returnedAmount = returnedAmount
        ..status = realized + returnedAmount == request.disbursedAmount
            ? FundRequestStatus.selesai
            : FundRequestStatus.realisasi;
      _auditFinance(
        'realisasi_pengajuan',
        'berhasil',
        detail: '${request.title}: realisasi ${formatRupiah(realized)}, '
            'kembalian ${formatRupiah(returnedAmount)}, '
            'sisa ${formatRupiah(request.outstanding)}',
      );
      _notify(
        request.status == FundRequestStatus.selesai
            ? 'Pengajuan dana selesai'
            : 'Realisasi pengajuan dilaporkan',
        '${request.title}: realisasi ${formatRupiah(realized)}, '
        'kembalian ${formatRupiah(returnedAmount)}.',
        NotifKind.keuangan,
      );
      _persistGroupState();
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Bendahara memverifikasi bukti transaksi.
  bool verifyTransactionProof(String transactionId, ProofStatus status) {
    if (activeEventLocked || !canEditFinance) return false;
    for (final TransactionItem t in activeTransactions) {
      if (t.id != transactionId) continue;
      t
        ..proofStatus = status
        ..verifiedBy = actorName;
      _auditFinance(
        'verifikasi_bukti',
        'berhasil',
        detail: '${t.title}: ${status.label}',
      );
      _persistGroupState();
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Transaksi pengeluaran acara aktif yang buktinya belum terverifikasi.
  List<TransactionItem> get transactionsNeedingProof => activeTransactions
      .where(
        (TransactionItem t) =>
            !t.isIncome && t.proofStatus != ProofStatus.terverifikasi,
      )
      .toList();

  // RAB per item -------------------------------------------------------------

  RabItem? addRabItem({
    required String division,
    required String item,
    int quantity = 1,
    String unit = 'paket',
    int unitPrice = 0,
    String fundingSource = '',
    String responsible = '',
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        !canEditFinance ||
        division.trim().isEmpty ||
        item.trim().isEmpty ||
        quantity <= 0 ||
        unitPrice < 0) {
      return null;
    }
    final RabItem rab = RabItem(
      id: _nextId('rab'),
      division: division.trim(),
      item: item.trim(),
      quantity: quantity,
      unit: unit.trim().isEmpty ? 'paket' : unit.trim(),
      unitPrice: unitPrice,
      fundingSource: fundingSource.trim(),
      responsible: responsible.trim(),
    );
    committee.rabItems.add(rab);
    _auditFinance(
      'tambah_item_rab',
      'berhasil',
      detail: '${rab.division}: ${rab.item} ${formatRupiah(rab.total)}',
    );
    _persistGroupState();
    notifyListeners();
    return rab;
  }

  bool deleteRabItem(String id) {
    final Committee? committee = activeCommittee;
    if (committee == null || committee.isClosed || !canEditFinance) {
      return false;
    }
    final int before = committee.rabItems.length;
    committee.rabItems.removeWhere((RabItem r) => r.id == id);
    if (committee.rabItems.length == before) return false;
    _auditFinance('hapus_item_rab', 'berhasil', detail: id);
    _persistGroupState();
    notifyListeners();
    return true;
  }

  int rabTotalForDivision(String division) =>
      (activeCommittee?.rabItems ?? <RabItem>[])
          .where(
            (RabItem r) => r.division.toLowerCase() == division.toLowerCase(),
          )
          .fold<int>(0, (int sum, RabItem r) => sum + r.total);

  // Status acara, LPJ, penutupan --------------------------------------------

  bool setEventStatus(EventStatus status) {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        actingRole != CommitteeRole.ketua ||
        status == EventStatus.ditutup) {
      return false;
    }
    committee.eventStatus = status;
    _auditFinance('ubah_status_acara', 'berhasil', detail: status.label);
    _notify(
      'Status acara: ${status.label}',
      '${committee.eventName.isEmpty ? committee.name : committee.eventName} '
          'kini berstatus ${status.label}.',
      NotifKind.sistem,
    );
    _persistGroupState();
    notifyListeners();
    return true;
  }

  /// Isi data narasi LPJ & penutupan (Ketua/Sekretaris/Bendahara).
  bool updateEventReport({
    String? eventLocation,
    String? institution,
    String? supervisorName,
    int? targetParticipants,
    int? actualParticipants,
    String? narrative,
    String? evaluation,
    String? handoverNote,
    String? remainingFundDecision,
  }) {
    final Committee? committee = activeCommittee;
    if (committee == null || committee.isClosed) return false;
    if (actingRole != CommitteeRole.ketua &&
        actingRole != CommitteeRole.sekretaris &&
        actingRole != CommitteeRole.bendahara) {
      return false;
    }
    if (eventLocation != null) committee.eventLocation = eventLocation.trim();
    if (institution != null) committee.institution = institution.trim();
    if (supervisorName != null) {
      committee.supervisorName = supervisorName.trim();
    }
    if (targetParticipants != null) {
      committee.targetParticipants = targetParticipants;
    }
    if (actualParticipants != null) {
      committee.actualParticipants = actualParticipants;
    }
    if (narrative != null) committee.narrative = narrative.trim();
    if (evaluation != null) committee.evaluation = evaluation.trim();
    if (handoverNote != null) committee.handoverNote = handoverNote.trim();
    if (remainingFundDecision != null) {
      committee.remainingFundDecision = remainingFundDecision.trim();
    }
    _persistGroupState();
    notifyListeners();
    return true;
  }

  /// Tutup acara: data terkunci read-only setelah LPJ disahkan.
  bool closeEvent() {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        committee.isClosed ||
        actingRole != CommitteeRole.ketua) {
      return false;
    }
    committee
      ..eventStatus = EventStatus.ditutup
      ..closedAt = _now()
      ..closedBy = actorName;
    financeUnlockedUntil = null;
    _auditFinance('tutup_acara', 'berhasil', detail: committee.name);
    _notify(
      'Acara ditutup',
      '${committee.name} ditutup dan datanya terkunci. Arsip LPJ '
          'tetap dapat diunduh.',
      NotifKind.sistem,
    );
    _persistGroupState();
    notifyListeners();
    return true;
  }

  /// Buka kembali acara tertutup untuk revisi resmi (hanya Ketua,
  /// tercatat di audit).
  bool reopenEvent() {
    final Committee? committee = activeCommittee;
    if (committee == null ||
        !committee.isClosed ||
        actingRole != CommitteeRole.ketua) {
      return false;
    }
    committee
      ..eventStatus = EventStatus.lpj
      ..closedAt = null
      ..closedBy = '';
    _auditFinance('buka_kembali_acara', 'berhasil', detail: committee.name);
    _persistGroupState();
    notifyListeners();
    return true;
  }

  // Backup / restore satu acara ----------------------------------------------

  /// Ekspor satu acara (panitia + jadwal/tugas/transaksi/usulan/audit)
  /// sebagai JSON. Hash password keuangan TIDAK ikut; Ketua membuat
  /// password baru setelah restore.
  String? exportEventBackup() {
    final Committee? committee = activeCommittee;
    if (committee == null) return null;
    final Map<String, Object?> committeeJson = committee.toJson()
      ..remove('financePasswordSalt')
      ..remove('financePasswordHash')
      ..remove('financePasswordIterations');
    final String encoded = jsonEncode(<String, Object?>{
      'format': 'kalaartha-backup-v1',
      'exportedAt': _now().toIso8601String(),
      'committee': committeeJson,
      'teams': activeTeams.map((Team t) => t.toJson()).toList(),
      'schedules': activeSchedules.map((ScheduleItem e) => e.toJson()).toList(),
      'tasks': activeTasks.map((TaskItem e) => e.toJson()).toList(),
      'transactions':
          activeTransactions.map((TransactionItem e) => e.toJson()).toList(),
      'aiProposals':
          activeAiProposals.map((AiProposal e) => e.toJson()).toList(),
      'discussions': activeDiscussionMessages
          .map((DiscussionMessage e) => e.toJson())
          .toList(),
      'auditLog':
          activeAuditLog.map((FinanceAuditEntry e) => e.toJson()).toList(),
    });
    _auditFinance('backup_acara', 'berhasil', detail: committee.name);
    _persistGroupState();
    notifyListeners();
    return encoded;
  }

  /// Impor backup satu acara sebagai panitia baru (tidak menimpa data
  /// acara lain). Mengembalikan panitia hasil impor atau null.
  Committee? importEventBackup(String encoded) {
    // Batas ukuran: backup berbahaya/raksasa ditolak aman.
    if (encoded.length > 10 * 1024 * 1024) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(encoded);
    } on Object {
      return null;
    }
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'kalaartha-backup-v1' ||
        decoded['committee'] is! Map<String, dynamic>) {
      return null;
    }
    final Map<String, dynamic> root = decoded;
    final Committee committee = Committee.fromJson(
      root['committee'] as Map<String, dynamic>,
    );
    final String oldId = committee.id;
    // Di perangkat baru (ID belum ada) identitas acara dipertahankan
    // agar sinkronisasi real-time bertemu di acara yang sama; di
    // perangkat yang sama restore menjadi salinan terpisah.
    final bool preserveId =
        !committees.any((Committee c) => c.id == committee.id);
    final Committee restored = Committee(
      id: preserveId ? committee.id : _nextId('panitia'),
      name: committee.name,
      eventName: committee.eventName,
      eventDate: committee.eventDate,
      positions: committee.positions,
      members: committee.members,
      budgets: committee.budgets,
      fundRequests: committee.fundRequests,
      rabItems: committee.rabItems,
      eventStatus: committee.eventStatus,
      isSample: false,
      eventLocation: committee.eventLocation,
      institution: committee.institution,
      supervisorName: committee.supervisorName,
      targetParticipants: committee.targetParticipants,
      actualParticipants: committee.actualParticipants,
      narrative: committee.narrative,
      evaluation: committee.evaluation,
      handoverNote: committee.handoverNote,
      remainingFundDecision: committee.remainingFundDecision,
      closedAt: committee.closedAt,
      closedBy: committee.closedBy,
      inviteCode: _uniqueInviteCode(),
    );
    committees.add(restored);
    List<Map<String, dynamic>> rows(String key) => <Map<String, dynamic>>[
          for (final Object? item
              in (root[key] as List<dynamic>? ?? <dynamic>[]))
            if (item is Map<String, dynamic>) item,
        ];
    // ID baru untuk semua item hasil restore agar tidak bertabrakan
    // dengan acara asal dan tidak menimpa data acara lain.
    final Map<String, String> teamIdMap = <String, String>{};
    for (final Map<String, dynamic> json in rows('teams').take(500)) {
      final Team old = Team.fromJson(json);
      final Team team = Team(
        id: _nextId('team'),
        name: old.name,
        color: old.color,
        members: old.members,
        committeeId: restored.id,
      );
      teamIdMap[old.id] = team.id;
      teams.add(team);
    }
    for (final Map<String, dynamic> json in rows('schedules').take(5000)) {
      final ScheduleItem item = ScheduleItem.fromJson(json)
        ..committeeId = restored.id;
      schedules.add(
        ScheduleItem(
          id: _nextId('jadwal'),
          title: item.title,
          teamId: teamIdMap[item.teamId] ?? item.teamId,
          date: item.date,
          startMinute: item.startMinute,
          durationMinutes: item.durationMinutes,
          method: item.method,
          committeeId: restored.id,
          division: item.division,
          location: item.location,
          pic: item.pic,
          speaker: item.speaker,
          sessionStatus: item.sessionStatus,
          changeHistory: item.changeHistory,
          updatedAt: item.updatedAt,
        ),
      );
    }
    for (final Map<String, dynamic> json in rows('tasks').take(5000)) {
      final TaskItem item = TaskItem.fromJson(json);
      tasks.add(
        TaskItem(
          id: _nextId('tugas'),
          title: item.title,
          teamId: teamIdMap[item.teamId] ?? item.teamId,
          assignee: item.assignee,
          due: item.due,
          priority: item.priority,
          status: item.status,
          method: item.method,
          committeeId: restored.id,
          positionId: item.positionId,
          division: item.division,
          description: item.description,
          completedAt: item.completedAt,
          updatedAt: item.updatedAt,
        ),
      );
    }
    final Map<String, String> transactionIdMap = <String, String>{};
    for (final Map<String, dynamic> json in rows('transactions').take(10000)) {
      final TransactionItem item = TransactionItem.fromJson(json);
      final String newId = _nextId('transaksi');
      transactionIdMap[item.id] = newId;
      transactions.add(
        TransactionItem(
          id: newId,
          title: item.title,
          category: item.category,
          amount: item.amount,
          isIncome: item.isIncome,
          date: item.date,
          committeeId: restored.id,
          division: item.division,
          payee: item.payee,
          paymentMethod: item.paymentMethod,
          receiptNumber: item.receiptNumber,
          receiptName: item.receiptName,
          // Lampiran raksasa dari backup tidak dipercaya.
          receiptBase64: (item.receiptBase64?.length ?? 0) > 2800000
              ? null
              : item.receiptBase64,
          proofStatus: item.proofStatus,
          recordedBy: item.recordedBy,
          verifiedBy: item.verifiedBy,
          fundRequestId: item.fundRequestId,
          note: item.note,
        ),
      );
    }
    for (final FundRequest request in restored.fundRequests) {
      final List<String> remapped = <String>[
        for (final String id in request.transactionIds)
          transactionIdMap[id] ?? id,
      ];
      request.transactionIds
        ..clear()
        ..addAll(remapped);
    }
    for (final Map<String, dynamic> json in rows('aiProposals')) {
      final AiProposal item = AiProposal.fromJson(json);
      {
        aiProposals.add(
          AiProposal(
            id: _nextId('usulan'),
            kind: item.kind,
            title: item.title,
            division: item.division,
            assignee: item.assignee,
            date: item.date,
            teamId: item.teamId,
            priority: item.priority,
            startMinute: item.startMinute,
            durationMinutes: item.durationMinutes,
            location: item.location,
            pic: item.pic,
            committeeId: restored.id,
            positionId: item.positionId,
            source: item.source,
            status: item.status,
            createdAt: item.createdAt,
            decidedBy: item.decidedBy,
            decidedAt: item.decidedAt,
          ),
        );
      }
    }
    for (final Map<String, dynamic> json in rows('discussions').take(5000)) {
      final DiscussionMessage item = DiscussionMessage.fromJson(json);
      discussions.add(
        DiscussionMessage(
          id: preserveId ? item.id : _nextId('diskusi'),
          author: item.author,
          body: item.body,
          createdAt: item.createdAt,
          committeeId: restored.id,
          updatedAt: item.updatedAt,
        ),
      );
    }
    for (final Map<String, dynamic> json in rows('auditLog')) {
      final FinanceAuditEntry entry = FinanceAuditEntry.fromJson(json);
      financeAuditLog.add(
        FinanceAuditEntry(
          at: entry.at,
          actor: entry.actor,
          action: entry.action,
          result: entry.result,
          committeeId: restored.id,
          detail: entry.detail,
        ),
      );
    }
    activeCommitteeId = restored.id;
    actingPositionId = restored.chair?.id;
    financeUnlockedUntil = null;
    _auditFinance(
      'restore_acara',
      'berhasil',
      detail: '${restored.name} (dari backup $oldId)',
    );
    _notify(
      'Backup acara dipulihkan',
      '${restored.name} dipulihkan sebagai acara terpisah. Ketua perlu '
          'membuat password keuangan baru untuk acara ini.',
      NotifKind.sistem,
    );
    _persistGroupState();
    notifyListeners();
    return restored;
  }

  /// Tugas yang dibagikan ke satu jabatan (berdasarkan positionId,
  /// atau nama penanggung jawab untuk data lama).
  List<TaskItem> tasksForPosition(Position position) {
    return activeTasks
        .where(
          (TaskItem t) =>
              t.positionId == position.id || t.assignee == position.personName,
        )
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Usulan AI: draft menunggu persetujuan manusia
  // ---------------------------------------------------------------------------

  List<AiProposal> get pendingAiProposals =>
      activeAiProposals.where((AiProposal p) => p.isPending).toList();

  int get pendingAiProposalCount => pendingAiProposals.length;

  /// Hanya Ketua Panitia/Koordinator yang menyetujui/menolak usulan.
  bool get canDecideAiProposals =>
      actingRole == CommitteeRole.ketua ||
      actingRole == CommitteeRole.koordinator;

  /// Ketua divisi hanya menggeser penanggung jawab draft divisinya;
  /// Ketua Panitia boleh menggeser semua divisi.
  bool canReassignAiProposal(AiProposal proposal) {
    if (!proposal.isPending || activeEventLocked) return false;
    if (actingRole == CommitteeRole.ketua) return true;
    final Position? acting = actingPosition;
    return acting != null &&
        acting.role == CommitteeRole.koordinator &&
        acting.division.trim().isNotEmpty &&
        acting.division.trim().toLowerCase() ==
            proposal.division.trim().toLowerCase();
  }

  String? reassignAiProposal(
    String proposalId, {
    required String assignee,
    String? positionId,
  }) {
    final AiProposal? proposal =
        aiProposals.where((AiProposal p) => p.id == proposalId).firstOrNull;
    if (proposal == null) return 'Usulan tidak ditemukan.';
    if (!canReassignAiProposal(proposal)) {
      return 'Hanya Ketua Divisi ${proposal.division} (atau Ketua '
          'Panitia) yang dapat menggeser penanggung jawab draft ini.';
    }
    if (assignee.trim().isEmpty) return 'Penanggung jawab wajib dipilih.';
    proposal
      ..assignee = assignee.trim()
      ..positionId = positionId ?? proposal.positionId;
    _notify(
      'Penanggung jawab usulan AI digeser',
      '"${proposal.title}" kini diusulkan untuk ${proposal.assignee} '
          'oleh ${actingPosition?.personName ?? 'ketua divisi'}.',
      NotifKind.tugas,
    );
    _persistGroupState();
    notifyListeners();
    return null;
  }

  /// Edit draft usulan AI sebelum diputuskan (Ketua/Koordinator).
  String? editAiProposal(
    String proposalId, {
    String? title,
    String? division,
    String? assignee,
    DateTime? date,
    Priority? priority,
    int? startMinute,
    int? durationMinutes,
    String? location,
    String? pic,
  }) {
    final AiProposal? proposal =
        aiProposals.where((AiProposal p) => p.id == proposalId).firstOrNull;
    if (proposal == null) return 'Usulan tidak ditemukan.';
    if (!proposal.isPending) return 'Usulan sudah diputuskan.';
    if (activeEventLocked) return eventLockedReason;
    if (!canDecideAiProposals) {
      return 'Hanya Ketua Panitia/Koordinator yang dapat mengedit usulan AI.';
    }
    if (title != null && title.trim().isNotEmpty) {
      proposal.title = title.trim();
    }
    if (division != null) proposal.division = division.trim();
    if (assignee != null && assignee.trim().isNotEmpty) {
      proposal.assignee = assignee.trim();
    }
    if (date != null) proposal.date = date;
    if (priority != null) proposal.priority = priority;
    if (startMinute != null) proposal.startMinute = startMinute;
    if (durationMinutes != null && durationMinutes > 0) {
      proposal.durationMinutes = durationMinutes;
    }
    if (location != null) proposal.location = location.trim();
    if (pic != null) proposal.pic = pic.trim();
    _persistGroupState();
    notifyListeners();
    return null;
  }

  /// Setujui satu usulan: baru sekarang menjadi tugas/jadwal resmi.
  String? approveAiProposal(String proposalId) {
    final AiProposal? proposal =
        aiProposals.where((AiProposal p) => p.id == proposalId).firstOrNull;
    if (proposal == null) return 'Usulan tidak ditemukan.';
    if (!proposal.isPending) return 'Usulan sudah diputuskan.';
    if (activeEventLocked) return eventLockedReason;
    if (!canDecideAiProposals) {
      return 'Anggota biasa tidak dapat menyetujui usulan AI. '
          'Hanya Ketua Panitia/Koordinator.';
    }
    _materializeAiProposal(proposal);
    proposal
      ..status = AiProposalStatus.disetujui
      ..decidedBy = actingPosition?.personName ?? currentUserName
      ..decidedAt = _now();
    _notify(
      'Usulan AI disetujui',
      '"${proposal.title}" disetujui ${proposal.decidedBy} dan kini '
          'menjadi ${proposal.isTask ? 'tugas' : 'jadwal'} resmi.',
      proposal.isTask ? NotifKind.tugas : NotifKind.jadwal,
    );
    _persistGroupState();
    notifyListeners();
    return null;
  }

  String? rejectAiProposal(String proposalId) {
    final AiProposal? proposal =
        aiProposals.where((AiProposal p) => p.id == proposalId).firstOrNull;
    if (proposal == null) return 'Usulan tidak ditemukan.';
    if (!proposal.isPending) return 'Usulan sudah diputuskan.';
    if (activeEventLocked) return eventLockedReason;
    if (!canDecideAiProposals) {
      return 'Anggota biasa tidak dapat menolak usulan AI. '
          'Hanya Ketua Panitia/Koordinator.';
    }
    proposal
      ..status = AiProposalStatus.ditolak
      ..decidedBy = actingPosition?.personName ?? currentUserName
      ..decidedAt = _now();
    _notify(
      'Usulan AI ditolak',
      '"${proposal.title}" ditolak ${proposal.decidedBy}; draft tidak '
          'menjadi tugas/jadwal resmi.',
      NotifKind.sistem,
    );
    _persistGroupState();
    notifyListeners();
    return null;
  }

  /// Setujui semua usulan yang menunggu. Mengembalikan jumlahnya,
  /// atau -1 bila jabatan tidak berhak.
  int approveAllAiProposals() {
    if (activeEventLocked || !canDecideAiProposals) return -1;
    final List<AiProposal> pending = pendingAiProposals;
    for (final AiProposal proposal in pending) {
      _materializeAiProposal(proposal);
      proposal
        ..status = AiProposalStatus.disetujui
        ..decidedBy = actingPosition?.personName ?? currentUserName
        ..decidedAt = _now();
    }
    if (pending.isNotEmpty) {
      _notify(
        'Semua usulan AI disetujui',
        '${pending.length} usulan disetujui '
            '${actingPosition?.personName ?? currentUserName} dan kini '
            'resmi.',
        NotifKind.sistem,
      );
      _persistGroupState();
      notifyListeners();
    }
    return pending.length;
  }

  void _materializeAiProposal(AiProposal proposal) {
    if (proposal.isTask) {
      tasks.add(
        TaskItem(
          id: _nextId('tugas'),
          title: proposal.title,
          teamId: proposal.teamId,
          assignee: proposal.assignee,
          due: proposal.date,
          priority: proposal.priority,
          committeeId: proposal.committeeId,
          positionId: proposal.positionId,
          division: proposal.division,
        ),
      );
    } else {
      schedules.add(
        ScheduleItem(
          id: _nextId('jadwal'),
          title: proposal.title,
          teamId: proposal.teamId,
          date: proposal.date,
          startMinute: proposal.startMinute,
          durationMinutes: proposal.durationMinutes,
          committeeId: proposal.committeeId,
          division: proposal.division,
          location: proposal.location,
          pic: proposal.pic.isEmpty ? proposal.assignee : proposal.pic,
        ),
      );
    }
  }

  /// Terapkan rencana AI. Bila ada panitia aktif yang bukan data contoh,
  /// AI MENGISI panitia itu (mengklaim placeholder, memakai nama anggota
  /// nyata) dan tidak membuat panitia baru. Tugas/jadwal hasil AI masuk
  /// sebagai USULAN menunggu persetujuan, bukan langsung resmi.
  /// AI tidak menyentuh keuangan: pagu divisi baru dibuat 0 dan hanya
  /// Bendahara yang menetapkannya.
  Committee applyAiPlan(AiPlan plan, {required DateTime eventDate}) {
    if (!mcpEnabled) {
      throw StateError(
        'AI/MCP nonaktif di Pengaturan. Aktifkan dulu oleh '
        'ketua/koordinator.',
      );
    }
    final Committee? existing = activeCommittee;
    final bool fillExisting =
        existing != null && !existing.isSample && !existing.isClosed;
    final Committee committee;
    if (fillExisting) {
      committee = existing;
      if (committee.eventName.isEmpty) committee.eventName = plan.eventName;
      committee.eventDate = eventDate;
    } else {
      committee = Committee(
        id: _nextId('panitia'),
        name: plan.committeeName,
        eventName: plan.eventName,
        eventDate: eventDate,
        inviteCode: _uniqueInviteCode(),
      );
      committees.add(committee);
    }

    // Petakan jabatan rencana ke jabatan panitia: klaim placeholder
    // yang cocok, pakai jabatan anggota nyata, atau buat baru.
    final Map<String, Position> byTitle = <String, Position>{};
    for (final AiPosition spec
        in aiAllowStructure ? plan.positions : <AiPosition>[]) {
      Position? position = committee.positions
          .where(
            (Position p) => p.title.toLowerCase() == spec.title.toLowerCase(),
          )
          .firstOrNull;
      position ??= committee.positions
          .where(
            (Position p) =>
                p.personName.trim().toLowerCase() == 'belum diisi' &&
                p.role == spec.role &&
                (spec.division.trim().isEmpty ||
                    p.division.trim().toLowerCase() ==
                        spec.division.trim().toLowerCase()),
          )
          .firstOrNull;
      if (position == null) {
        // Anggota nyata dengan peran/divisi sama menjadi pemilik jabatan.
        final GroupMember? member = committee.members
            .where(
              (GroupMember m) =>
                  m.role == spec.role &&
                  (spec.division.trim().isEmpty ||
                      m.division.trim().toLowerCase() ==
                          spec.division.trim().toLowerCase()),
            )
            .firstOrNull;
        position = Position(
          id: _nextId('jabatan'),
          title: spec.title,
          personName: member?.profileName ?? 'Belum diisi',
          role: spec.role,
          division: spec.division,
          description: spec.description.isEmpty
              ? spec.role.description
              : spec.description,
        );
        committee.positions.add(position);
        if (member != null) {
          member
            ..positionId = position.id
            ..positionTitle = position.title;
        }
      } else if (position.personName.trim().toLowerCase() == 'belum diisi') {
        final GroupMember? member = committee.members
            .where(
              (GroupMember m) =>
                  m.role == spec.role &&
                  (spec.division.trim().isEmpty ||
                      m.division.trim().toLowerCase() ==
                          spec.division.trim().toLowerCase()),
            )
            .firstOrNull;
        if (member != null) {
          position.personName = member.profileName;
          member
            ..positionId = position.id
            ..positionTitle = position.title;
        }
      }
      if (position.division.trim().isEmpty && spec.division.trim().isNotEmpty) {
        position.division = spec.division.trim();
      }
      byTitle[spec.title] = position;
    }
    for (final AiPosition spec in plan.positions) {
      if (spec.parentTitle != null && byTitle[spec.title]?.parentId == null) {
        byTitle[spec.title]?.parentId = byTitle[spec.parentTitle]?.id;
      }
    }
    // Pagu divisi baru = 0 (Bendahara menetapkan); pagu lama tidak diubah AI.
    final Set<String> aiDivisions = <String>{
      for (final AiPosition spec in plan.positions)
        if (spec.division.trim().isNotEmpty) spec.division.trim(),
    };
    for (final String division in aiDivisions) {
      if (!committee.budgets.any(
        (DivisionBudget b) =>
            b.division.toLowerCase() == division.toLowerCase(),
      )) {
        committee.budgets.add(
          DivisionBudget(division: division, limitAmount: 0),
        );
      }
    }

    Team? team =
        teams.where((Team t) => t.committeeId == committee.id).firstOrNull;
    if (team == null) {
      team = Team(
        id: _nextId('team'),
        name: committee.name,
        color: teamColors[teams.length % teamColors.length],
        members: <String>[
          for (final GroupMember m in committee.members) m.profileName,
        ],
        committeeId: committee.id,
      );
      teams.add(team);
    }

    String realAssignee(Position? owner, String fallbackTitle) {
      if (owner != null &&
          owner.personName.trim().toLowerCase() != 'belum diisi') {
        return owner.personName;
      }
      final GroupMember? member = committee.members
          .where(
            (GroupMember m) =>
                owner != null &&
                m.division.trim().isNotEmpty &&
                m.division.trim().toLowerCase() ==
                    owner.division.trim().toLowerCase(),
          )
          .firstOrNull;
      return member?.profileName ?? fallbackTitle;
    }

    final DateTime eventDay = DateTime(
      eventDate.year,
      eventDate.month,
      eventDate.day,
    );
    for (final AiTask spec in aiAllowTask ? plan.tasks : <AiTask>[]) {
      final Position? owner = byTitle[spec.positionTitle];
      aiProposals.add(
        AiProposal(
          id: _nextId('usulan'),
          kind: 'tugas',
          title: spec.title,
          division: owner?.division ?? '',
          assignee: realAssignee(owner, spec.positionTitle),
          date: eventDay.add(Duration(days: spec.dueOffsetDays)),
          teamId: team.id,
          priority: spec.priority,
          committeeId: committee.id,
          positionId: owner?.id,
          source: plan.source,
        ),
      );
    }
    for (final AiSchedule spec
        in aiAllowSchedule ? plan.schedules : <AiSchedule>[]) {
      aiProposals.add(
        AiProposal(
          id: _nextId('usulan'),
          kind: 'jadwal',
          title: spec.title,
          division: '',
          assignee: committee.chair?.personName ?? 'Ketua',
          date: eventDay.add(Duration(days: spec.offsetDays)),
          teamId: team.id,
          startHour: spec.startHour,
          durationHours: spec.durationHours,
          committeeId: committee.id,
          source: plan.source,
        ),
      );
    }
    activeCommitteeId = committee.id;
    if (!fillExisting) {
      actingPositionId = committee.chair?.id;
      if (committee.chair != null) {
        final String creatorName = profileName.trim().isNotEmpty
            ? profileName.trim()
            : (currentUserName.trim().isNotEmpty
                ? currentUserName.trim()
                : 'Pengguna');
        committee.chair!.personName = creatorName;
        _ensureCurrentMember(committee, committee.chair!, creatorName);
      }
    }
    _notify(
      'Usulan AI menunggu persetujuan (${plan.source})',
      '${fillExisting ? 'Panitia aktif diisi AI' : '${committee.positions.length} jabatan dibuat'}; '
          '${plan.tasks.length} draft tugas dan '
          '${plan.schedules.length} draft jadwal untuk '
          '"${plan.eventName}" menunggu persetujuan '
          'Ketua/Koordinator di menu Usulan AI.',
      NotifKind.sistem,
    );
    _persistGroupState();
    notifyListeners();
    return committee;
  }

  /// Baris pengingat jatuh tempo untuk dikirim ke Telegram/Discord.
  List<String> dueReminderLines() {
    final DateTime now = DateTime.now();
    final List<String> lines = <String>[];
    for (final ScheduleItem s in todaySchedules) {
      lines.add(
        'Jadwal hari ini ${formatJam(s.startHour)}: ${s.title} '
        '(${teamName(s.teamId)})',
      );
    }
    for (final TaskItem t in urgentTasks) {
      if (t.isOverdue || isSameDay(t.due, now)) {
        lines.add(
          'Tugas ${t.isOverdue ? 'lewat tenggat' : 'jatuh tempo hari ini'}: '
          '${t.title} (${t.assignee})',
        );
      }
    }
    return lines;
  }

  // ---------------------------------------------------------------------------
  // Mutasi
  // ---------------------------------------------------------------------------

  void _notify(String title, String body, NotifKind kind) {
    if (!notificationsEnabled) {
      return;
    }
    notifications.insert(
      0,
      AppNotification(
        id: _nextId('notif'),
        title: title,
        body: body,
        date: DateTime.now(),
        kind: kind,
        committeeId: activeCommittee?.id,
      ),
    );
  }

  Team addTeam(String name) {
    final Team team = Team(
      id: _nextId('team'),
      name: name,
      color: teamColors[teams.length % teamColors.length],
      committeeId: activeCommittee?.id,
    );
    teams.add(team);
    _notify('Tim baru', 'Tim "$name" berhasil dibuat.', NotifKind.sistem);
    _persistGroupState();
    notifyListeners();
    return team;
  }

  void addMember(String teamId, String member) {
    final Team? team = teamById(teamId);
    if (team == null || member.trim().isEmpty) {
      return;
    }
    team.members.add(member.trim());
    _persistGroupState();
    notifyListeners();
  }

  /// Jadwal hanya dapat dibuat Koordinator/Ketua. False bila ditolak.
  bool addSchedule({
    required String title,
    required String teamId,
    required DateTime date,
    int startHour = 9,
    int? startMinute,
    int durationHours = 1,
    int? durationMinutes,
    String? method,
    String division = '',
    String location = '',
    String pic = '',
    String speaker = '',
    SessionStatus sessionStatus = SessionStatus.belum,
  }) {
    if (activeEventLocked || !canEditSchedule) return false;
    final ScheduleItem item = ScheduleItem(
      id: _nextId('jadwal'),
      title: title,
      teamId: teamId,
      date: DateTime(date.year, date.month, date.day),
      startHour: startHour,
      startMinute: startMinute,
      durationHours: durationHours,
      durationMinutes: durationMinutes,
      method: method,
      committeeId: activeCommittee?.id,
      division: division.trim(),
      location: location.trim(),
      pic: pic.trim(),
      speaker: speaker.trim(),
      sessionStatus: sessionStatus,
    );
    schedules.add(item);
    _notify(
      'Jadwal baru',
      '"$title" untuk ${teamName(teamId)} pada '
          '${formatTanggalSingkat(date)} pukul ${item.startTimeLabel}.',
      NotifKind.jadwal,
    );
    _persistGroupState();
    notifyListeners();
    return true;
  }

  /// Edit/geser jadwal (termasuk rundown hari-H); perubahan tercatat.
  bool updateSchedule({
    required String id,
    String? title,
    String? teamId,
    DateTime? date,
    int? startMinute,
    int? durationMinutes,
    String? division,
    String? location,
    String? pic,
    String? speaker,
    SessionStatus? sessionStatus,
    String changeNote = '',
  }) {
    if (activeEventLocked || !canEditSchedule) return false;
    for (final ScheduleItem item in schedules) {
      if (item.id != id) continue;
      if (_committeeClosed(item.committeeId)) return false;
      final String before =
          '${formatTanggalSingkat(item.date)} ${item.startTimeLabel}';
      if (title != null && title.trim().isNotEmpty) item.title = title.trim();
      if (teamId != null) item.teamId = teamId;
      if (date != null) {
        item.date = DateTime(date.year, date.month, date.day);
      }
      if (startMinute != null) item.startMinute = startMinute;
      if (durationMinutes != null && durationMinutes > 0) {
        item.durationMinutes = durationMinutes;
      }
      if (division != null) item.division = division.trim();
      if (location != null) item.location = location.trim();
      if (pic != null) item.pic = pic.trim();
      if (speaker != null) item.speaker = speaker.trim();
      if (sessionStatus != null) item.sessionStatus = sessionStatus;
      item.changeHistory.add(
        '${formatTanggalSingkat(_now())}: $before → '
        '${formatTanggalSingkat(item.date)} ${item.startTimeLabel} '
        'oleh $actorName'
        '${changeNote.trim().isEmpty ? '' : ' (${changeNote.trim()})'}',
      );
      _notify(
        'Jadwal diubah',
        '"${item.title}" kini ${formatTanggalSingkat(item.date)} '
            'pukul ${item.startTimeLabel}'
            '${item.location.isEmpty ? '' : ' di ${item.location}'}.',
        NotifKind.jadwal,
      );
      _persistGroupState();
      notifyListeners();
      return true;
    }
    return false;
  }

  bool deleteSchedule(String id) {
    if (activeEventLocked || !canEditSchedule) return false;
    if (schedules.any(
      (ScheduleItem e) => e.id == id && _committeeClosed(e.committeeId),
    )) {
      return false;
    }
    schedules.removeWhere((ScheduleItem s) => s.id == id);
    _persistGroupState();
    notifyListeners();
    return true;
  }

  /// Kembalikan jadwal yang baru dihapus (aksi Urungkan).
  void restoreSchedule(ScheduleItem item, int index) {
    if (activeEventLocked || _committeeClosed(item.committeeId)) return;
    if (schedules.any((ScheduleItem s) => s.id == item.id)) return;
    schedules.insert(index.clamp(0, schedules.length), item);
    _persistGroupState();
    notifyListeners();
  }

  void addTask({
    required String title,
    required String teamId,
    required String assignee,
    required DateTime due,
    Priority priority = Priority.sedang,
    String? method,
    String division = '',
    String description = '',
    String? positionId,
  }) {
    if (activeEventLocked) return;
    // Hubungkan ke anggota panitia bila nama cocok.
    String? resolvedPositionId = positionId;
    String resolvedDivision = division.trim();
    final Committee? committee = activeCommittee;
    if (committee != null && resolvedPositionId == null) {
      final GroupMember? member = committee.members
          .where(
            (GroupMember m) =>
                m.profileName.toLowerCase() == assignee.trim().toLowerCase(),
          )
          .firstOrNull;
      if (member != null) {
        resolvedPositionId = member.positionId;
        if (resolvedDivision.isEmpty) resolvedDivision = member.division;
      }
    }
    tasks.add(
      TaskItem(
        id: _nextId('tugas'),
        title: title,
        teamId: teamId,
        assignee: assignee,
        due: due,
        priority: priority,
        method: method,
        committeeId: activeCommittee?.id,
        positionId: resolvedPositionId,
        division: resolvedDivision,
        description: description.trim(),
      ),
    );
    _notify(
      'Tugas baru',
      '"$title" untuk $assignee (${teamName(teamId)}), tenggat '
          '${formatTanggalSingkat(due)}.',
      NotifKind.tugas,
    );
    _persistGroupState();
    notifyListeners();
  }

  /// Edit tugas tanpa hapus-buat ulang.
  bool updateTask({
    required String id,
    String? title,
    String? teamId,
    String? assignee,
    DateTime? due,
    Priority? priority,
    String? division,
    String? description,
    String? positionId,
  }) {
    if (activeEventLocked) return false;
    for (final TaskItem task in tasks) {
      if (task.id != id) continue;
      if (_committeeClosed(task.committeeId)) return false;
      if (title != null && title.trim().isNotEmpty) task.title = title.trim();
      if (teamId != null) task.teamId = teamId;
      if (assignee != null && assignee.trim().isNotEmpty) {
        task.assignee = assignee.trim();
      }
      if (due != null) task.due = due;
      if (priority != null) task.priority = priority;
      if (division != null) task.division = division.trim();
      if (description != null) task.description = description.trim();
      if (positionId != null) task.positionId = positionId;
      _persistGroupState();
      notifyListeners();
      return true;
    }
    return false;
  }

  bool _committeeClosed(String? committeeId) => committees.any(
        (Committee c) => c.id == committeeId && c.isClosed,
      );

  void setTaskStatus(String id, TaskStatus status) {
    if (activeEventLocked) return;
    for (final TaskItem task in tasks) {
      if (task.id == id) {
        if (_committeeClosed(task.committeeId)) return;
        task.status = status;
        task.completedAt = status == TaskStatus.done ? _now() : null;
        if (status == TaskStatus.done) {
          _notify(
            'Tugas selesai',
            '"${task.title}" ditandai selesai oleh ${task.assignee}.',
            NotifKind.tugas,
          );
        }
        break;
      }
    }
    _persistGroupState();
    notifyListeners();
  }

  bool deleteTask(String id) {
    if (activeEventLocked) return false;
    if (tasks.any(
      (TaskItem t) => t.id == id && _committeeClosed(t.committeeId),
    )) {
      return false;
    }
    final int before = tasks.length;
    tasks.removeWhere((TaskItem t) => t.id == id);
    if (tasks.length == before) return false;
    _persistGroupState();
    notifyListeners();
    return true;
  }

  /// Kembalikan tugas yang baru dihapus (aksi Urungkan).
  void restoreTask(TaskItem item, int index) {
    if (activeEventLocked || _committeeClosed(item.committeeId)) return;
    if (tasks.any((TaskItem t) => t.id == item.id)) return;
    tasks.insert(index.clamp(0, tasks.length), item);
    _persistGroupState();
    notifyListeners();
  }

  /// Keuangan hanya dapat diubah Bendahara/editor pilihan Bendahara
  /// dengan sesi terbuka. AI tidak pernah mencatat transaksi.
  bool addTransaction({
    required String title,
    required String category,
    required int amount,
    required bool isIncome,
    DateTime? date,
    String division = '',
    String payee = '',
    String paymentMethod = 'Tunai',
    String receiptNumber = '',
    String receiptName = '',
    String? receiptBase64,
    ProofStatus? proofStatus,
    String? fundRequestId,
    String note = '',
  }) {
    if (activeEventLocked || !canEditFinance || amount <= 0) return false;
    final TransactionItem item = TransactionItem(
      id: _nextId('trx'),
      title: title,
      category: category,
      amount: amount,
      isIncome: isIncome,
      date: date ?? _now(),
      committeeId: activeCommittee?.id,
      division: division.trim(),
      payee: payee.trim(),
      paymentMethod: paymentMethod,
      receiptNumber: receiptNumber.trim(),
      receiptName: receiptName.trim(),
      receiptBase64: receiptBase64,
      proofStatus: proofStatus ??
          (receiptName.trim().isNotEmpty || (receiptBase64?.isNotEmpty ?? false)
              ? ProofStatus.terlampir
              : ProofStatus.belumAda),
      recordedBy: actorName,
      fundRequestId: fundRequestId,
      note: note.trim(),
    );
    transactions.insert(0, item);
    if (fundRequestId != null) {
      final FundRequest? request = activeCommittee?.fundRequests
          .where((FundRequest r) => r.id == fundRequestId)
          .firstOrNull;
      if (request != null && !request.transactionIds.contains(item.id)) {
        request.transactionIds.add(item.id);
      }
    }
    _auditFinance(
      isIncome ? 'catat_pemasukan' : 'catat_pengeluaran',
      'berhasil',
      detail: '${item.division.isEmpty ? '-' : item.division}: '
          '$title ${formatRupiah(amount)}',
    );
    _notify(
      isIncome ? 'Pemasukan tercatat' : 'Pengeluaran tercatat',
      '$title sebesar ${formatRupiah(amount)} ($category).',
      NotifKind.keuangan,
    );
    _persistGroupState();
    notifyListeners();
    return true;
  }

  bool updateTransaction({
    required String id,
    required String title,
    required String category,
    required int amount,
    required bool isIncome,
    DateTime? date,
    String? division,
    String? payee,
    String? paymentMethod,
    String? receiptNumber,
    String? receiptName,
    String? receiptBase64,
    ProofStatus? proofStatus,
    String? fundRequestId,
    String? note,
  }) {
    if (activeEventLocked || !canEditFinance || amount <= 0) return false;
    for (final TransactionItem item in transactions) {
      if (item.id != id) continue;
      if (_committeeClosed(item.committeeId)) return false;
      item
        ..title = title
        ..category = category
        ..amount = amount
        ..isIncome = isIncome;
      if (date != null) item.date = date;
      if (division != null) item.division = division.trim();
      if (payee != null) item.payee = payee.trim();
      if (paymentMethod != null) item.paymentMethod = paymentMethod;
      if (receiptNumber != null) item.receiptNumber = receiptNumber.trim();
      if (receiptName != null) item.receiptName = receiptName.trim();
      if (receiptBase64 != null) item.receiptBase64 = receiptBase64;
      if (proofStatus != null) item.proofStatus = proofStatus;
      if (fundRequestId != null) item.fundRequestId = fundRequestId;
      if (note != null) item.note = note.trim();
      _auditFinance(
        'ubah_transaksi',
        'berhasil',
        detail: '$title ${formatRupiah(amount)}',
      );
      _persistGroupState();
      notifyListeners();
      return true;
    }
    return false;
  }

  bool deleteTransaction(String id) {
    if (activeEventLocked || !canEditFinance) return false;
    if (transactions.any(
      (TransactionItem t) => t.id == id && _committeeClosed(t.committeeId),
    )) {
      return false;
    }
    final TransactionItem? removed =
        transactions.where((TransactionItem t) => t.id == id).firstOrNull;
    transactions.removeWhere((TransactionItem t) => t.id == id);
    if (removed != null) {
      _auditFinance(
        'hapus_transaksi',
        'berhasil',
        detail: '${removed.title} ${formatRupiah(removed.amount)}',
      );
    }
    _persistGroupState();
    notifyListeners();
    return true;
  }

  /// Kembalikan transaksi yang baru dihapus (aksi Urungkan).
  void restoreTransaction(TransactionItem item, int index) {
    if (activeEventLocked || _committeeClosed(item.committeeId)) return;
    if (transactions.any((TransactionItem t) => t.id == item.id)) return;
    transactions.insert(index.clamp(0, transactions.length), item);
    _persistGroupState();
    notifyListeners();
  }

  /// Terapkan metode manajemen proyek ke sebuah tim: setiap langkah metode
  /// menjadi satu jadwal dan satu tugas mulai hari ini.
  bool applyMethod(ProjectMethod method, String teamId) {
    // Metode menghasilkan jadwal, jadi mengikuti aturan jadwal.
    if (activeEventLocked || !canEditSchedule) return false;
    final Team? team = teamById(teamId);
    if (team == null) {
      return false;
    }
    final DateTime today = DateTime.now();
    final String assignee =
        team.members.isNotEmpty ? team.members.first : 'Koordinator Tim';
    for (final MethodStep step in method.steps) {
      final DateTime start = today.add(Duration(days: step.offsetDays));
      schedules.add(
        ScheduleItem(
          id: _nextId('jadwal'),
          title: '${method.name}: ${step.name}',
          teamId: teamId,
          date: DateTime(start.year, start.month, start.day),
          startHour: 9,
          durationHours: 2,
          method: method.name,
          committeeId: activeCommittee?.id,
        ),
      );
      tasks.add(
        TaskItem(
          id: _nextId('tugas'),
          title: step.taskTitle,
          teamId: teamId,
          assignee: assignee,
          due: start.add(Duration(days: step.durationDays)),
          priority: Priority.sedang,
          method: method.name,
          committeeId: activeCommittee?.id,
        ),
      );
    }
    _notify(
      'Metode ${method.name} diterapkan',
      '${method.steps.length} jadwal dan ${method.steps.length} tugas '
          'dibuat untuk tim ${team.name}.',
      NotifKind.sistem,
    );
    _persistGroupState();
    notifyListeners();
    return true;
  }

  /// Periksa jadwal/tugas yang jatuh tempo hari ini atau lewat tenggat,
  /// lalu buat notifikasi pengingatnya.
  int checkDueReminders() {
    final DateTime now = DateTime.now();
    int created = 0;
    for (final TaskItem task in activeTasks) {
      if (task.status == TaskStatus.done) {
        continue;
      }
      if (task.isOverdue) {
        _notify(
          'Tugas lewat tenggat',
          '"${task.title}" (${task.assignee}) lewat tenggat '
              '${labelRelatif(task.due)}.',
          NotifKind.tugas,
        );
        created++;
      } else if (isSameDay(task.due, now)) {
        _notify(
          'Tugas jatuh tempo hari ini',
          '"${task.title}" (${task.assignee}) harus selesai hari ini.',
          NotifKind.tugas,
        );
        created++;
      }
    }
    for (final ScheduleItem s in todaySchedules) {
      _notify(
        'Jadwal hari ini',
        '"${s.title}" pukul ${formatJam(s.startHour)} '
            '(${teamName(s.teamId)}).',
        NotifKind.jadwal,
      );
      created++;
    }
    if (created > 0) {
      _persistGroupState();
      notifyListeners();
    }
    return created;
  }

  void markNotificationRead(String id) {
    for (final AppNotification n in notifications) {
      if (n.id == id) {
        n.read = true;
        break;
      }
    }
    _persistGroupState();
    notifyListeners();
  }

  void markAllNotificationsRead() {
    for (final AppNotification n in activeNotifications) {
      n.read = true;
    }
    _persistGroupState();
    notifyListeners();
  }

  /// Tandai hanya pemberitahuan diskusi acara aktif sebagai dibaca
  /// (aksi lonceng di halaman Diskusi).
  void markDiscussionNotificationsRead() {
    for (final AppNotification n in activeNotifications) {
      if (n.kind == NotifKind.diskusi) n.read = true;
    }
    _persistGroupState();
    notifyListeners();
  }

  /// Kirim pesan ke Diskusi acara aktif.
  ///
  /// Pesan tersimpan lokal dan ikut antrean sinkronisasi real-time
  /// lewat [_persistGroupState]. Pengirim tidak menerima notifikasi
  /// untuk pesannya sendiri; perangkat anggota lain menerima
  /// notifikasi diskusi saat pesan tiba lewat server.
  /// Mengembalikan false bila pesan kosong atau acara terkunci.
  bool addDiscussionMessage(String body) {
    final String text = body.trim();
    if (text.isEmpty || activeEventLocked) return false;
    final DateTime now = _now();
    discussions.add(
      DiscussionMessage(
        id: _nextId('diskusi'),
        author: actorName,
        body: text,
        createdAt: now,
        committeeId: activeCommittee?.id,
        updatedAt: now,
      ),
    );
    _persistGroupState();
    notifyListeners();
    return true;
  }

  // Pengaturan ---------------------------------------------------------------

  void setLanguage(AppLanguage value) {
    language = value;
    _persist(
      (SharedPreferences prefs) => prefs.setString(_kLanguage, value.code),
    );
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    _persist(
      (SharedPreferences prefs) => prefs.setString(_kThemeMode, mode.name),
    );
    notifyListeners();
  }

  void setAccent(Color color) {
    accent = color;
    _persist(
      (SharedPreferences prefs) => prefs.setInt(_kAccent, color.toARGB32()),
    );
    notifyListeners();
  }

  void setNotificationsEnabled(bool enabled) {
    notificationsEnabled = enabled;
    _persist(
      (SharedPreferences prefs) => prefs.setBool(_kNotifications, enabled),
    );
    notifyListeners();
  }

  /// Reset data contoh ke data contoh awal (profil & tema tidak diubah).
  void resetSampleData() => loadSampleData();

  void clearAllData() {
    teams.clear();
    schedules.clear();
    tasks.clear();
    transactions.clear();
    notifications.clear();
    discussions.clear();
    committees.clear();
    aiProposals.clear();
    financeAuditLog.clear();
    currentMemberIds.clear();
    activeCommitteeId = null;
    actingPositionId = null;
    _persistGroupState();
    notifyListeners();
  }

  // Data contoh --------------------------------------------------------------

  /// Isi data contoh relatif terhadap hari ini agar Beranda, grafik, dan
  /// screenshot selalu terlihat hidup. Dapat dikosongkan dari Pengaturan.
  void loadSampleData({bool notify = true}) {
    teams.clear();
    schedules.clear();
    tasks.clear();
    transactions.clear();
    notifications.clear();
    discussions.clear();
    committees.clear();
    aiProposals.clear();
    financeAuditLog.clear();
    currentMemberIds.clear();

    final DateTime now = DateTime.now();
    DateTime day(int offset) =>
        DateTime(now.year, now.month, now.day).add(Duration(days: offset));
    DateTime monthDay(int monthsAgo, int d) =>
        DateTime(now.year, now.month - monthsAgo, d);

    final Team produk = Team(
      id: _nextId('team'),
      name: 'Tim Produk',
      color: teamColors[0],
      members: <String>['Alya', 'Bima', 'Citra'],
    );
    final Team pemasaran = Team(
      id: _nextId('team'),
      name: 'Tim Pemasaran',
      color: teamColors[1],
      members: <String>['Dimas', 'Eka'],
    );
    final Team operasional = Team(
      id: _nextId('team'),
      name: 'Tim Operasional',
      color: teamColors[2],
      members: <String>['Fajar', 'Gita', 'Hadi', 'Intan'],
    );
    teams.addAll(<Team>[produk, pemasaran, operasional]);

    schedules.addAll(<ScheduleItem>[
      ScheduleItem(
        id: _nextId('jadwal'),
        title: 'Daily Scrum — Sprint 12',
        teamId: produk.id,
        date: day(0),
        startHour: 9,
        durationHours: 1,
        method: 'Agile Scrum',
      ),
      ScheduleItem(
        id: _nextId('jadwal'),
        title: 'Review desain halaman arahan',
        teamId: pemasaran.id,
        date: day(0),
        startHour: 13,
        durationHours: 2,
      ),
      ScheduleItem(
        id: _nextId('jadwal'),
        title: 'Waterfall: Gerbang Analisis Kebutuhan',
        teamId: operasional.id,
        date: day(1),
        startHour: 10,
        durationHours: 2,
        method: 'Waterfall',
      ),
      ScheduleItem(
        id: _nextId('jadwal'),
        title: 'Sprint Planning Sprint 13',
        teamId: produk.id,
        date: day(3),
        startHour: 9,
        durationHours: 3,
        method: 'Agile Scrum',
      ),
      ScheduleItem(
        id: _nextId('jadwal'),
        title: 'Presentasi laporan keuangan bulanan',
        teamId: operasional.id,
        date: day(5),
        startHour: 14,
        durationHours: 2,
      ),
      ScheduleItem(
        id: _nextId('jadwal'),
        title: 'Peluncuran kampanye akhir tahun',
        teamId: pemasaran.id,
        date: day(7),
        startHour: 10,
        durationHours: 2,
      ),
    ]);

    tasks.addAll(<TaskItem>[
      TaskItem(
        id: _nextId('tugas'),
        title: 'Finalisasi prototipe fitur notifikasi',
        teamId: produk.id,
        assignee: 'Alya',
        due: day(0),
        priority: Priority.tinggi,
        status: TaskStatus.doing,
        method: 'Agile Scrum',
      ),
      TaskItem(
        id: _nextId('tugas'),
        title: 'Susun dokumen kebutuhan (SRS) v2',
        teamId: operasional.id,
        assignee: 'Fajar',
        due: day(1),
        priority: Priority.tinggi,
        status: TaskStatus.doing,
        method: 'Waterfall',
      ),
      TaskItem(
        id: _nextId('tugas'),
        title: 'Desain banner kampanye Desember',
        teamId: pemasaran.id,
        assignee: 'Eka',
        due: day(2),
        priority: Priority.sedang,
        status: TaskStatus.todo,
      ),
      TaskItem(
        id: _nextId('tugas'),
        title: 'Hitung jalur kritis proyek migrasi',
        teamId: operasional.id,
        assignee: 'Gita',
        due: day(4),
        priority: Priority.sedang,
        status: TaskStatus.todo,
        method: 'CPM',
      ),
      TaskItem(
        id: _nextId('tugas'),
        title: 'Estimasi PERT modul pembayaran',
        teamId: produk.id,
        assignee: 'Bima',
        due: day(6),
        priority: Priority.rendah,
        status: TaskStatus.todo,
        method: 'PERT',
      ),
      TaskItem(
        id: _nextId('tugas'),
        title: 'Perbarui papan Kanban dukungan',
        teamId: operasional.id,
        assignee: 'Hadi',
        due: day(-1),
        priority: Priority.sedang,
        status: TaskStatus.done,
        method: 'Kanban',
      ),
      TaskItem(
        id: _nextId('tugas'),
        title: 'Rilis catatan versi 1.4',
        teamId: produk.id,
        assignee: 'Citra',
        due: day(-2),
        priority: Priority.rendah,
        status: TaskStatus.done,
      ),
    ]);

    void trx(
      String title,
      String category,
      int amount,
      bool income,
      DateTime date,
    ) {
      transactions.add(
        TransactionItem(
          id: _nextId('trx'),
          title: title,
          category: category,
          amount: amount,
          isIncome: income,
          date: date,
        ),
      );
    }

    // Arus kas 6 bulan terakhir.
    const List<int> incomeByMonth = <int>[
      42000000,
      45500000,
      51000000,
      48750000,
      56300000,
      61250000,
    ];
    const List<int> expenseByMonth = <int>[
      31800000,
      33400000,
      35900000,
      34150000,
      38700000,
      40250000,
    ];
    for (int i = 0; i < 6; i++) {
      final int ago = 5 - i;
      trx(
        'Pendapatan proyek klien',
        'Pendapatan',
        incomeByMonth[i],
        true,
        monthDay(ago, 5),
      );
      trx(
        'Gaji & operasional tim',
        'Operasional',
        (expenseByMonth[i] * 0.62).round(),
        false,
        monthDay(ago, 25),
      );
      trx(
        'Iklan & pemasaran',
        'Pemasaran',
        (expenseByMonth[i] * 0.18).round(),
        false,
        monthDay(ago, 12),
      );
      trx(
        'Perangkat lunak & server',
        'Teknologi',
        (expenseByMonth[i] * 0.12).round(),
        false,
        monthDay(ago, 15),
      );
      trx(
        'Transportasi & konsumsi',
        'Lainnya',
        expenseByMonth[i] -
            (expenseByMonth[i] * 0.62).round() -
            (expenseByMonth[i] * 0.18).round() -
            (expenseByMonth[i] * 0.12).round(),
        false,
        monthDay(ago, 18),
      );
    }
    transactions.sort((a, b) => b.date.compareTo(a.date));

    // Panitia contoh: nama orang selaras dengan penanggung jawab tugas
    // contoh agar pembagian tugas terlihat pada pohon struktur.
    final Committee sampleCommittee = Committee(
      id: _nextId('panitia'),
      name: 'Panitia Seminar Teknologi 2026',
      eventName: 'Seminar Teknologi 2026',
      eventDate: day(30),
      inviteCode: _uniqueInviteCode(),
      isSample: true,
    );
    final Map<String, Position> sampleByTitle = <String, Position>{};
    void samplePosition(
      String title,
      String person,
      CommitteeRole role, {
      String division = '',
      String? parentTitle,
    }) {
      final Position position = Position(
        id: _nextId('jabatan'),
        title: title,
        personName: person,
        role: role,
        division: division,
        parentId: parentTitle == null ? null : sampleByTitle[parentTitle]?.id,
        description: role.description,
      );
      sampleByTitle[title] = position;
      sampleCommittee.positions.add(position);
      sampleCommittee.members.add(
        GroupMember(
          id: _nextId('anggota'),
          profileName: person,
          role: role,
          positionId: position.id,
          positionTitle: title,
          division: division,
          isOnline: const <String>{
            'Alya',
            'Bima',
            'Dimas',
            'Eka',
            'Gita',
          }.contains(person),
          joinedAt: day(-14 + sampleCommittee.members.length),
        ),
      );
    }

    samplePosition('Ketua', 'Alya', CommitteeRole.ketua);
    samplePosition(
      'Wakil Ketua',
      'Bima',
      CommitteeRole.wakilKetua,
      parentTitle: 'Ketua',
    );
    samplePosition(
      'Sekretaris',
      'Citra',
      CommitteeRole.sekretaris,
      parentTitle: 'Ketua',
    );
    samplePosition(
      'Bendahara',
      'Dimas',
      CommitteeRole.bendahara,
      parentTitle: 'Ketua',
    );
    samplePosition(
      'Koordinator Acara',
      'Eka',
      CommitteeRole.koordinator,
      division: 'Acara',
      parentTitle: 'Wakil Ketua',
    );
    samplePosition(
      'Koordinator Perlengkapan',
      'Fajar',
      CommitteeRole.koordinator,
      division: 'Perlengkapan',
      parentTitle: 'Wakil Ketua',
    );
    samplePosition(
      'Anggota Acara',
      'Gita',
      CommitteeRole.anggota,
      division: 'Acara',
      parentTitle: 'Koordinator Acara',
    );
    samplePosition(
      'Anggota Perlengkapan',
      'Hadi',
      CommitteeRole.anggota,
      division: 'Perlengkapan',
      parentTitle: 'Koordinator Perlengkapan',
    );
    samplePosition(
      'Anggota Humas',
      'Intan',
      CommitteeRole.anggota,
      division: 'Humas',
      parentTitle: 'Wakil Ketua',
    );
    sampleCommittee.budgets.addAll(<DivisionBudget>[
      DivisionBudget(division: 'Acara', limitAmount: 15000000),
      DivisionBudget(division: 'Perlengkapan', limitAmount: 10000000),
      DivisionBudget(division: 'Humas', limitAmount: 5000000),
      DivisionBudget(division: 'Konsumsi', limitAmount: 8000000),
      DivisionBudget(division: 'Dokumentasi', limitAmount: 2000000),
    ]);
    sampleCommittee.fundRequests.addAll(<FundRequest>[
      FundRequest(
        id: _nextId('pengajuan'),
        division: 'Acara',
        title: 'Sewa sound system dan panggung',
        amount: 6500000,
        requesterName: 'Eka',
        createdAt: day(-1),
      ),
      FundRequest(
        id: _nextId('pengajuan'),
        division: 'Humas',
        title: 'Cetak poster dan banner',
        amount: 1750000,
        requesterName: 'Intan',
        status: FundRequestStatus.diperiksaBendahara,
        createdAt: day(-2),
      ),
    ]);
    transactions.addAll(<TransactionItem>[
      TransactionItem(
        id: _nextId('trx'),
        title: 'DP sewa venue dan sound system',
        category: 'Acara',
        amount: 9500000,
        isIncome: false,
        date: day(-3),
        committeeId: sampleCommittee.id,
        division: 'Acara',
      ),
      TransactionItem(
        id: _nextId('trx'),
        title: 'Sewa kursi, meja, dan tenda',
        category: 'Perlengkapan',
        amount: 7250000,
        isIncome: false,
        date: day(-4),
        committeeId: sampleCommittee.id,
        division: 'Perlengkapan',
      ),
      TransactionItem(
        id: _nextId('trx'),
        title: 'Iklan dan materi publikasi',
        category: 'Humas',
        amount: 2100000,
        isIncome: false,
        date: day(-5),
        committeeId: sampleCommittee.id,
        division: 'Humas',
      ),
      TransactionItem(
        id: _nextId('trx'),
        title: 'DP konsumsi peserta',
        category: 'Konsumsi',
        amount: 3400000,
        isIncome: false,
        date: day(-2),
        committeeId: sampleCommittee.id,
        division: 'Konsumsi',
      ),
    ]);
    transactions.sort((a, b) => b.date.compareTo(a.date));
    committees.add(sampleCommittee);
    activeCommitteeId = sampleCommittee.id;
    actingPositionId = sampleCommittee.chair?.id;

    // Contoh draft Usulan AI: belum resmi, menunggu persetujuan.
    aiProposals.addAll(<AiProposal>[
      AiProposal(
        id: _nextId('usulan'),
        kind: 'tugas',
        title: 'Susun rundown menit-per-menit acara',
        division: 'Acara',
        assignee: 'Eka',
        date: day(7),
        teamId: teams.first.id,
        priority: Priority.tinggi,
        committeeId: sampleCommittee.id,
        positionId: sampleByTitle['Koordinator Acara']?.id,
        source: 'Generator AI lokal',
        createdAt: day(-1),
      ),
      AiProposal(
        id: _nextId('usulan'),
        kind: 'tugas',
        title: 'Cek ulang daftar perlengkapan panggung',
        division: 'Perlengkapan',
        assignee: 'Fajar',
        date: day(9),
        teamId: teams.first.id,
        committeeId: sampleCommittee.id,
        positionId: sampleByTitle['Koordinator Perlengkapan']?.id,
        source: 'Generator AI lokal',
        createdAt: day(-1),
      ),
      AiProposal(
        id: _nextId('usulan'),
        kind: 'jadwal',
        title: 'Gladi bersih panitia',
        division: 'Acara',
        assignee: 'Eka',
        date: day(28),
        teamId: teams.first.id,
        startHour: 15,
        durationHours: 2,
        committeeId: sampleCommittee.id,
        positionId: sampleByTitle['Koordinator Acara']?.id,
        source: 'Generator AI lokal',
        createdAt: day(-1),
      ),
    ]);

    notifications.addAll(<AppNotification>[
      AppNotification(
        id: _nextId('notif'),
        title: 'Tugas jatuh tempo hari ini',
        body: '"Finalisasi prototipe fitur notifikasi" (Alya) harus selesai '
            'hari ini.',
        date: now,
        kind: NotifKind.tugas,
      ),
      AppNotification(
        id: _nextId('notif'),
        title: 'Jadwal hari ini',
        body: '"Daily Scrum — Sprint 12" pukul 09.00 (Tim Produk).',
        date: now,
        kind: NotifKind.jadwal,
      ),
      AppNotification(
        id: _nextId('notif'),
        title: 'Pemasukan tercatat',
        body: 'Pendapatan proyek klien sebesar Rp61.250.000 (Pendapatan).',
        date: day(-1),
        kind: NotifKind.keuangan,
        read: true,
      ),
      AppNotification(
        id: _nextId('notif'),
        title: 'Metode Waterfall diterapkan',
        body: '6 jadwal dan 6 tugas dibuat untuk tim Operasional.',
        date: day(-2),
        kind: NotifKind.sistem,
        read: true,
      ),
    ]);

    discussions.addAll(<DiscussionMessage>[
      DiscussionMessage(
        id: _nextId('diskusi'),
        author: 'Raka',
        body: 'Rundown gladi bersih sudah kuperbarui. '
            'Mohon dicek sebelum rapat sore ini.',
        createdAt: now.subtract(const Duration(hours: 2)),
        committeeId: sampleCommittee.id,
      ),
      DiscussionMessage(
        id: _nextId('diskusi'),
        author: 'Putri',
        body: 'Siap, bagian konsumsi sudah sesuai. '
            'Nanti kubawa daftar finalnya.',
        createdAt: now.subtract(const Duration(minutes: 35)),
        committeeId: sampleCommittee.id,
      ),
    ]);
    notifications.insert(
      0,
      AppNotification(
        id: _nextId('notif-diskusi'),
        title: 'Pesan diskusi baru dari Putri',
        body: 'Siap, bagian konsumsi sudah sesuai. '
            'Nanti kubawa daftar finalnya.',
        date: now.subtract(const Duration(minutes: 35)),
        kind: NotifKind.diskusi,
        committeeId: sampleCommittee.id,
      ),
    );

    // Semua data contoh terikat panitia contoh agar acara nyata bersih.
    for (final Team team in teams) {
      team.committeeId = sampleCommittee.id;
    }
    for (final ScheduleItem item in schedules) {
      item.committeeId = sampleCommittee.id;
    }
    for (final TaskItem item in tasks) {
      item.committeeId = sampleCommittee.id;
    }
    for (final TransactionItem item in transactions) {
      item.committeeId ??= sampleCommittee.id;
      if (item.recordedBy.isEmpty) item.recordedBy = 'Dimas (contoh)';
    }
    for (final AppNotification item in notifications) {
      item.committeeId = sampleCommittee.id;
    }
    _persistGroupState();
    if (notify) {
      notifyListeners();
    }
  }
}
