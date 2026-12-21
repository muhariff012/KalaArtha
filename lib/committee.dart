import 'dart:math';

import 'package:flutter/material.dart';

/// Model panitia, jabatan (pohon struktur), dan peran akses KalaArtha.
///
/// Aturan akses inti:
/// - Bendahara adalah pemilik utama keuangan. Ketua menunjuk siapa
///   Bendahara; Bendahara terpilih menentukan editor keuangan lain
///   ([Position.canEditFinance]). Ketua tidak otomatis dapat mengedit
///   keuangan kecuali dipilih Bendahara.
/// - Jadwal hanya boleh dibuat/diubah Koordinator atau Ketua; jadwal
///   memang berasal dari koordinator, anggota lain hanya melihat.
enum CommitteeRole {
  ketua,
  wakilKetua,
  sekretaris,
  bendahara,
  koordinator,
  anggota
}

extension CommitteeRoleInfo on CommitteeRole {
  String get label {
    switch (this) {
      case CommitteeRole.ketua:
        return 'Ketua';
      case CommitteeRole.wakilKetua:
        return 'Wakil Ketua';
      case CommitteeRole.sekretaris:
        return 'Sekretaris';
      case CommitteeRole.bendahara:
        return 'Bendahara';
      case CommitteeRole.koordinator:
        return 'Koordinator';
      case CommitteeRole.anggota:
        return 'Anggota';
    }
  }

  IconData get icon {
    switch (this) {
      case CommitteeRole.ketua:
        return Icons.workspace_premium;
      case CommitteeRole.wakilKetua:
        return Icons.supervisor_account;
      case CommitteeRole.sekretaris:
        return Icons.description;
      case CommitteeRole.bendahara:
        return Icons.account_balance_wallet;
      case CommitteeRole.koordinator:
        return Icons.hub;
      case CommitteeRole.anggota:
        return Icons.person;
    }
  }

  /// Penjelasan tugas jabatan, ditampilkan saat node pohon diklik.
  String get description {
    switch (this) {
      case CommitteeRole.ketua:
        return 'Memimpin panitia, mengambil keputusan akhir, mengawasi '
            'seluruh bidang, menunjuk Bendahara dari anggota grup, dan '
            'menyetujui pengajuan dana setelah diperiksa Bendahara.';
      case CommitteeRole.wakilKetua:
        return 'Membantu dan menggantikan Ketua bila berhalangan, serta '
            'mengkoordinasikan para koordinator bidang.';
      case CommitteeRole.sekretaris:
        return 'Mengurus administrasi: surat-menyurat, notulen rapat, '
            'arsip dokumen, dan daftar hadir.';
      case CommitteeRole.bendahara:
        return 'Pemilik utama keuangan panitia: mencatat pemasukan dan '
            'pengeluaran, memilih siapa saja yang boleh ikut mengedit '
            'keuangan, memeriksa pengajuan dana, menyusun anggaran '
            'divisi, dan membuat laporan pertanggungjawaban dana.';
      case CommitteeRole.koordinator:
        return 'Memimpin satu bidang, membagi tugas ke anggota bidangnya, '
            'dan menyusun jadwal kegiatan bidangnya untuk dibagikan ke '
            'seluruh panitia.';
      case CommitteeRole.anggota:
        return 'Melaksanakan tugas yang dibagikan koordinator bidangnya '
            'dan melaporkan kemajuan pekerjaan.';
    }
  }

  bool get canEditSchedule =>
      this == CommitteeRole.koordinator || this == CommitteeRole.ketua;

  /// Urutan tampil daftar anggota: Ketua paling atas, Anggota paling bawah.
  int get sortOrder => index;

  /// Nilai peran yang disimpan lokal.
  String get databaseValue {
    switch (this) {
      case CommitteeRole.ketua:
        return 'ketua';
      case CommitteeRole.wakilKetua:
        return 'wakil_ketua';
      case CommitteeRole.sekretaris:
        return 'sekretaris';
      case CommitteeRole.bendahara:
        return 'bendahara';
      case CommitteeRole.koordinator:
        return 'koordinator';
      case CommitteeRole.anggota:
        return 'anggota';
    }
  }

