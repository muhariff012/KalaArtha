import 'dart:convert';

import 'package:http/http.dart' as http;

/// Klien sinkronisasi real-time KalaArtha.
///
/// Kontrak API server pendamping (lihat docs/integrasi-realtime-mcp.md):
/// - GET  /health -> {ok, service, version}
/// - GET  /v1/events/{eventId}/state -> {revision, updatedAt, state}
/// - PUT  /v1/events/{eventId}/state
///        {baseRevision, state, clientId} -> {revision, updatedAt}
///        atau 409 {revision, state} bila baseRevision kedaluwarsa.
/// Autentikasi: header `Authorization: Bearer <token>`.
///
/// Token hanya dikirim ke server yang diisi pengguna di Pengaturan,
/// tidak pernah ditulis ke log/ekspor/backup.

/// Keadaan indikator server real-time yang terlihat pengguna.
///
/// Ini berbeda dari status Online/Offline perangkat: perangkat bisa
/// online, tetapi server KalaArtha tetap belum diatur atau tidak
/// menjawab.
enum RealtimeConnectionState {
  local,
  notConfigured,
  notChecked,
  checking,
  connected,
  syncing,
  pending,
  disconnected,
  conflict,
}

extension RealtimeConnectionStateLabel on RealtimeConnectionState {
  String get label {
    switch (this) {
      case RealtimeConnectionState.local:
        return 'Mode lokal';
      case RealtimeConnectionState.notConfigured:
        return 'Server belum diatur';
      case RealtimeConnectionState.notChecked:
        return 'Server belum dites';
      case RealtimeConnectionState.checking:
        return 'Memeriksa server…';
      case RealtimeConnectionState.connected:
        return 'Server terhubung';
      case RealtimeConnectionState.syncing:
        return 'Menyinkronkan…';
      case RealtimeConnectionState.pending:
        return 'Menunggu sinkron';
      case RealtimeConnectionState.disconnected:
        return 'Server tidak terhubung';
      case RealtimeConnectionState.conflict:
        return 'Konflik sinkron';
    }
  }

  String get shortLabel {
    switch (this) {
      case RealtimeConnectionState.local:
        return 'Lokal';
      case RealtimeConnectionState.notConfigured:
        return 'Belum diatur';
      case RealtimeConnectionState.notChecked:
        return 'Belum dites';
      case RealtimeConnectionState.checking:
        return 'Memeriksa…';
      case RealtimeConnectionState.connected:
        return 'Terhubung';
      case RealtimeConnectionState.syncing:
        return 'Sinkron…';
      case RealtimeConnectionState.pending:
        return 'Menunggu';
      case RealtimeConnectionState.disconnected:
        return 'Putus';
      case RealtimeConnectionState.conflict:
        return 'Konflik';
    }
  }

  String labelFor(bool english) {
    if (!english) return label;
    switch (this) {
      case RealtimeConnectionState.local:
        return 'Local mode';
      case RealtimeConnectionState.notConfigured:
        return 'Server not set up';
      case RealtimeConnectionState.notChecked:
        return 'Server not tested';
      case RealtimeConnectionState.checking:
        return 'Checking server…';
      case RealtimeConnectionState.connected:
        return 'Server connected';
      case RealtimeConnectionState.syncing:
        return 'Syncing…';
      case RealtimeConnectionState.pending:
        return 'Waiting to sync';
      case RealtimeConnectionState.disconnected:
        return 'Server disconnected';
      case RealtimeConnectionState.conflict:
        return 'Sync conflict';
    }
  }

  String shortLabelFor(bool english) {
    if (!english) return shortLabel;
    switch (this) {
      case RealtimeConnectionState.local:
        return 'Local';
      case RealtimeConnectionState.notConfigured:
        return 'Not set up';
      case RealtimeConnectionState.notChecked:
        return 'Not tested';
      case RealtimeConnectionState.checking:
        return 'Checking…';
      case RealtimeConnectionState.connected:
        return 'Connected';
      case RealtimeConnectionState.syncing:
        return 'Syncing…';
      case RealtimeConnectionState.pending:
        return 'Waiting';
      case RealtimeConnectionState.disconnected:
        return 'Offline';
      case RealtimeConnectionState.conflict:
        return 'Conflict';
    }
  }
}

