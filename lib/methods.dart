import 'package:flutter/material.dart';
import 'package:kalaartha/models.dart';

/// Enam metode manajemen proyek yang diajarkan dan dapat diterapkan
/// langsung menjadi jadwal + tugas tim di KalaArtha.
const List<ProjectMethod> projectMethods = <ProjectMethod>[
  ProjectMethod(
    id: 'scrum',
    name: 'Agile Scrum',
    tagline: 'Sprint pendek, iterasi cepat, umpan balik terus-menerus',
    icon: Icons.autorenew,
    description:
        'Scrum membagi pekerjaan menjadi sprint berdurasi tetap (biasanya '
        '1–4 minggu). Setiap sprint dimulai dengan Sprint Planning, '
        'dikerjakan dengan Daily Scrum harian, lalu ditutup Sprint Review '
        'dan Retrospective. Product Owner menjaga backlog, Scrum Master '
        'menghilangkan hambatan, dan Development Team mengantar increment '
        'yang siap dirilis di akhir sprint.',
    principles: <String>[
      'Transparansi: backlog dan papan sprint terlihat semua orang',
      'Inspeksi: daily standup dan review memeriksa kemajuan',
      'Adaptasi: retrospective memperbaiki cara kerja tiap sprint',
      'Increment: hasil nyata yang bisa diuji setiap sprint',
    ],
    bestFor:
        'Produk yang kebutuhannya berubah cepat dan butuh umpan balik '
        'pengguna secara berkala.',
    steps: <MethodStep>[
      MethodStep(
        name: 'Sprint Planning',
        offsetDays: 0,
        durationDays: 1,
        taskTitle: 'Susun sprint backlog & tentukan sprint goal',
      ),
      MethodStep(
        name: 'Daily Scrum (minggu 1)',
        offsetDays: 1,
        durationDays: 5,
        taskTitle: 'Standup harian: kemarin, hari ini, hambatan',
      ),
      MethodStep(
        name: 'Pengembangan increment',
        offsetDays: 1,
        durationDays: 9,
        taskTitle: 'Bangun fitur prioritas sprint ini',
      ),
      MethodStep(
        name: 'Sprint Review',
        offsetDays: 10,
        durationDays: 1,
        taskTitle: 'Presentasi increment ke stakeholder & kumpulkan masukan',
      ),
      MethodStep(
        name: 'Sprint Retrospective',
        offsetDays: 11,
        durationDays: 1,
        taskTitle: 'Evaluasi proses dan sepakati perbaikan sprint berikut',
      ),
    ],
  ),
  ProjectMethod(
    id: 'waterfall',
    name: 'Waterfall',
    tagline: 'Tahapan berurutan menurun, selesai satu baru lanjut berikutnya',
    icon: Icons.waterfall_chart,
    description:
        'Waterfall adalah model sekuensial klasik: kebutuhan dianalisis '
        'tuntas di awal, lalu desain, implementasi, pengujian, deployment, '
        'dan pemeliharaan berjalan berurutan seperti air terjun. Setiap '
        'tahap menghasilkan dokumen yang menjadi masukan tahap berikutnya, '
        'sehingga ruang lingkup, biaya, dan jadwal mudah diprediksi sejak '
        'awal — dengan konsekuensi perubahan di tengah jalan terasa mahal.',
    principles: <String>[
      'Setiap tahap selesai dan disetujui sebelum tahap berikutnya mulai',
      'Dokumentasi lengkap di setiap gerbang (gate) tahapan',
      'Kebutuhan dibekukan di awal agar estimasi stabil',
      'Pengujian terpusat setelah implementasi selesai',
    ],
    bestFor:
        'Proyek dengan kebutuhan jelas dan stabil, mis. sistem regulasi, '
        'konstruksi, atau migrasi terencana.',
    steps: <MethodStep>[
      MethodStep(
        name: 'Analisis Kebutuhan',
        offsetDays: 0,
        durationDays: 5,
        taskTitle: 'Dokumen kebutuhan (SRS) disetujui stakeholder',
      ),
      MethodStep(
        name: 'Desain Sistem',
        offsetDays: 5,
        durationDays: 5,
        taskTitle: 'Desain arsitektur, basis data, dan antarmuka',
      ),
      MethodStep(
        name: 'Implementasi',
        offsetDays: 10,
        durationDays: 10,
        taskTitle: 'Pengkodean seluruh modul sesuai desain',
      ),
      MethodStep(
        name: 'Pengujian',
        offsetDays: 20,
        durationDays: 5,
        taskTitle: 'Uji sistem, integrasi, dan penerimaan pengguna (UAT)',
      ),
      MethodStep(
        name: 'Deployment',
        offsetDays: 25,
        durationDays: 2,
        taskTitle: 'Rilis ke produksi dan pelatihan pengguna',
      ),
      MethodStep(
        name: 'Pemeliharaan',
        offsetDays: 27,
        durationDays: 7,
        taskTitle: 'Perbaikan bug dan dukungan pasca-rilis',
      ),
    ],
  ),
  ProjectMethod(
    id: 'kanban',
    name: 'Kanban',
    tagline: 'Visualisasi alur kerja, batasi WIP, tarik pekerjaan saat siap',
    icon: Icons.view_kanban,
    description:
        'Kanban memvisualisasikan pekerjaan pada papan berkolom '
        '(mis. Belum Mulai → Sedang Dikerjakan → Selesai). Tim membatasi '
        'work in progress (WIP) agar tidak terlalu banyak pekerjaan '
        'setengah jadi, dan anggota menarik (pull) tugas baru hanya ketika '
        'ada kapasitas. Aliran yang lancar lebih penting daripada '
        'memulai banyak hal sekaligus.',
    principles: <String>[
      'Visualisasikan semua pekerjaan pada satu papan',
      'Batasi WIP di setiap kolom agar aliran lancar',
      'Sistem tarik (pull), bukan dorong (push)',
      'Ukur lead time dan perbaiki hambatan (bottleneck)',
    ],
    bestFor:
        'Pekerjaan operasional dan dukungan yang datang terus-menerus '
        'tanpa tenggat sprint yang kaku.',
    steps: <MethodStep>[
      MethodStep(
        name: 'Susun papan Kanban',
        offsetDays: 0,
        durationDays: 1,
        taskTitle: 'Tentukan kolom alur dan batas WIP tiap kolom',
      ),
      MethodStep(
        name: 'Isi backlog awal',
        offsetDays: 1,
        durationDays: 2,
        taskTitle: 'Masukkan semua pekerjaan ke kolom Belum Mulai',
      ),
      MethodStep(
        name: 'Jalankan aliran (pull)',
        offsetDays: 3,
        durationDays: 7,
        taskTitle: 'Tarik tugas sesuai kapasitas, jaga batas WIP',
      ),
      MethodStep(
        name: 'Tinjau metrik aliran',
        offsetDays: 10,
        durationDays: 1,
        taskTitle: 'Periksa lead time & bottleneck, sesuaikan batas WIP',
      ),
    ],
  ),
  ProjectMethod(
    id: 'cpm',
    name: 'CPM',
    tagline: 'Critical Path Method: cari jalur kritis penentu durasi proyek',
    icon: Icons.account_tree,
    description:
        'Critical Path Method memetakan aktivitas beserta ketergantungannya '
        'dalam diagram jaringan, lalu menghitung jalur terpanjang dari awal '
        'ke akhir. Jalur itulah jalur kritis: keterlambatan aktivitas di '
        'jalur ini langsung menggeser tanggal selesai proyek, sedangkan '
        'aktivitas di luar jalur kritis punya kelonggaran (float/slack).',
    principles: <String>[
      'Daftar aktivitas + durasi + ketergantungan (predecessor)',
      'Forward pass: hitung early start & early finish',
      'Backward pass: hitung late start, late finish, dan float',
      'Fokus pengawasan pada aktivitas ber-float nol (kritis)',
    ],
    bestFor:
        'Proyek dengan banyak aktivitas saling bergantung dan tenggat '
        'akhir yang tidak bisa digeser.',
    steps: <MethodStep>[
      MethodStep(
        name: 'Daftar aktivitas & dependensi',
        offsetDays: 0,
        durationDays: 2,
        taskTitle: 'Susun WBS dan urutan ketergantungan aktivitas',
      ),
      MethodStep(
        name: 'Hitung jalur kritis',
        offsetDays: 2,
        durationDays: 1,
        taskTitle: 'Forward/backward pass, tandai aktivitas kritis',
      ),
      MethodStep(
        name: 'Eksekusi jalur kritis',
        offsetDays: 3,
        durationDays: 10,
        taskTitle: 'Kerjakan aktivitas kritis tanpa jeda',
      ),
      MethodStep(
        name: 'Pantau float & crashing',
        offsetDays: 8,
        durationDays: 5,
        taskTitle: 'Percepat (crash) aktivitas kritis bila mulai terlambat',
      ),
    ],
  ),
  ProjectMethod(
    id: 'pert',
    name: 'PERT',
    tagline: 'Estimasi tiga titik untuk durasi yang tidak pasti',
    icon: Icons.query_stats,
    description:
        'Program Evaluation and Review Technique mengestimasi durasi tiap '
        'aktivitas dari tiga angka: optimistis (O), paling mungkin (M), '
        'dan pesimistis (P). Durasi harapan TE = (O + 4M + P) / 6 dengan '
        'simpangan baku σ = (P − O) / 6. Dari situ peluang selesai tepat '
        'waktu dapat dihitung, cocok untuk proyek riset yang penuh '
        'ketidakpastian.',
    principles: <String>[
      'Tiga estimasi: optimistis, paling mungkin, pesimistis',
      'TE = (O + 4M + P) / 6 sebagai durasi harapan',
      'σ = (P − O) / 6 mengukur ketidakpastian',
      'Gabungkan TE pada jalur kritis untuk peluang tenggat',
    ],
    bestFor:
        'Proyek baru/riset yang durasinya sulit ditebak dan butuh '
        'perkiraan peluang selesai.',
    steps: <MethodStep>[
      MethodStep(
        name: 'Estimasi tiga titik',
        offsetDays: 0,
        durationDays: 2,
        taskTitle: 'Kumpulkan O, M, P untuk tiap aktivitas',
      ),
      MethodStep(
        name: 'Hitung TE & jalur harapan',
        offsetDays: 2,
        durationDays: 1,
        taskTitle: 'Hitung TE, σ, dan durasi harapan proyek',
      ),
      MethodStep(
        name: 'Eksekusi & ukur deviasi',
        offsetDays: 3,
        durationDays: 10,
        taskTitle: 'Bandingkan realisasi vs TE, perbarui estimasi',
      ),
      MethodStep(
        name: 'Evaluasi peluang tenggat',
        offsetDays: 12,
        durationDays: 1,
        taskTitle: 'Hitung ulang peluang selesai tepat waktu',
      ),
    ],
  ),
  ProjectMethod(
    id: 'gantt',
    name: 'Gantt Chart',
    tagline: 'Garis waktu visual: batang tugas sepanjang kalender',
    icon: Icons.bar_chart,
    description:
        'Diagram Gantt menampilkan tugas sebagai batang horizontal '
        'sepanjang sumbu waktu, lengkap dengan tanggal mulai, selesai, '
        'ketergantungan antar-tugas, dan penanda milestone. Sekilas pandang '
        'terlihat siapa mengerjakan apa, kapan, dan di mana jadwal '
        'bertumpuk — alat komunikasi jadwal paling umum di manajemen proyek.',
    principles: <String>[
      'Satu batang per tugas: mulai, durasi, selesai',
      'Garis ketergantungan antar-tugas yang berurutan',
      'Milestone ditandai sebagai titik pencapaian penting',
      'Kemajuan ditandai arsiran pada batang tugas',
    ],
    bestFor:
        'Mengomunikasikan jadwal ke stakeholder dan melihat tumpang '
        'tindih beban tim dalam satu gambar.',
    steps: <MethodStep>[
      MethodStep(
        name: 'Susun daftar tugas & durasi',
        offsetDays: 0,
        durationDays: 1,
        taskTitle: 'Tentukan tugas, penanggung jawab, dan durasi',
      ),
      MethodStep(
        name: 'Gambar garis waktu',
        offsetDays: 1,
        durationDays: 1,
        taskTitle: 'Plot batang tugas dan milestone pada kalender',
      ),
      MethodStep(
        name: 'Eksekusi sesuai garis waktu',
        offsetDays: 2,
        durationDays: 12,
        taskTitle: 'Kerjakan tugas mengikuti batang Gantt',
      ),
      MethodStep(
        name: 'Perbarui kemajuan',
        offsetDays: 7,
        durationDays: 7,
        taskTitle: 'Tandai persen selesai dan geser batang bila perlu',
      ),
    ],
  ),
];

ProjectMethod methodById(String id) {
  return projectMethods.firstWhere(
    (ProjectMethod m) => m.id == id,
    orElse: () => projectMethods.first,
  );
}
