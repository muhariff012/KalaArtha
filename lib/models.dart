import 'package:flutter/material.dart';

/// Model data inti KalaArtha.
///
/// Semua data inti dapat diserialisasi ke JSON dan disimpan persisten
/// di perangkat oleh `AppStore`, tanpa database server.

enum TaskStatus { todo, doing, done }

enum Priority { rendah, sedang, tinggi }

enum NotifKind { jadwal, tugas, keuangan, diskusi, sistem }

extension TaskStatusLabel on TaskStatus {
  String get label {
    switch (this) {
      case TaskStatus.todo:
        return 'Belum Mulai';
      case TaskStatus.doing:
        return 'Sedang Dikerjakan';
      case TaskStatus.done:
        return 'Selesai';
    }
  }
}

extension PriorityLabel on Priority {
  String get label {
    switch (this) {
      case Priority.rendah:
        return 'Rendah';
      case Priority.sedang:
        return 'Sedang';
      case Priority.tinggi:
        return 'Tinggi';
    }
  }

  Color color(BuildContext context) {
    switch (this) {
      case Priority.rendah:
        return Colors.green;
      case Priority.sedang:
        return Colors.orange;
      case Priority.tinggi:
        return Colors.redAccent;
    }
  }
}

class Team {
  Team({
    required this.id,
    required this.name,
    required this.color,
    List<String>? members,
    this.committeeId,
    DateTime? updatedAt,
  })  : members = members ?? <String>[],
        updatedAt = updatedAt ?? DateTime.now();

  final String id;
  final String name;
  final Color color;
  final List<String> members;

  /// Panitia pemilik tim (isolasi multi-acara); null untuk tim umum lama.
  String? committeeId;
  DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'color': color.toARGB32(),
        'members': members,
        'committeeId': committeeId,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Team.fromJson(Map<String, dynamic> json) => Team(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? 'Tim',
        color: Color(json['color'] as int? ?? 0xFF2563EB),
        members: <String>[
          for (final Object? item
              in (json['members'] as List<dynamic>? ?? <dynamic>[]))
            if (item is String) item,
        ],
        committeeId: json['committeeId'] as String?,
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
      );
}

enum SessionStatus { belum, berlangsung, selesai, terlambat, dibatalkan }

extension SessionStatusLabel on SessionStatus {
  String get label {
    switch (this) {
      case SessionStatus.belum:
        return 'Belum mulai';
      case SessionStatus.berlangsung:
        return 'Berlangsung';
      case SessionStatus.selesai:
        return 'Selesai';
      case SessionStatus.terlambat:
        return 'Terlambat';
      case SessionStatus.dibatalkan:
        return 'Dibatalkan';
    }
  }
}

class ScheduleItem {
  ScheduleItem({
    required this.id,
    required this.title,
    required this.teamId,
    required this.date,
    int startHour = 9,
    int? startMinute,
    int durationHours = 1,
    int? durationMinutes,
    this.method,
    this.committeeId,
    this.division = '',
    this.location = '',
    this.pic = '',
    this.speaker = '',
    this.sessionStatus = SessionStatus.belum,
    List<String>? changeHistory,
    DateTime? updatedAt,
  })  : startMinute = startMinute ?? startHour * 60,
        durationMinutes = durationMinutes ?? durationHours * 60,
        changeHistory = changeHistory ?? <String>[],
        updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String title;
  String teamId;
  DateTime date;

  /// Menit mulai dari tengah malam (presisi rundown hari-H).
  int startMinute;

  /// Durasi dalam menit.
  int durationMinutes;
  String? method;
  String? committeeId;
  String division;
  String location;

  /// Penanggung jawab sesi (PIC).
  String pic;
  String speaker;
  SessionStatus sessionStatus;

  /// Riwayat perubahan jadwal mendadak, terbaru di akhir.
  final List<String> changeHistory;
  DateTime updatedAt;

  int get startHour => startMinute ~/ 60;
  int get durationHours => (durationMinutes / 60).ceil();
  String get startTimeLabel =>
      '${(startMinute ~/ 60).toString().padLeft(2, '0')}.'
      '${(startMinute % 60).toString().padLeft(2, '0')}';
  String get endTimeLabel {
    final int end = startMinute + durationMinutes;
    return '${(end ~/ 60).toString().padLeft(2, '0')}.'
        '${(end % 60).toString().padLeft(2, '0')}';
  }