/// Validasi URL server yang akan menerima token.
///
/// HTTPS selalu boleh. HTTP hanya untuk localhost/jaringan lokal
/// (uji di Wi-Fi sendiri); HTTP ke internet publik ditolak agar
/// token dan data acara tidak lewat jaringan tanpa enkripsi.
String? validateServerUrl(String raw) {
  final String value = raw.trim();
  if (value.isEmpty) return 'Isi URL server dulu.';
  final Uri? uri = Uri.tryParse(value);
  if (uri == null || uri.host.isEmpty) {
    return 'URL server tidak valid. Contoh: https://server-anda.example:8787';
  }
  if (uri.scheme == 'https') return null;
  if (uri.scheme != 'http') {
    return 'URL harus diawali https:// (atau http:// untuk jaringan lokal).';
  }
  final String host = uri.host.toLowerCase();
  final bool local = host == 'localhost' ||
      host.endsWith('.local') ||
      host == '::1' ||
      RegExp(r'^127\.\d+\.\d+\.\d+$').hasMatch(host) ||
      RegExp(r'^10\.\d+\.\d+\.\d+$').hasMatch(host) ||
      RegExp(r'^192\.168\.\d+\.\d+$').hasMatch(host) ||
      RegExp(r'^172\.(1[6-9]|2\d|3[01])\.\d+\.\d+$').hasMatch(host);
  if (local) return null;
  return 'HTTP ke internet publik ditolak demi keamanan token. '
      'Pakai HTTPS (reverse proxy) untuk server di internet, atau '
      'http:// hanya untuk localhost/jaringan lokal.';
}

