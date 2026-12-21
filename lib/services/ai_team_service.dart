import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/models.dart';

/// Rencana panitia hasil AI / generator lokal: struktur jabatan,
/// pembagian tugas, dan usulan jadwal.
class AiPlan {
  AiPlan({
    required this.committeeName,
    required this.eventName,
    required this.positions,
    required this.tasks,
    required this.schedules,
    required this.source,
  });

  final String committeeName;
  final String eventName;
  final List<AiPosition> positions;
  final List<AiTask> tasks;
  final List<AiSchedule> schedules;

  /// 'AI' bila dari API, 'Generator lokal' bila dari template offline.
  final String source;
}

class AiPosition {
  const AiPosition({
    required this.title,
    required this.role,
    this.division = '',
    this.parentTitle,
    this.description = '',
  });

  final String title;
  final CommitteeRole role;
  final String division;
  final String? parentTitle;
  final String description;
}

class AiTask {
  const AiTask({
    required this.title,
    required this.positionTitle,
    required this.dueOffsetDays,
    this.priority = Priority.sedang,
  });

  final String title;

  /// Jabatan penanggung jawab (harus cocok dengan salah satu posisi).
  final String positionTitle;

  /// Tenggat relatif terhadap tanggal acara (negatif = sebelum acara).
  final int dueOffsetDays;
  final Priority priority;
}

class AiSchedule {
  const AiSchedule({
    required this.title,
    required this.offsetDays,
    this.startHour = 9,
    this.durationHours = 2,
  });

  final String title;

  /// Hari relatif terhadap tanggal acara (negatif = sebelum acara).
  final int offsetDays;
  final int startHour;
  final int durationHours;
}

class AiRequest {
  const AiRequest({
    required this.eventName,
    required this.eventType,
    required this.memberCount,
    required this.eventDate,
  });

  final String eventName;
  final String eventType;
  final int memberCount;
  final DateTime eventDate;
}

/// Layanan pembuat struktur panitia berbantuan AI.
///
/// Provider-agnostic: bila `AI_API_KEY` diberikan lewat `--dart-define`
/// (opsional `AI_API_BASE_URL`, `AI_MODEL`), memanggil endpoint
/// chat-completions yang kompatibel OpenAI. Tanpa key — atau bila API
/// gagal / balasannya tidak valid — memakai generator lokal berbasis
/// template sehingga fitur selalu bisa dipakai offline.
class AiTeamService {
  AiTeamService({
    http.Client? client,
    this.apiKey = const String.fromEnvironment('AI_API_KEY'),
    this.baseUrl = const String.fromEnvironment(
      'AI_API_BASE_URL',
      defaultValue: 'https://api.openai.com/v1',
    ),
    this.model = const String.fromEnvironment(
      'AI_MODEL',
      defaultValue: 'gpt-4o-mini',
    ),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String apiKey;
  final String baseUrl;
  final String model;

  bool get hasApiKey => apiKey.trim().isNotEmpty;

  Future<AiPlan> generate(AiRequest request) async {
    if (hasApiKey) {
      try {
        final AiPlan? plan = await _generateViaApi(request);
        if (plan != null) return plan;
      } catch (_) {
        // Jatuh ke generator lokal di bawah.
      }
    }
    return generateLocal(request);
  }

  Future<AiPlan?> _generateViaApi(AiRequest request) async {
    final Uri uri = Uri.parse('${baseUrl.replaceAll(RegExp(r'/$'), '')}'
        '/chat/completions');
    final http.Response response = await _client
        .post(
          uri,
          headers: <String, String>{
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $apiKey',
          },
          body: jsonEncode(<String, Object?>{
            'model': model,
            'temperature': 0.4,
            'messages': <Map<String, String>>[
              <String, String>{
                'role': 'system',
                'content': 'Anda perancang struktur panitia acara di Indonesia. '
                    'Jawab HANYA JSON valid tanpa markdown dengan skema: '
                    '{"committeeName":string,"positions":[{"title":string,'
                    '"role":"ketua|wakilKetua|sekretaris|bendahara|'
                    'koordinator|anggota","division":string,'
                    '"parentTitle":string|null,"description":string}],'
                    '"tasks":[{"title":string,"positionTitle":string,'
                    '"dueOffsetDays":int,"priority":"rendah|sedang|tinggi"}],'
                    '"schedules":[{"title":string,"offsetDays":int,'
                    '"startHour":int,"durationHours":int}]}. '
                    'Wajib ada tepat satu ketua sebagai akar (parentTitle null), '
                    'bendahara, sekretaris, dan koordinator bidang. '
                    'dueOffsetDays/offsetDays relatif ke tanggal acara '
                    '(negatif = sebelum acara). Bahasa Indonesia.',
              },
              <String, String>{
                'role': 'user',
                'content':
                    'Buat struktur panitia untuk acara "${request.eventName}" '
                        '(jenis: ${request.eventType}), jumlah anggota sekitar '
                        '${request.memberCount} orang, tanggal acara '
                        '${request.eventDate.toIso8601String().substring(0, 10)}.',
              },
            ],
          }),
        )
        .timeout(const Duration(seconds: 45));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }
    final Object? decoded = jsonDecode(response.body);
    if (decoded is! Map) return null;
    final Object? choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) return null;
    final Object? message = (choices.first as Map)['message'];
    if (message is! Map) return null;
    final Object? content = message['content'];
    if (content is! String) return null;
    return parsePlanJson(content, request);
  }

