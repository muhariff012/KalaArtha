import 'package:flutter/material.dart';

/// Model data inti KalaArtha.
///
/// Semua data inti dapat diserialisasi ke JSON dan disimpan persisten
/// di perangkat oleh `AppStore`, tanpa database server.

enum TaskStatus { todo, doing, done }

enum Priority { rendah, sedang, tinggi }

enum NotifKind { jadwal, tugas, keuangan, sistem }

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
  }) : members = members ?? <String>[];

  final String id;
  final String name;
  final Color color;
  final List<String> members;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'color': color.toARGB32(),
        'members': members,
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
      );
}

class ScheduleItem {
  ScheduleItem({
    required this.id,
    required this.title,
    required this.teamId,
    required this.date,
    this.startHour = 9,
    this.durationHours = 1,
    this.method,
    this.committeeId,
  });

  final String id;
  final String title;
  final String teamId;
  final DateTime date;
  final int startHour;
  final int durationHours;

  /// Nama metode manajemen proyek yang menghasilkan jadwal ini, bila ada.
  final String? method;

  /// Panitia pemilik jadwal ini, bila berasal dari struktur panitia/AI.
  final String? committeeId;

  DateTime get end => date.add(Duration(hours: durationHours));

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'teamId': teamId,
        'date': date.toIso8601String(),
        'startHour': startHour,
        'durationHours': durationHours,
        'method': method,
        'committeeId': committeeId,
      };

  factory ScheduleItem.fromJson(Map<String, dynamic> json) => ScheduleItem(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? 'Jadwal',
        teamId: json['teamId'] as String? ?? '',
        date:
            DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        startHour: json['startHour'] as int? ?? 9,
        durationHours: json['durationHours'] as int? ?? 1,
        method: json['method'] as String?,
        committeeId: json['committeeId'] as String?,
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
  });

  final String id;
  final String title;
  final String teamId;
  final String assignee;
  final DateTime due;
  final Priority priority;
  TaskStatus status;
  final String? method;

  /// Panitia & jabatan penanggung jawab tugas (pembagian tugas panitia).
  final String? committeeId;
  final String? positionId;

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
      );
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
  });

  final String id;
  final String title;
  final String category;

  /// Nominal dalam Rupiah (selalu positif; arah ditentukan [isIncome]).
  final int amount;
  final bool isIncome;
  final DateTime date;
  final String? committeeId;

  /// Divisi pemilik transaksi untuk anggaran per divisi.
  final String division;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'category': category,
        'amount': amount,
        'isIncome': isIncome,
        'date': date.toIso8601String(),
        'committeeId': committeeId,
        'division': division,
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
  });

  final String id;
  final String title;
  final String body;
  final DateTime date;
  final NotifKind kind;
  bool read;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'body': body,
        'date': date.toIso8601String(),
        'kind': kind.name,
        'read': read,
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
      );

  IconData get icon {
    switch (kind) {
      case NotifKind.jadwal:
        return Icons.event;
      case NotifKind.tugas:
        return Icons.task_alt;
      case NotifKind.keuangan:
        return Icons.account_balance_wallet;
      case NotifKind.sistem:
        return Icons.info_outline;
    }
  }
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
    this.startHour = 9,
    this.durationHours = 1,
    this.committeeId,
    this.positionId,
    this.source = 'AI',
    this.status = AiProposalStatus.menunggu,
    DateTime? createdAt,
    this.decidedBy,
    this.decidedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;

  /// 'tugas' atau 'jadwal'.
  final String kind;
  final String title;
  String division;

  /// Penanggung jawab draft (nama orang/jabatan), dapat digeser
  /// ketua divisi sebelum disetujui.
  String assignee;
  final DateTime date;
  final String teamId;
  final Priority priority;
  final int startHour;
  final int durationHours;
  final String? committeeId;
  String? positionId;
  final String source;
  AiProposalStatus status;
  final DateTime createdAt;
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
        'durationHours': durationHours,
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
        durationHours: json['durationHours'] as int? ?? 1,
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