  static CommitteeRole fromDatabaseValue(String? value) {
    switch (value) {
      case 'ketua':
        return CommitteeRole.ketua;
      case 'wakil_ketua':
        return CommitteeRole.wakilKetua;
      case 'sekretaris':
        return CommitteeRole.sekretaris;
      case 'bendahara':
        return CommitteeRole.bendahara;
      case 'koordinator':
        return CommitteeRole.koordinator;
      default:
        return CommitteeRole.anggota;
    }
  }
}

/// Huruf/angka kode invite tanpa karakter ambigu (tanpa 0, 1, I, L, O).
const String inviteCodeAlphabet = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';

final RegExp inviteCodePattern =
    RegExp(r'^KALA-[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{6}$');

/// Buat kode invite baru, mis. `KALA-7K2QX9`.
String generateInviteCode([Random? random]) {
  final Random rng = random ?? Random.secure();
  final StringBuffer buffer = StringBuffer('KALA-');
  for (int i = 0; i < 6; i++) {
    buffer.write(inviteCodeAlphabet[rng.nextInt(inviteCodeAlphabet.length)]);
  }
  return buffer.toString();
}

/// Samakan tulisan kode dari pengguna: kapital, buang spasi, dan terima
/// kode tanpa awalan/strip (mis. `7k2 qx9` atau `kala7k2qx9`).
String normalizeInviteCode(String input) {
  String compact = input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (compact.startsWith('KALA')) compact = compact.substring(4);
  if (compact.length == 6) return 'KALA-$compact';
  return compact.isEmpty ? '' : 'KALA-$compact';
}

bool isValidInviteCode(String input) =>
    inviteCodePattern.hasMatch(normalizeInviteCode(input));

/// Ikon bidang/divisi panitia (Material, bukan emoji).
IconData divisionIcon(String division) {
  final String d = division.toLowerCase();
  if (d.contains('acara')) return Icons.celebration;
  if (d.contains('perlengkapan') || d.contains('logistik')) {
    return Icons.inventory_2;
  }
  if (d.contains('humas') || d.contains('publikasi')) return Icons.campaign;
  if (d.contains('konsumsi')) return Icons.restaurant;
  if (d.contains('keamanan')) return Icons.shield;
  if (d.contains('dokumentasi')) return Icons.photo_camera;
  if (d.contains('sponsor') || d.contains('dana')) return Icons.handshake;
  if (d.contains('kesehatan')) return Icons.medical_services;
  if (d.contains('teknis') || d.contains('it')) return Icons.engineering;
  if (d.contains('transport')) return Icons.directions_bus;
  if (d.contains('registrasi') || d.contains('pendaftaran')) {
    return Icons.how_to_reg;
  }
  if (d.contains('materi') || d.contains('narasumber')) return Icons.menu_book;
  return Icons.groups;
}

/// Satu jabatan dalam pohon struktur panitia.
class Position {
  Position({
    required this.id,
    required this.title,
    required this.personName,
    required this.role,
    this.parentId,
    this.division = '',
    this.description = '',
    this.canEditFinance = false,
  });

  final String id;

  /// Nama jabatan, mis. "Ketua", "Koordinator Acara".
  String title;

  /// Nama orang yang menjabat.
  String personName;
  CommitteeRole role;

  /// Jabatan atasan dalam pohon; null untuk Ketua (akar).
  String? parentId;

  /// Bidang/divisi, mis. "Acara", "Perlengkapan". Kosong untuk pengurus inti.
  String division;
  String description;

  /// Editor keuangan yang dipilih Bendahara (di luar Bendahara sendiri).
  bool canEditFinance;

  bool get mayEditFinance => role == CommitteeRole.bendahara || canEditFinance;
  bool get mayEditSchedule => role.canEditSchedule;

  IconData get icon => division.isNotEmpty ? divisionIcon(division) : role.icon;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'personName': personName,
        'role': role.databaseValue,
        'parentId': parentId,
        'division': division,
        'description': description,
        'canEditFinance': canEditFinance,
      };

  factory Position.fromJson(Map<String, dynamic> json) => Position(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? 'Anggota',
        personName: json['personName'] as String? ?? 'Belum diisi',
        role: CommitteeRoleInfo.fromDatabaseValue(json['role'] as String?),
        parentId: json['parentId'] as String?,
        division: json['division'] as String? ?? '',
        description: json['description'] as String? ?? '',
        canEditFinance: json['canEditFinance'] as bool? ?? false,
      );
}