  DateTime get startDateTime => DateTime(
        date.year,
        date.month,
        date.day,
      ).add(Duration(minutes: startMinute));
  DateTime get end => startDateTime.add(Duration(minutes: durationMinutes));

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'teamId': teamId,
        'date': date.toIso8601String(),
        'startHour': startHour,
        'startMinute': startMinute,
        'durationHours': durationHours,
        'durationMinutes': durationMinutes,
        'method': method,
        'committeeId': committeeId,
        'division': division,
        'location': location,
        'pic': pic,
        'speaker': speaker,
        'sessionStatus': sessionStatus.name,
        'changeHistory': changeHistory,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ScheduleItem.fromJson(Map<String, dynamic> json) => ScheduleItem(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? 'Jadwal',
        teamId: json['teamId'] as String? ?? '',
        date:
            DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        startHour: json['startHour'] as int? ?? 9,
        startMinute: json['startMinute'] as int?,
        durationHours: json['durationHours'] as int? ?? 1,
        durationMinutes: json['durationMinutes'] as int?,
        method: json['method'] as String?,
        committeeId: json['committeeId'] as String?,
        division: json['division'] as String? ?? '',
        location: json['location'] as String? ?? '',
        pic: json['pic'] as String? ?? '',
        speaker: json['speaker'] as String? ?? '',
        sessionStatus: SessionStatus.values.firstWhere(
          (SessionStatus v) => v.name == json['sessionStatus'],
          orElse: () => SessionStatus.belum,
        ),
        changeHistory: <String>[
          for (final Object? item
              in (json['changeHistory'] as List<dynamic>? ?? <dynamic>[]))
            if (item is String) item,
        ],
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
      );
}

class TaskItem {
  TaskItem({
    required this.id,
    required this.title,
    required this.teamId,
    required this.assignee,
    required this.due,
    this.priority = Priority.sedang,
    this.status = TaskStatus.todo,
    this.method,
    this.committeeId,
    this.positionId,
    this.division = '',
    this.description = '',
    this.completedAt,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String title;
  String teamId;
  String assignee;
  DateTime due;
  Priority priority;
  TaskStatus status;
  String? method;
  String division;
  String description;
  DateTime? completedAt;
  DateTime updatedAt;

  /// Panitia & jabatan penanggung jawab tugas (pembagian tugas panitia).
  String? committeeId;
  String? positionId;

  bool get isOverdue =>
      status != TaskStatus.done && due.isBefore(DateTime.now());

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'teamId': teamId,
        'assignee': assignee,
        'due': due.toIso8601String(),
        'priority': priority.name,
        'status': status.name,
        'method': method,
        'committeeId': committeeId,
        'positionId': positionId,
        'division': division,
        'description': description,
        'completedAt': completedAt?.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? 'Tugas',
        teamId: json['teamId'] as String? ?? '',
        assignee: json['assignee'] as String? ?? '',
        due: DateTime.tryParse(json['due'] as String? ?? '') ?? DateTime.now(),
        priority: Priority.values.firstWhere(
          (Priority p) => p.name == json['priority'],
          orElse: () => Priority.sedang,
        ),
        status: TaskStatus.values.firstWhere(
          (TaskStatus t) => t.name == json['status'],
          orElse: () => TaskStatus.todo,
        ),
        method: json['method'] as String?,
        committeeId: json['committeeId'] as String?,
        positionId: json['positionId'] as String?,
        division: json['division'] as String? ?? '',
        description: json['description'] as String? ?? '',
        completedAt: DateTime.tryParse(json['completedAt'] as String? ?? ''),
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
      );
}

enum ProofStatus { belumAda, terlampir, perluPerbaikan, terverifikasi }

extension ProofStatusLabel on ProofStatus {
  String get label {
    switch (this) {
      case ProofStatus.belumAda:
        return 'Bukti belum ada';
      case ProofStatus.terlampir:
        return 'Bukti terlampir';
      case ProofStatus.perluPerbaikan:
        return 'Bukti perlu perbaikan';
      case ProofStatus.terverifikasi:
        return 'Bukti terverifikasi';
    }
  }
}

class TransactionItem {
  TransactionItem({
    required this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.isIncome,
    required this.date,
    this.committeeId,
    this.division = '',
    this.payee = '',
    this.paymentMethod = 'Tunai',
    this.receiptNumber = '',
    this.receiptName = '',
    this.receiptBase64,
    this.proofStatus = ProofStatus.belumAda,
    this.recordedBy = '',
    this.verifiedBy = '',
    this.fundRequestId,
    this.note = '',
  });

  final String id;
  String title;
  String category;

  /// Nominal dalam Rupiah (selalu positif; arah ditentukan [isIncome]).
  int amount;
  bool isIncome;

  /// Tanggal kejadian transaksi (bukan sekadar tanggal pencatatan).
  DateTime date;
  String? committeeId;

  /// Divisi pemilik transaksi untuk anggaran per divisi.
  String division;

  /// Penerima/vendor (pengeluaran) atau sumber dana (pemasukan).
  String payee;
  String paymentMethod;
  String receiptNumber;

