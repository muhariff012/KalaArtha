import 'package:flutter/material.dart';
import 'package:kalaartha/widgets/common.dart';
import 'package:kalaartha/widgets/logo.dart';

/// Halaman Bantuan: FAQ singkat + glosarium istilah, agar pengguna
/// baru tidak perlu keluar aplikasi untuk memahami konsep panitia,
/// peran akses, dan teori manajemen proyek.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const List<({String q, String a})> _faq = <({String q, String a})>[
    (
      q: 'Apa bedanya Panitia dan Tim & Metode?',
      a: 'Panitia adalah struktur orang dan jabatan untuk satu acara '
          '(Ketua, Wakil, Sekretaris, Bendahara, Koordinator, Anggota) — '
          'di menu Panitia peran dan akses ditentukan. Tim & Metode adalah '
          'kelompok kerja plus teori manajemen proyek yang diterapkan '
          'menjadi jadwal dan tugas.',
    ),
    (
      q: 'Bagaimana pohon struktur dan foto divisi bekerja?',
      a: 'Pohon dibangun otomatis dari akun anggota yang sudah '
          'bergabung: Ketua di puncak, lalu pengurus inti, ketua '
          'divisi, dan anggota divisi di bawah ketua divisinya. '
          'Foto pada pohon dan hover hanya dari foto profil '
          'orangnya, terutama ketua divisi — tidak ada upload foto '
          'divisi terpisah. Ganti foto lewat halaman Profil Anda. '
          'Divisi yang belum ada ketua divisinya ditandai alert; '
          'Ketua dapat menunjuknya dari banner di halaman Panitia.',
    ),
    (
      q: 'Apa itu Usulan AI?',
      a: 'Draft tugas, jadwal, dan pembagian tim hasil AI belum '
          'resmi. Draft masuk menu Usulan AI berstatus Menunggu '
          'persetujuan. Ketua divisi dapat menggeser penanggung '
          'jawab draft divisinya; Ketua Panitia/Koordinator '
          'menyetujui atau menolak. Baru setelah disetujui draft '
          'menjadi tugas/jadwal resmi dan pengingat berlaku.',
    ),
    (
      q: 'Kenapa keuangan saya terkunci?',
      a: 'Bendahara adalah pemilik utama keuangan. Ketua menunjuk '
          'Bendahara, lalu Bendahara memilih siapa editor keuangan. '
          'Mengedit juga memerlukan password keuangan yang dibuat '
          'Ketua dan Bendahara bersama saat grup pertama dibuat. '
          'Sesi edit terbuka 10 menit, lalu terkunci lagi.',
    ),
    (
      q: 'Siapa yang membuat password keuangan?',
      a: 'Ketua saat pertama membuat project acara. Muncul alert bahwa '
          'password hanya untuk Bendahara/tim keuangan dan tidak boleh '
          'dibagikan ke anggota lain. Password tidak disimpan sebagai '
          'teks asli. Ganti password dilakukan Ketua dengan password '
          'lama; reset dilakukan Ketua dengan konfirmasi.',
    ),
    (
      q: 'Apakah AI dapat mengatur keuangan?',
      a: 'Tidak. AI dilarang mengakses keuangan dalam bentuk apa pun. '
          'AI hanya membantu jadwal, tugas, pembagian tim, dan struktur '
          'sebagai usulan yang menunggu persetujuan manusia. Keuangan '
          'murni diatur Bendahara/editor pilihannya, termasuk unduhan '
          'laporan Excel saat sesi keuangan terbuka.',
    ),
    (
      q: 'Kenapa saya tidak bisa membuat jadwal?',
      a: 'Jadwal berasal dari Koordinator (atau Ketua) agar tidak '
          'bentrok. Anggota lain hanya melihat jadwal. Minta Koordinator '
          'menambahkan jadwalnya, atau Ketua mengubah peran Anda.',
    ),
    (
      q: 'Bagaimana cara membuat panitia baru?',
      a: 'Buka menu Panitia lalu "Buat Panitia" — struktur jabatan awal '
          'dibuat otomatis dan Anda menjadi Ketuanya. Atau pakai '
          '"Buat dengan AI" untuk menghasilkan struktur, pembagian tugas, '
          'dan usulan jadwal dari nama acara.',
    ),
    (
      q: 'Bagaimana cara bergabung ke grup dengan kode invite?',
      a: 'Pilih Gabung Grup di onboarding, halaman masuk, atau menu '
          'Panitia, lalu masukkan kode dari Ketua, misalnya '
          'KALA-7K2QX9. Nama Anda diambil dari profil dan Anda masuk '
          'sebagai Anggota. Ketua dapat mengubah status jabatan Anda '
          'dan menunjuk Bendahara; Bendahara memilih editor keuangan.',
    ),
    (
      q: 'Siapa yang dapat melihat dan mengganti kode invite?',
      a: 'Anggota grup dapat melihat dan menyalin kode untuk mengajak '
          'pengguna lain. Hanya Ketua yang dapat membuat kode baru; '
          'kode lama langsung tidak berlaku setelah diganti.',
    ),
    (
      q: 'Apa itu Mode Lokal? Apakah datanya tersimpan?',
      a: 'Mode Lokal berjalan di satu perangkat tanpa server: cukup '
          'nama dan peran, tanpa password. Grup, kode invite, daftar '
          'anggota, jabatan, jadwal, tugas, transaksi, usulan AI, profil, '
          'foto, dan tema tersimpan lokal di perangkat ini. Untuk '
          'berbagi ke perangkat lain, gunakan ekspor Excel/gambar atau '
          'jalankan server MCP sendiri sesuai panduan deploy.',
    ),
    (
      q: 'Saya tidak sengaja menghapus data. Bisa dikembalikan?',
      a: 'Bisa. Setiap penghapusan meminta konfirmasi dulu, lalu muncul '
          'tombol "Urungkan" di bawah layar selama beberapa detik untuk '
          'mengembalikan data yang baru dihapus.',
    ),
    (
      q: 'Bagaimana pengingat Telegram/Discord bekerja?',
      a: 'Di Pengaturan, isi webhook Discord atau token bot + chat ID '
          'Telegram, lalu kirim pengingat jadwal dan tugas jatuh tempo. '
          'Token hanya disimpan di memori sesi ini — jangan bagikan ke '
          'siapa pun.',
    ),
    (
      q: 'Bagaimana cara menyambungkan server real-time?',
      a: '1) Jalankan server pendamping KalaArtha (sync-serve) di '
          'komputer/server Anda dan buat token. 2) Buka Pengaturan → '
          'Integrasi Real-Time, pilih Real-Time, tempel URL + token. '
          '3) Tekan Tes Koneksi sampai indikator hijau bertuliskan '
          'Server terhubung. 4) Tekan Sinkronkan Sekarang. HP lain '
          'restore Backup Acara dari perangkat pertama dulu agar '
          'identitas acaranya sama, lalu memakai URL + token yang sama. '
          'Panduan lengkap: docs/PANDUAN-SERVER-REALTIME.md.',
    ),
    (
      q: 'Apa arti indikator server di atas aplikasi?',
      a: 'Mode lokal berarti data hanya di HP ini. Server belum '
          'diatur/dites berarti URL-token belum lengkap atau belum '
          'diperiksa. Hijau Server terhubung berarti server menjawab. '
          'Menunggu sinkron berarti ada perubahan di antrean. Merah '
          'Server tidak terhubung berarti server/jaringan/URL/token '
          'perlu diperiksa. Online saja belum berarti server '
          'KalaArtha terhubung.',
    ),
    (
      q: 'Bagaimana cara deploy di server sendiri?',
      a: 'Server sinkronisasi dan server MCP Rust dijalankan di '
          'komputer/server Anda sendiri. Data tetap milik Anda; tidak '
          'ada layanan pihak ketiga yang wajib. Panduan pemula ada di '
          'docs/PANDUAN-SERVER-REALTIME.md, panduan deploy lengkap di '
          'docs/DEPLOY-SERVER-SENDIRI.md.',
    ),
  ];

  static const List<({String term, String meaning})> _glossary =
      <({String term, String meaning})>[
    (
      term: 'Panitia',
      meaning: 'Kelompok orang yang mengurus satu acara, tersusun dalam '
          'jabatan seperti Ketua, Bendahara, dan Koordinator.',
    ),
    (
      term: 'Ketua',
      meaning: 'Pemimpin panitia; mengambil keputusan akhir dan satu-'
          'satunya yang menunjuk Bendahara dan menyetujui pengajuan '
          'dana setelah diperiksa Bendahara.',
    ),
    (
      term: 'Bendahara',
      meaning: 'Pemilik utama keuangan panitia; memilih editor keuangan '
          'dan memeriksa pengajuan dana divisi.',
    ),
    (
      term: 'Password keuangan',
      meaning: 'Password yang dibuat Ketua saat membuat project acara, '
          'hanya untuk Bendahara/tim keuangan, untuk membuka sesi edit '
          'keuangan selama 10 menit. AI tidak pernah mengetahuinya.',
    ),
    (
      term: 'Koordinator',
      meaning: 'Penanggung jawab satu bidang; membuat jadwal bidangnya '
          'dan mengoordinasikan anggota di bawahnya.',
    ),
    (
      term: 'Sekretaris',
      meaning: 'Mengurus surat, notulen, dan dokumentasi panitia.',
    ),
    (
      term: 'Kanban',
      meaning: 'Papan tugas tiga kolom (Belum Mulai, Sedang Dikerjakan, '
          'Selesai); kartu tugas diseret antar kolom mengikuti kemajuan.',
    ),
    (
      term: 'WIP (Work in Progress)',
      meaning: 'Batas jumlah tugas yang boleh dikerjakan bersamaan agar '
          'tim fokus menyelesaikan, bukan menumpuk pekerjaan.',
    ),
    (
      term: 'CPM (Critical Path Method)',
      meaning: 'Metode mencari jalur aktivitas terpanjang yang menentukan '
          'durasi proyek; aktivitas di jalur kritis tidak boleh terlambat.',
    ),
    (
      term: 'PERT',
      meaning: 'Estimasi durasi dari tiga titik (optimis, paling mungkin, '
          'pesimis) untuk memperkirakan waktu selesai yang realistis.',
    ),
    (
      term: 'Gantt',
      meaning: 'Diagram batang garis waktu: tiap tugas/jadwal digambar '
          'sebagai batang dari tanggal mulai sampai selesai.',
    ),
    (
      term: 'Scrum',
      meaning: 'Metode Agile dengan siklus pendek (sprint) dan evaluasi '
          'rutin agar tim cepat menyesuaikan diri.',
    ),
    (
      term: 'Waterfall',
      meaning: 'Metode berurutan tahap demi tahap; tahap berikutnya '
          'dimulai setelah tahap sebelumnya selesai.',
    ),
    (
      term: 'Server Real-Time',
      meaning: 'Server pendamping KalaArtha yang Anda jalankan sendiri '
          'agar data acara tersinkron antar-perangkat. Aplikasi '
          'menyambung memakai URL + token; indikator hijau Server '
          'terhubung berarti server menjawab.',
    ),
    (
      term: 'Server MCP',
      meaning: 'Server Rust terpisah untuk AI jadwal/tugas/struktur. '
          'AI hanya membuat Usulan AI dan tidak dapat mengakses '
          'keuangan.',
    ),
    (
      term: 'Kode invite',
      meaning: 'Kode unik grup, misalnya KALA-7K2QX9, yang dibagikan '
          'Ketua agar pengguna lain dapat bergabung sebagai Anggota.',
    ),
    (
      term: 'Anggota Grup',
      meaning: 'Pengguna yang sudah bergabung ke panitia. Daftarnya '
          'menampilkan nama dari profil, foto atau inisial, status '
          'jabatan, dan status online.',
    ),
    (
      term: 'Mode Lokal',
      meaning: 'Data grup tersimpan persisten di satu perangkat tanpa '
          'server. Untuk antar-perangkat, nyalakan Mode Real-Time '
          'atau berbagi lewat ekspor/backup berkas.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const PageHeader(
          title: 'Bantuan',
          subtitle: 'Pertanyaan yang sering diajukan dan glosarium istilah',
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                HoverCard(
                  child: Row(
                    children: <Widget>[
                      const KalaArthaLogo(size: 52),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          'Baru pertama kali? Mulai dari menu Panitia '
                          'untuk melihat struktur jabatan, lalu Jadwal '
                          'dan Tugas untuk pekerjaan hariannya. Keuangan '
                          'dan jadwal terkunci sesuai peran — itu memang '
                          'disengaja agar data aman.',
                          style: theme.textTheme.bodyMedium,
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
                        title: 'Pertanyaan yang Sering Diajukan',
                        icon: Icons.help_outline,
                      ),
                      const SizedBox(height: 8),
                      for (final ({String q, String a}) item in _faq)
                        Material(
                          type: MaterialType.transparency,
                          child: ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: Text(
                              item.q,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            children: <Widget>[
                              Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(item.a),
                                ),
                              ),
                            ],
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
                        title: 'Glosarium Istilah',
                        icon: Icons.menu_book_outlined,
                      ),
                      const SizedBox(height: 12),
                      for (final ({String term, String meaning}) item
                          in _glossary)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              SizedBox(
                                width: 210,
                                child: Text(
                                  item.term,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(child: Text(item.meaning)),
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
}