/// Satu pengguna yang sudah bergabung ke grup/panitia.
///
/// Nama dan foto berasal dari profil pengguna tersebut. [role] adalah
/// status jabatan aksesnya; [positionTitle] menyimpan nama jabatan pada
/// pohon struktur bila lebih spesifik (mis. "Koordinator Acara").
class GroupMember {
  GroupMember({
    required this.id,
    required this.profileName,
    required this.role,
    this.positionId,
    this.positionTitle = '',
    this.division = '',
    this.photoBase64,
    this.photoUrl,
    this.canEditFinance = false,
    this.isOnline = false,
    DateTime? joinedAt,
  }) : joinedAt = joinedAt ?? DateTime.now();

  /// ID anggota lokal.
  final String id;
  String profileName;
  CommitteeRole role;
  String? positionId;
  String positionTitle;

  /// Divisi akun ini; pohon struktur dibangun otomatis dari
  /// jabatan + divisi tiap akun anggota.
  String division;
  String? photoBase64;
  String? photoUrl;
  bool canEditFinance;
  bool isOnline;
  final DateTime joinedAt;

  bool get mayEditFinance => role == CommitteeRole.bendahara || canEditFinance;

  String get jabatanLabel =>
      positionTitle.trim().isNotEmpty ? positionTitle.trim() : role.label;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'profileName': profileName,
        'role': role.databaseValue,
        'positionId': positionId,
        'positionTitle': positionTitle,
        'division': division,
        'photoBase64': photoBase64,
        'photoUrl': photoUrl,
        'canEditFinance': canEditFinance,
        'isOnline': isOnline,
        'joinedAt': joinedAt.toIso8601String(),
      };

  factory GroupMember.fromJson(Map<String, dynamic> json) => GroupMember(
        id: json['id'] as String? ?? '',
        profileName: json['profileName'] as String? ?? 'Pengguna',
        role: CommitteeRoleInfo.fromDatabaseValue(json['role'] as String?),
        positionId: json['positionId'] as String?,
        positionTitle: json['positionTitle'] as String? ?? '',
        division: json['division'] as String? ?? '',
        photoBase64: json['photoBase64'] as String?,
        photoUrl: json['photoUrl'] as String?,
        canEditFinance: json['canEditFinance'] as bool? ?? false,
        isOnline: json['isOnline'] as bool? ?? false,
        joinedAt: DateTime.tryParse(json['joinedAt'] as String? ?? ''),
      );
}

/// Anggaran satu divisi/bidang dengan pagu yang ditetapkan Bendahara.
class DivisionBudget {
  DivisionBudget({
    required this.division,
    required this.limitAmount,
  });

  String division;
  int limitAmount;

  Map<String, Object?> toJson() => <String, Object?>{
        'division': division,
        'limitAmount': limitAmount,
      };

  factory DivisionBudget.fromJson(Map<String, dynamic> json) => DivisionBudget(
        division: json['division'] as String? ?? 'Umum',
        limitAmount: json['limitAmount'] as int? ?? 0,
      );
}

enum FundRequestStatus {
  diajukan,
  diperiksaBendahara,
  disetujuiKetua,
  ditolak,
}

extension FundRequestStatusInfo on FundRequestStatus {
  String get label {
    switch (this) {
      case FundRequestStatus.diajukan:
        return 'Menunggu pemeriksaan Bendahara';
      case FundRequestStatus.diperiksaBendahara:
        return 'Diperiksa Bendahara — menunggu Ketua';
      case FundRequestStatus.disetujuiKetua:
        return 'Disetujui Ketua';
      case FundRequestStatus.ditolak:
        return 'Ditolak';
    }
  }
}