  /// Nama berkas kwitansi/bukti yang dilampirkan.
  String receiptName;

  /// Isi berkas bukti (base64, dibatasi ukuran saat dilampirkan).
  String? receiptBase64;
  ProofStatus proofStatus;

  /// Pencatat sebenarnya (bukan selalu Bendahara).
  String recordedBy;
  String verifiedBy;
  String? fundRequestId;
  String note;

  bool get hasProof =>
      receiptName.trim().isNotEmpty || (receiptBase64?.isNotEmpty ?? false);

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'category': category,
        'amount': amount,
        'isIncome': isIncome,
        'date': date.toIso8601String(),
        'committeeId': committeeId,
        'division': division,
        'payee': payee,
        'paymentMethod': paymentMethod,
        'receiptNumber': receiptNumber,
        'receiptName': receiptName,
        'receiptBase64': receiptBase64,
        'proofStatus': proofStatus.name,
        'recordedBy': recordedBy,
        'verifiedBy': verifiedBy,
        'fundRequestId': fundRequestId,
        'note': note,
      };

  factory TransactionItem.fromJson(Map<String, dynamic> json) =>
      TransactionItem(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? 'Transaksi',
        category: json['category'] as String? ?? '',
        amount: json['amount'] as int? ?? 0,
        isIncome: json['isIncome'] as bool? ?? false,
        date:
            DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        committeeId: json['committeeId'] as String?,
        division: json['division'] as String? ?? '',
        payee: json['payee'] as String? ?? '',
        paymentMethod: json['paymentMethod'] as String? ?? 'Tunai',
        receiptNumber: json['receiptNumber'] as String? ?? '',
        receiptName: json['receiptName'] as String? ?? '',
        receiptBase64: json['receiptBase64'] as String?,
        proofStatus: ProofStatus.values.firstWhere(
          (ProofStatus v) => v.name == json['proofStatus'],
          orElse: () => ProofStatus.belumAda,
        ),
        recordedBy: json['recordedBy'] as String? ?? '',
        verifiedBy: json['verifiedBy'] as String? ?? '',
        fundRequestId: json['fundRequestId'] as String?,
        note: json['note'] as String? ?? '',
      );
}

class AppNotification {
  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.date,
    required this.kind,
    this.read = false,
    this.committeeId,
  });

  final String id;
  final String title;
  final String body;
  final DateTime date;
  final NotifKind kind;
  bool read;
  String? committeeId;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'body': body,
        'date': date.toIso8601String(),
        'kind': kind.name,
        'read': read,
        'committeeId': committeeId,
      };

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        date:
            DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        kind: NotifKind.values.firstWhere(
          (NotifKind k) => k.name == json['kind'],
          orElse: () => NotifKind.sistem,
        ),
        read: json['read'] as bool? ?? false,
        committeeId: json['committeeId'] as String?,
      );

  IconData get icon {
    switch (kind) {
      case NotifKind.jadwal:
        return Icons.event;
      case NotifKind.tugas:
        return Icons.task_alt;
      case NotifKind.keuangan:
        return Icons.account_balance_wallet;
      case NotifKind.diskusi:
        return Icons.forum;
      case NotifKind.sistem:
        return Icons.info_outline;
    }
  }
}