  /// Parsing defensif JSON rencana dari AI; null bila tidak layak pakai.
  static AiPlan? parsePlanJson(String raw, AiRequest request) {
    try {
      String text = raw.trim();
      // Buang pagar markdown ```json ... ``` bila ada.
      text = text.replaceAll(RegExp(r'^```(?:json)?\s*'), '');
      text = text.replaceAll(RegExp(r'\s*```$'), '');
      final int start = text.indexOf('{');
      final int end = text.lastIndexOf('}');
      if (start < 0 || end <= start) return null;
      final Object? decoded = jsonDecode(text.substring(start, end + 1));
      if (decoded is! Map) return null;

      CommitteeRole roleOf(Object? value) {
        switch ('$value') {
          case 'ketua':
            return CommitteeRole.ketua;
          case 'wakilKetua':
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

      final List<AiPosition> positions = <AiPosition>[];
      final Object? rawPositions = decoded['positions'];
      if (rawPositions is List) {
        for (final Object? item in rawPositions) {
          if (item is! Map) continue;
          final String title = '${item['title'] ?? ''}'.trim();
          if (title.isEmpty) continue;
          positions.add(
            AiPosition(
              title: title,
              role: roleOf(item['role']),
              division: '${item['division'] ?? ''}'.trim(),
              parentTitle: item['parentTitle'] == null
                  ? null
                  : '${item['parentTitle']}'.trim(),
              description: '${item['description'] ?? ''}'.trim(),
            ),
          );
        }
      }
      // Syarat minimum: ada ketua dan bendahara.
      final bool hasChair =
          positions.any((AiPosition p) => p.role == CommitteeRole.ketua);
      final bool hasTreasurer =
          positions.any((AiPosition p) => p.role == CommitteeRole.bendahara);
      if (!hasChair || !hasTreasurer || positions.length < 4) return null;

      final Set<String> titles =
          positions.map((AiPosition p) => p.title).toSet();
      final List<AiTask> tasks = <AiTask>[];
      final Object? rawTasks = decoded['tasks'];
      if (rawTasks is List) {
        for (final Object? item in rawTasks) {
          if (item is! Map) continue;
          final String title = '${item['title'] ?? ''}'.trim();
          final String owner = '${item['positionTitle'] ?? ''}'.trim();
          if (title.isEmpty || !titles.contains(owner)) continue;
          tasks.add(
            AiTask(
              title: title,
              positionTitle: owner,
              dueOffsetDays: (item['dueOffsetDays'] as num?)?.toInt() ?? -7,
              priority: switch ('${item['priority']}') {
                'tinggi' => Priority.tinggi,
                'rendah' => Priority.rendah,
                _ => Priority.sedang,
              },
            ),
          );
        }
      }

      final List<AiSchedule> schedules = <AiSchedule>[];
      final Object? rawSchedules = decoded['schedules'];
      if (rawSchedules is List) {
        for (final Object? item in rawSchedules) {
          if (item is! Map) continue;
          final String title = '${item['title'] ?? ''}'.trim();
          if (title.isEmpty) continue;
          schedules.add(
            AiSchedule(
              title: title,
              offsetDays: (item['offsetDays'] as num?)?.toInt() ?? 0,
              startHour:
                  ((item['startHour'] as num?)?.toInt() ?? 9).clamp(0, 23),
              durationHours:
                  ((item['durationHours'] as num?)?.toInt() ?? 2).clamp(1, 12),
            ),
          );
        }
      }

      final String name = '${decoded['committeeName'] ?? ''}'.trim();
      return AiPlan(
        committeeName: name.isEmpty ? 'Panitia ${request.eventName}' : name,
        eventName: request.eventName,
        positions: positions,
        tasks: tasks,
        schedules: schedules,
        source: 'AI',
      );
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Generator lokal (offline) berbasis template jenis acara.
  // ---------------------------------------------------------------------------

  static const List<String> eventTypes = <String>[
    'Seminar / Workshop',
    'Lomba / Kompetisi',
    'Festival / Konser',
    'Bakti Sosial',
    'Pentas / Pertunjukan',
    'Acara Umum',
  ];

  AiPlan generateLocal(AiRequest request) {
    final String type = request.eventType.toLowerCase();
    final List<({String division, List<String> tasks})> divisions;
    if (type.contains('seminar') || type.contains('workshop')) {
      divisions = <({String division, List<String> tasks})>[
        (
          division: 'Acara',
          tasks: <String>[
            'Susun rundown dan susunan acara',
            'Konfirmasi narasumber dan moderator',
            'Siapkan materi presentasi peserta',
          ],
        ),
        (
          division: 'Registrasi',
          tasks: <String>[
            'Buat formulir pendaftaran peserta',
            'Siapkan daftar hadir dan sertifikat',
          ],
        ),
        (
          division: 'Perlengkapan',
          tasks: <String>[
            'Pesan ruangan, proyektor, dan sound system',
            'Siapkan meja registrasi dan name tag',
          ],
        ),
        (
          division: 'Humas',
          tasks: <String>[
            'Publikasi poster dan pendaftaran',
            'Kirim undangan ke peserta dan tamu',
          ],
        ),
        (
          division: 'Konsumsi',
          tasks: <String>['Pesan snack dan makan siang peserta'],
        ),
        (
          division: 'Dokumentasi',
          tasks: <String>['Dokumentasi foto/video dan notulen'],
        ),
      ];
    } else if (type.contains('lomba') || type.contains('kompetisi')) {
      divisions = <({String division, List<String> tasks})>[
        (
          division: 'Acara',
          tasks: <String>[
            'Susun peraturan dan juknis lomba',
            'Buat jadwal pertandingan/babak',
            'Siapkan hadiah dan trofi pemenang',
          ],
        ),
        (
          division: 'Registrasi',
          tasks: <String>[
            'Buka pendaftaran peserta lomba',
            'Verifikasi berkas dan nomor peserta',
          ],
        ),
        (
          division: 'Perlengkapan',
          tasks: <String>[
            'Siapkan arena dan peralatan lomba',
            'Siapkan papan skor dan pengeras suara',
          ],
        ),
        (
          division: 'Keamanan',
          tasks: <String>['Atur keamanan dan ketertiban arena'],
        ),
        (
          division: 'Humas',
          tasks: <String>['Publikasi lomba dan pengumuman pemenang'],
        ),
        (
          division: 'Konsumsi',
          tasks: <String>['Siapkan konsumsi panitia dan juri'],
        ),
      ];
    } else if (type.contains('festival') ||
        type.contains('konser') ||
        type.contains('pentas')) {
      divisions = <({String division, List<String> tasks})>[
        (
          division: 'Acara',
          tasks: <String>[
            'Susun rundown penampilan',
            'Konfirmasi pengisi acara dan MC',
            'Gladi bersih sebelum hari-H',
          ],
        ),
        (
          division: 'Perlengkapan',
          tasks: <String>[
            'Sewa panggung, lighting, dan sound system',
            'Siapkan tenda dan kursi penonton',
          ],
        ),
        (
          division: 'Humas',
          tasks: <String>[
            'Promosi acara dan penjualan tiket',
            'Hubungi media partner',
          ],
        ),
        (
          division: 'Sponsor',
          tasks: <String>['Cari dan tindak lanjuti sponsor acara'],
        ),
        (
          division: 'Keamanan',
          tasks: <String>['Atur keamanan dan alur penonton'],
        ),
        (
          division: 'Konsumsi',
          tasks: <String>['Atur stan makanan dan konsumsi panitia'],
        ),
        (
          division: 'Dokumentasi',
          tasks: <String>['Dokumentasi dan publikasi after-movie'],
        ),
      ];
    } else if (type.contains('bakti') || type.contains('sosial')) {
      divisions = <({String division, List<String> tasks})>[
        (
          division: 'Acara',
          tasks: <String>[
            'Survei lokasi dan kebutuhan penerima manfaat',
            'Susun rundown kegiatan bakti sosial',
          ],
        ),
        (
          division: 'Logistik',
          tasks: <String>[
            'Kumpulkan dan kemas paket bantuan',
            'Atur transportasi ke lokasi',
          ],
        ),
        (
          division: 'Humas',
          tasks: <String>[
            'Koordinasi dengan perangkat desa/RT setempat',
            'Publikasi penggalangan donasi',
          ],
        ),
        (
          division: 'Konsumsi',
          tasks: <String>['Siapkan konsumsi relawan'],
        ),
        (
          division: 'Dokumentasi',
          tasks: <String>['Dokumentasi kegiatan dan laporan donasi'],
        ),
      ];
    } else {
      divisions = <({String division, List<String> tasks})>[
        (
          division: 'Acara',
          tasks: <String>[
            'Susun konsep dan rundown acara',
            'Konfirmasi pengisi acara',
          ],
        ),
        (
          division: 'Perlengkapan',
          tasks: <String>['Siapkan tempat dan perlengkapan acara'],
        ),
        (
          division: 'Humas',
          tasks: <String>['Publikasi dan undangan peserta'],
        ),
        (
          division: 'Konsumsi',
          tasks: <String>['Siapkan konsumsi peserta dan panitia'],
        ),
        (
          division: 'Dokumentasi',
          tasks: <String>['Dokumentasi foto dan video acara'],
        ),
      ];
    }

    final List<AiPosition> positions = <AiPosition>[
      const AiPosition(title: 'Ketua', role: CommitteeRole.ketua),
      const AiPosition(
        title: 'Wakil Ketua',
        role: CommitteeRole.wakilKetua,
        parentTitle: 'Ketua',
      ),
      const AiPosition(
        title: 'Sekretaris',
        role: CommitteeRole.sekretaris,
        parentTitle: 'Ketua',
      ),
      const AiPosition(
        title: 'Bendahara',
        role: CommitteeRole.bendahara,
        parentTitle: 'Ketua',
      ),
    ];
    for (final ({String division, List<String> tasks}) d in divisions) {
      positions.add(
        AiPosition(
          title: 'Koordinator ${d.division}',
          role: CommitteeRole.koordinator,
          division: d.division,
          parentTitle: 'Wakil Ketua',
        ),
      );
    }
    // Sisa anggota dibagi bergiliran ke bidang-bidang.
    final int coreCount = positions.length;
    final int extraMembers = (request.memberCount - coreCount).clamp(0, 200);
    for (int i = 0; i < extraMembers; i++) {
      final String division = divisions[i % divisions.length].division;
      positions.add(
        AiPosition(
          title: 'Anggota $division ${i ~/ divisions.length + 1}',
          role: CommitteeRole.anggota,
          division: division,
          parentTitle: 'Koordinator $division',
        ),
      );
    }

    final List<AiTask> tasks = <AiTask>[
      const AiTask(
        title: 'Pimpin rapat perdana dan tetapkan target panitia',
        positionTitle: 'Ketua',
        dueOffsetDays: -28,
        priority: Priority.tinggi,
      ),
      const AiTask(
        title: 'Buat proposal kegiatan dan surat izin',
        positionTitle: 'Sekretaris',
        dueOffsetDays: -25,
        priority: Priority.tinggi,
      ),
      const AiTask(
        title: 'Susun Rencana Anggaran Biaya (RAB)',
        positionTitle: 'Bendahara',
        dueOffsetDays: -24,
        priority: Priority.tinggi,
      ),
      const AiTask(
        title: 'Pantau kemajuan semua bidang',
        positionTitle: 'Wakil Ketua',
        dueOffsetDays: -14,
      ),
    ];
    for (final ({String division, List<String> tasks}) d in divisions) {
      for (int i = 0; i < d.tasks.length; i++) {
        tasks.add(
          AiTask(
            title: d.tasks[i],
            positionTitle: 'Koordinator ${d.division}',
            dueOffsetDays: -21 + i * 7,
            priority: i == 0 ? Priority.tinggi : Priority.sedang,
          ),
        );
      }
    }
    tasks.add(
      const AiTask(
        title: 'Laporan pertanggungjawaban keuangan',
        positionTitle: 'Bendahara',
        dueOffsetDays: 7,
        priority: Priority.tinggi,
      ),
    );

    final List<AiSchedule> schedules = <AiSchedule>[
      const AiSchedule(
        title: 'Rapat perdana panitia',
        offsetDays: -28,
        startHour: 19,
      ),
      const AiSchedule(
        title: 'Rapat koordinasi bidang',
        offsetDays: -14,
        startHour: 19,
      ),
      const AiSchedule(
        title: 'Gladi bersih / persiapan akhir',
        offsetDays: -1,
        startHour: 15,
        durationHours: 3,
      ),
      AiSchedule(
        title: 'Hari-H: ${request.eventName}',
        offsetDays: 0,
        startHour: 8,
        durationHours: 6,
      ),
      const AiSchedule(
        title: 'Rapat evaluasi panitia',
        offsetDays: 3,
        startHour: 19,
      ),
    ];

    return AiPlan(
      committeeName: 'Panitia ${request.eventName}',
      eventName: request.eventName,
      positions: positions,
      tasks: tasks,
      schedules: schedules,
      source: 'Generator lokal',
    );
  }
}