/// Pengajuan dana divisi: diajukan anggota/koordinator, diperiksa
/// Bendahara, lalu disetujui atau ditolak Ketua.
class FundRequest {
  FundRequest({
    required this.id,
    required this.division,
    required this.title,
    required this.amount,
    required this.requesterName,
    this.status = FundRequestStatus.diajukan,
    this.note = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  String division;
  String title;
  int amount;
  String requesterName;
  FundRequestStatus status;
  String note;
  final DateTime createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'division': division,
        'title': title,
        'amount': amount,
        'requesterName': requesterName,
        'status': status.name,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
      };

  factory FundRequest.fromJson(Map<String, dynamic> json) => FundRequest(
        id: json['id'] as String? ?? '',
        division: json['division'] as String? ?? 'Umum',
        title: json['title'] as String? ?? 'Pengajuan dana',
        amount: json['amount'] as int? ?? 0,
        requesterName: json['requesterName'] as String? ?? 'Pengguna',
        status: FundRequestStatus.values.firstWhere(
          (FundRequestStatus value) => value.name == json['status'],
          orElse: () => FundRequestStatus.diajukan,
        ),
        note: json['note'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      );
}

/// Satu panitia beserta pohon jabatannya.
class Committee {
  Committee({
    required this.id,
    required this.name,
    this.eventName = '',
    DateTime? eventDate,
    List<Position>? positions,
    List<GroupMember>? members,
    List<DivisionBudget>? budgets,
    List<FundRequest>? fundRequests,
    String? inviteCode,
    this.financePasswordSalt,
    this.financePasswordHash,
    this.financePasswordIterations = 0,
  })  : eventDate = eventDate ?? DateTime.now().add(const Duration(days: 30)),
        positions = positions ?? <Position>[],
        members = members ?? <GroupMember>[],
        budgets = budgets ?? <DivisionBudget>[],
        fundRequests = fundRequests ?? <FundRequest>[],
        inviteCode = isValidInviteCode(inviteCode ?? '')
            ? normalizeInviteCode(inviteCode!)
            : generateInviteCode();

  final String id;
  String name;
  String eventName;
  DateTime eventDate;
  final List<Position> positions;

  /// Pengguna yang sudah bergabung ke grup ini.
  final List<GroupMember> members;

  /// Kode yang dibagikan agar pengguna lain dapat bergabung.
  String inviteCode;

  /// Pagu anggaran per divisi yang ditetapkan Bendahara.
  final List<DivisionBudget> budgets;

  /// Pengajuan dana divisi dan status pemeriksaannya.
  final List<FundRequest> fundRequests;

  /// Hash ber-salt password keuangan. Password asli tidak pernah
  /// disimpan. Null berarti password keuangan belum dibuat bersama
  /// oleh Ketua dan Bendahara.
  String? financePasswordSalt;
  String? financePasswordHash;
  int financePasswordIterations;

  bool get hasFinancePassword =>
      financePasswordSalt != null && financePasswordHash != null;

  GroupMember? get treasurer {
    for (final GroupMember member in members) {
      if (member.role == CommitteeRole.bendahara) return member;
    }
    return null;
  }

  List<GroupMember> get financeEditors => members
      .where(
        (GroupMember member) =>
            member.role != CommitteeRole.bendahara && member.canEditFinance,
      )
      .toList();

  Position? positionById(String? id) {
    if (id == null) return null;
    for (final Position p in positions) {
      if (p.id == id) return p;
    }
    return null;
  }

  Position? get chair {
    for (final Position p in positions) {
      if (p.role == CommitteeRole.ketua) return p;
    }
    return positions.isEmpty ? null : positions.first;
  }

  List<Position> childrenOf(String? parentId) =>
      positions.where((Position p) => p.parentId == parentId).toList();

  GroupMember? memberById(String? id) {
    if (id == null) return null;
    for (final GroupMember member in members) {
      if (member.id == id) return member;
    }
    return null;
  }

  /// Anggota terurut Ketua -> Wakil -> Sekretaris -> Bendahara ->
  /// Koordinator -> Anggota, lalu nama profil.
  List<GroupMember> get sortedMembers {
    final List<GroupMember> result = List<GroupMember>.of(members)
      ..sort((GroupMember a, GroupMember b) {
        final int byRole = a.role.sortOrder.compareTo(b.role.sortOrder);
        if (byRole != 0) return byRole;
        return a.profileName.toLowerCase().compareTo(
              b.profileName.toLowerCase(),
            );
      });
    return result;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'eventName': eventName,
        'eventDate': eventDate.toIso8601String(),
        'inviteCode': inviteCode,
        'positions': positions.map((Position p) => p.toJson()).toList(),
        'members': members.map((GroupMember m) => m.toJson()).toList(),
        'budgets': budgets.map((DivisionBudget b) => b.toJson()).toList(),
        'fundRequests':
            fundRequests.map((FundRequest r) => r.toJson()).toList(),
        'financePasswordSalt': financePasswordSalt,
        'financePasswordHash': financePasswordHash,
        'financePasswordIterations': financePasswordIterations,
      };

  factory Committee.fromJson(Map<String, dynamic> json) => Committee(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? 'Panitia',
        eventName: json['eventName'] as String? ?? '',
        eventDate: DateTime.tryParse(json['eventDate'] as String? ?? ''),
        inviteCode: json['inviteCode'] as String?,
        positions: <Position>[
          for (final Object? item
              in (json['positions'] as List<dynamic>? ?? <dynamic>[]))
            if (item is Map<String, dynamic>) Position.fromJson(item),
        ],
        members: <GroupMember>[
          for (final Object? item
              in (json['members'] as List<dynamic>? ?? <dynamic>[]))
            if (item is Map<String, dynamic>) GroupMember.fromJson(item),
        ],
        budgets: <DivisionBudget>[
          for (final Object? item
              in (json['budgets'] as List<dynamic>? ?? <dynamic>[]))
            if (item is Map<String, dynamic>) DivisionBudget.fromJson(item),
        ],
        fundRequests: <FundRequest>[
          for (final Object? item
              in (json['fundRequests'] as List<dynamic>? ?? <dynamic>[]))
            if (item is Map<String, dynamic>) FundRequest.fromJson(item),
        ],
        financePasswordSalt: json['financePasswordSalt'] as String?,
        financePasswordHash: json['financePasswordHash'] as String?,
        financePasswordIterations:
            json['financePasswordIterations'] as int? ?? 0,
      );

  /// Urutan pohon (DFS) beserta kedalaman, untuk tampilan & pengujian.
  List<({Position position, int depth})> flattenedTree() {
    final List<({Position position, int depth})> result =
        <({Position position, int depth})>[];
    final Set<String> seen = <String>{};
    void walk(String? parentId, int depth) {
      for (final Position p in childrenOf(parentId)) {
        if (!seen.add(p.id)) continue;
        result.add((position: p, depth: depth));
        walk(p.id, depth + 1);
      }
    }

    walk(null, 0);
    // Jabatan yatim (parent hilang) tetap ditampilkan di akhir.
    for (final Position p in positions) {
      if (seen.add(p.id)) result.add((position: p, depth: 0));
    }
    return result;
  }
}

/// Struktur awal panitia standar: pengurus inti + koordinator bidang umum.
List<({String title, CommitteeRole role, String division, String? parentTitle})>
    defaultStructure() {
  return <({
    String title,
    CommitteeRole role,
    String division,
    String? parentTitle
  })>[
    (
      title: 'Ketua',
      role: CommitteeRole.ketua,
      division: '',
      parentTitle: null
    ),
    (
      title: 'Wakil Ketua',
      role: CommitteeRole.wakilKetua,
      division: '',
      parentTitle: 'Ketua'
    ),
    (
      title: 'Sekretaris',
      role: CommitteeRole.sekretaris,
      division: '',
      parentTitle: 'Ketua'
    ),
    (
      title: 'Bendahara',
      role: CommitteeRole.bendahara,
      division: '',
      parentTitle: 'Ketua'
    ),
    (
      title: 'Koordinator Acara',
      role: CommitteeRole.koordinator,
      division: 'Acara',
      parentTitle: 'Wakil Ketua'
    ),
    (
      title: 'Koordinator Perlengkapan',
      role: CommitteeRole.koordinator,
      division: 'Perlengkapan',
      parentTitle: 'Wakil Ketua'
    ),
    (
      title: 'Koordinator Humas & Publikasi',
      role: CommitteeRole.koordinator,
      division: 'Humas',
      parentTitle: 'Wakil Ketua'
    ),
    (
      title: 'Koordinator Konsumsi',
      role: CommitteeRole.koordinator,
      division: 'Konsumsi',
      parentTitle: 'Wakil Ketua'
    ),
  ];
}