/// Satu pesan di Diskusi panitia aktif.
///
/// Pesan ikut disimpan lokal, backup acara, dan sinkronisasi
/// real-time. Pesan baru dari anggota lain yang tiba lewat
/// sinkronisasi dibuatkan notifikasi [NotifKind.diskusi] oleh
/// `AppStore`, sehingga lonceng di halaman Diskusi ber-badge.
class DiscussionMessage {
  DiscussionMessage({
    required this.id,
    required this.author,
    required this.body,
    required this.createdAt,
    this.committeeId,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? createdAt;

  final String id;
  final String author;
  final String body;
  final DateTime createdAt;
  String? committeeId;

  /// Dipakai penggabungan sinkronisasi (last-write-wins per id).
  DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'author': author,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
        'committeeId': committeeId,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory DiscussionMessage.fromJson(Map<String, dynamic> json) =>
      DiscussionMessage(
        id: json['id'] as String? ?? '',
        author: json['author'] as String? ?? 'Anggota',
        body: json['body'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        committeeId: json['committeeId'] as String?,
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
      );
}

/// Satu langkah penerapan metode manajemen proyek.
class MethodStep {
  const MethodStep({
    required this.name,
    required this.offsetDays,
    required this.durationDays,
    required this.taskTitle,
  });

  final String name;

  /// Hari ke-berapa langkah ini dimulai, dihitung dari hari penerapan.
  final int offsetDays;
  final int durationDays;
  final String taskTitle;
}

/// Teori + langkah penerapan satu metode manajemen proyek.
class ProjectMethod {
  const ProjectMethod({
    required this.id,
    required this.name,
    required this.tagline,
    required this.icon,
    required this.description,
    required this.principles,
    required this.bestFor,
    required this.steps,
  });

  final String id;
  final String name;
  final String tagline;
  final IconData icon;
  final String description;
  final List<String> principles;
  final String bestFor;
  final List<MethodStep> steps;
}

/// Status draft hasil AI. Usulan AI TIDAK menjadi tugas/jadwal resmi
/// sebelum disetujui Ketua Panitia/Koordinator.
enum AiProposalStatus { menunggu, disetujui, ditolak }

extension AiProposalStatusLabel on AiProposalStatus {
  String get label {
    switch (this) {
      case AiProposalStatus.menunggu:
        return 'Menunggu persetujuan';
      case AiProposalStatus.disetujui:
        return 'Disetujui';
      case AiProposalStatus.ditolak:
        return 'Ditolak';
    }
  }
}

/// Satu draft usulan AI (tugas atau jadwal) beserta pembagian
/// divisinya. Ketua divisi dapat menggeser penanggung jawab draft
/// di divisinya; Ketua/Koordinator menyetujui atau menolak.
class AiProposal {
  AiProposal({
    required this.id,
    required this.kind,
    required this.title,
    required this.division,
    required this.assignee,
    required this.date,
    required this.teamId,
    this.priority = Priority.sedang,
    int startHour = 9,
    int? startMinute,
    int durationHours = 1,
    int? durationMinutes,
    this.location = '',
    this.pic = '',
    this.committeeId,
    this.positionId,
    this.source = 'AI',
    this.status = AiProposalStatus.menunggu,
    DateTime? createdAt,
    this.decidedBy,
    this.decidedAt,
  })  : startMinute = startMinute ?? startHour * 60,
        durationMinutes = durationMinutes ?? durationHours * 60,
        createdAt = createdAt ?? DateTime.now();

  final String id;

  /// 'tugas' atau 'jadwal'.
  final String kind;
  String title;
  String division;

  /// Penanggung jawab draft (nama orang/jabatan), dapat digeser
  /// ketua divisi sebelum disetujui.
  String assignee;
  DateTime date;
  final String teamId;
  Priority priority;
  int startMinute;
  int durationMinutes;
  String location;
  String pic;
  final String? committeeId;

  int get startHour => startMinute ~/ 60;
  int get durationHours => (durationMinutes / 60).ceil();
  String? positionId;
  final String source;
  AiProposalStatus status;
  final DateTime createdAt;
  DateTime get updatedAt => createdAt;
  String? decidedBy;
  DateTime? decidedAt;

  bool get isTask => kind == 'tugas';
  bool get isPending => status == AiProposalStatus.menunggu;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kind': kind,
        'title': title,
        'division': division,
        'assignee': assignee,
        'date': date.toIso8601String(),
        'teamId': teamId,
        'priority': priority.name,
        'startHour': startHour,
        'startMinute': startMinute,
        'durationHours': durationHours,
        'durationMinutes': durationMinutes,
        'location': location,
        'pic': pic,
        'committeeId': committeeId,
        'positionId': positionId,
        'source': source,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'decidedBy': decidedBy,
        'decidedAt': decidedAt?.toIso8601String(),
      };

  factory AiProposal.fromJson(Map<String, dynamic> json) => AiProposal(
        id: json['id'] as String? ?? '',
        kind: json['kind'] as String? ?? 'tugas',
        title: json['title'] as String? ?? 'Usulan AI',
        division: json['division'] as String? ?? '',
        assignee: json['assignee'] as String? ?? '',
        date:
            DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        teamId: json['teamId'] as String? ?? '',
        priority: Priority.values.firstWhere(
          (Priority p) => p.name == json['priority'],
          orElse: () => Priority.sedang,
        ),
        startHour: json['startHour'] as int? ?? 9,
        startMinute: json['startMinute'] as int?,
        durationHours: json['durationHours'] as int? ?? 1,
        durationMinutes: json['durationMinutes'] as int?,
        location: json['location'] as String? ?? '',
        pic: json['pic'] as String? ?? '',
        committeeId: json['committeeId'] as String?,
        positionId: json['positionId'] as String?,
        source: json['source'] as String? ?? 'AI',
        status: AiProposalStatus.values.firstWhere(
          (AiProposalStatus s) => s.name == json['status'],
          orElse: () => AiProposalStatus.menunggu,
        ),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
        decidedBy: json['decidedBy'] as String?,
        decidedAt: DateTime.tryParse(json['decidedAt'] as String? ?? ''),
      );
}