class SyncApiClient {
  SyncApiClient({
    required this.baseUrl,
    required this.token,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final String token;
  final http.Client _client;

  String get _root => baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  Map<String, String> get _headers => <String, String>{
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      };

  Future<Map<String, dynamic>> health() async {
    final http.Response response = await _client
        .get(Uri.parse('$_root/health'), headers: _headers)
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw SyncException(
        'Server menjawab ${response.statusCode} untuk /health.',
      );
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Null bila acara belum ada di server.
  Future<RemoteEventState?> fetchState(String eventId) async {
    final http.Response response = await _client
        .get(
          Uri.parse('$_root/v1/events/$eventId/state'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw SyncException(
        'Gagal mengambil data server (${response.statusCode}).',
      );
    }
    final Map<String, dynamic> body =
        jsonDecode(response.body) as Map<String, dynamic>;
    return RemoteEventState(
      revision: (body['revision'] as num?)?.toInt() ?? 0,
      state: body['state'] as Map<String, dynamic>? ?? <String, dynamic>{},
    );
  }

  /// Mengembalikan revisi baru. Melempar [SyncConflictException]
  /// berisi keadaan server terbaru bila baseRevision tidak cocok.
  Future<int> pushState(
    String eventId, {
    required int baseRevision,
    required Map<String, dynamic> state,
    required String clientId,
  }) async {
    final http.Response response = await _client
        .put(
          Uri.parse('$_root/v1/events/$eventId/state'),
          headers: _headers,
          body: jsonEncode(<String, dynamic>{
            'baseRevision': baseRevision,
            'state': state,
            'clientId': clientId,
          }),
        )
        .timeout(const Duration(seconds: 20));
    final Map<String, dynamic> body =
        jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 409) {
      throw SyncConflictException(
        RemoteEventState(
          revision: (body['revision'] as num?)?.toInt() ?? 0,
          state: body['state'] as Map<String, dynamic>? ?? <String, dynamic>{},
        ),
      );
    }
    if (response.statusCode != 200) {
      throw SyncException(
        'Gagal mengirim data ke server (${response.statusCode}).',
      );
    }
    return (body['revision'] as num?)?.toInt() ?? baseRevision + 1;
  }
}

class RemoteEventState {
  const RemoteEventState({required this.revision, required this.state});

  final int revision;
  final Map<String, dynamic> state;
}

class SyncException implements Exception {
  const SyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SyncConflictException implements Exception {
  const SyncConflictException(this.remote);

  final RemoteEventState remote;
}

/// Hasil penggabungan keadaan lokal dan server.
class MergeResult {
  const MergeResult({
    required this.state,
    required this.financeConflicts,
    required this.changed,
  });

  final Map<String, dynamic> state;

  /// Jumlah data keuangan (transaksi/pengajuan) dengan id sama tetapi
  /// isi berbeda. Keuangan tidak pernah ditimpa diam-diam: bila > 0,
  /// sinkronisasi berhenti dan meminta penyelesaian manual manusia.
  final int financeConflicts;
  final bool changed;
}

DateTime _updatedAt(Map<String, dynamic> item) =>
    DateTime.tryParse(item['updatedAt'] as String? ?? '') ??
    DateTime.fromMillisecondsSinceEpoch(0);

/// Gabungkan dua keadaan acara (format backup kalaartha-backup-v1).
///
/// - Tugas, jadwal & pesan diskusi: union per id, last-write-wins berdasarkan
///   `updatedAt`.
/// - Transaksi & pengajuan dana: union per id; id sama isi berbeda =
///   konflik keuangan (tidak ditimpa).
/// - Anggota/jabatan/pagu/RAB: union per id/nama, versi lokal menang
///   untuk id yang sama (struktur diatur ketua).
/// - Penghapusan belum menyebar antar-perangkat pada versi ini.
MergeResult mergeEventStates(
  Map<String, dynamic> local,
  Map<String, dynamic> remote,
) {
  int financeConflicts = 0;
  bool changed = false;

  List<Map<String, dynamic>> rows(Map<String, dynamic> state, String key) =>
      (state[key] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .toList();

  List<Map<String, dynamic>> mergeLww(String key) {
    final Map<String, Map<String, dynamic>> byId =
        <String, Map<String, dynamic>>{};
    for (final Map<String, dynamic> item in rows(remote, key)) {
      byId[item['id'] as String? ?? ''] = item;
    }
    for (final Map<String, dynamic> item in rows(local, key)) {
      final String id = item['id'] as String? ?? '';
      final Map<String, dynamic>? existing = byId[id];
      if (existing == null) {
        byId[id] = item;
        changed = true;
      } else if (_updatedAt(item).isAfter(_updatedAt(existing))) {
        byId[id] = item;
        changed = true;
      } else if (jsonEncode(existing) != jsonEncode(item)) {
        changed = true;
      }
    }
    return byId.values.toList();
  }

  List<Map<String, dynamic>> mergeFinance(String key) {
    final Map<String, Map<String, dynamic>> byId =
        <String, Map<String, dynamic>>{};
    for (final Map<String, dynamic> item in rows(local, key)) {
      byId[item['id'] as String? ?? ''] = item;
    }
    for (final Map<String, dynamic> item in rows(remote, key)) {
      final String id = item['id'] as String? ?? '';
      final Map<String, dynamic>? existing = byId[id];
      if (existing == null) {
        byId[id] = item;
        changed = true;
      } else if (jsonEncode(existing) != jsonEncode(item)) {
        financeConflicts++;
      }
    }
    return byId.values.toList();
  }

  Map<String, dynamic> mergeCommittee() {
    final Map<String, dynamic> localCommittee =
        local['committee'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final Map<String, dynamic> remoteCommittee =
        remote['committee'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final Map<String, dynamic> merged =
        Map<String, dynamic>.from(remoteCommittee);
    for (final MapEntry<String, dynamic> entry in localCommittee.entries) {
      final dynamic remoteValue = merged[entry.key];
      if (remoteValue == null ||
          (remoteValue is String && remoteValue.isEmpty) ||
          (remoteValue is num && remoteValue == 0)) {
        merged[entry.key] = entry.value;
      }
    }
    List<Map<String, dynamic>> unionBy(
      String key,
      String idField, {
      bool finance = false,
    }) {
      final Map<String, Map<String, dynamic>> byId =
          <String, Map<String, dynamic>>{};
      for (final Map<String, dynamic> item in rows(remoteCommittee, key)) {
        byId[item[idField]?.toString() ?? ''] = item;
      }
      for (final Map<String, dynamic> item in rows(localCommittee, key)) {
        final String id = item[idField]?.toString() ?? '';
        final Map<String, dynamic>? existing = byId[id];
        if (existing == null) {
          byId[id] = item;
          changed = true;
        } else if (jsonEncode(existing) != jsonEncode(item)) {
          if (finance) {
            financeConflicts++;
          } else {
            byId[id] = item;
            changed = true;
          }
        }
      }
      return byId.values.toList();
    }

    merged['members'] = unionBy('members', 'id');
    merged['positions'] = unionBy('positions', 'id');
    merged['budgets'] = unionBy('budgets', 'division', finance: true);
    merged['fundRequests'] = unionBy('fundRequests', 'id', finance: true);
    merged['rabItems'] = unionBy('rabItems', 'id', finance: true);
    // Password keuangan tidak pernah ikut sinkronisasi.
    merged.remove('financePasswordSalt');
    merged.remove('financePasswordHash');
    merged.remove('financePasswordIterations');
    return merged;
  }

  final Map<String, dynamic> state = <String, dynamic>{
    'format': 'kalaartha-backup-v1',
    'committee': mergeCommittee(),
    'teams': mergeLww('teams'),
    'schedules': mergeLww('schedules'),
    'tasks': mergeLww('tasks'),
    'transactions': mergeFinance('transactions'),
    'aiProposals': mergeLww('aiProposals'),
    'discussions': mergeLww('discussions'),
    'auditLog': mergeLww('auditLog'),
  };
  return MergeResult(
    state: state,
    financeConflicts: financeConflicts,
    changed: changed,
  );
}
