# KalaArtha

<p align="center"><img src="assets/logo.png" alt="Logo KalaArtha" width="140"></p>

<p align="center"><strong>Jadwal, keuangan, dan manajemen panitia lokal — deploy sendiri, data milik Anda.</strong></p>

<p align="center">
  Grup panitia dengan kode invite · Struktur jabatan berbentuk pohon ·
  Jadwal dari Koordinator · Keuangan milik Bendahara ·
  AI lewat server MCP Rust
</p>

KalaArtha adalah aplikasi berbahasa Indonesia untuk kepanitiaan
acara dan tim proyek. Setiap orang bisa **membuat grup panitia**, mengundang
anggota dengan **kode invite**, melihat **siapa saja yang sudah bergabung**
beserta nama profil dan status jabatannya, menyusun **jadwal** dan **tugas**,
serta mengelola **keuangan** dengan aturan yang tegas: keuangan hanya diatur
oleh **Bendahara** dan orang-orang yang dipilih Bendahara, dilindungi
**password keuangan yang dibuat Ketua saat membuat project acara**
dan hanya diberikan kepada Bendahara/tim keuangan. **AI dilarang
mengakses keuangan**.

Nama *KalaArtha* berasal dari kata *kala* (waktu) dan *artha* (harta/nilai):
mengelola waktu dan keuangan tim dalam satu tempat.

## Screenshot

![Beranda KalaArtha](docs/screenshots/beranda.png)

| Kode invite grup | Anggota grup & status jabatan |
|---|---|
| ![Kode invite grup](docs/screenshots/kode-invite-grup.png) | ![Anggota grup](docs/screenshots/anggota-grup.png) |

| Struktur panitia | Keuangan |
|---|---|
| ![Struktur panitia](docs/screenshots/panitia.png) | ![Keuangan](docs/screenshots/keuangan.png) |

![Pohon jabatan dengan hover detail divisi](docs/screenshots/pohon-hover-divisi.png)

| Bendahara memilih editor keuangan | Buka kunci keuangan |
|---|---|
| ![Bendahara memilih editor](docs/screenshots/bendahara-memilih-editor.png) | ![Buka kunci keuangan](docs/screenshots/buka-kunci-keuangan.png) |

| Onboarding | Tim & Metode |
|---|---|
| ![Onboarding](docs/screenshots/onboarding.png) | ![Tim dan metode Waterfall](docs/screenshots/tim-metode-waterfall.png) |

## Fitur Utama

### Grup panitia & kode invite

- Siapa pun dapat membuat grup panitia baru; pembuat grup menjadi **Ketua**.
- Setiap grup punya **kode invite** unik berformat `KALA-XXXXXX` yang mudah
  dibagikan. Ada tombol **Salin Kode**, dan Ketua dapat membuat kode baru
  bila kode lama bocor — kode lama langsung tidak berlaku.
- Anggota baru bergabung lewat menu **Gabung Grup** (tersedia di onboarding,
  halaman masuk, dan halaman Panitia). Nama anggota otomatis diambil dari
  **nama profil** mereka, dan mereka masuk sebagai **Anggota**.
- Kode yang salah ditolak dengan pesan yang jelas, dan bergabung dua kali
  dicegah.
- **Daftar Anggota Grup** menampilkan foto profil atau inisial berwarna,
  nama dari profil, **status jabatan** (Ketua, Wakil Ketua, Sekretaris,
  Bendahara, Koordinator, Anggota), jabatan struktur, indikator
  online/offline, dan tanda **Anda** untuk diri sendiri. Ketua dapat
  mengubah jabatan dan menunjuk Bendahara dari daftar ini.

### Struktur panitia berbentuk pohon

- **Pohon dibangun otomatis dari akun anggota** yang sudah bergabung:
  Ketua di puncak, lalu wakil, sekretaris, bendahara, ketua divisi
  (koordinator), dan anggota divisi di bawah ketua divisinya. Akun yang
  join dan diberi jabatan/divisi langsung muncul di cabang yang benar;
  mengubah jabatan/divisi anggota langsung memindahkan node-nya.
  Anggota yang belum diberi divisi tampil pada kelompok **Belum Ada
  Divisi**, bukan hilang. Pohon tidak perlu digambar manual.
- **Foto pada node dan hover hanya dari foto profil** orangnya —
  terutama foto profil ketua divisi. Tidak ada upload foto divisi
  terpisah; setiap orang mengganti fotonya lewat halaman Profil dan
  pohon/hover otomatis mengikuti. Belum ada foto profil berarti tampil
  inisial berwarna.
- **Alert ketua divisi kosong**: divisi yang mempunyai anggota/tugas
  tetapi belum ada ketua divisinya ditandai ikon peringatan dan teks
  "Belum ada ketua divisi" pada pohon, banner di halaman Panitia, dan
  notifikasi untuk Ketua. Dari banner itu Ketua dapat langsung menunjuk
  ketua divisi; alert hilang otomatis sesudahnya.
- **Arahkan kursor (hover)** ke tiap jabatan/divisi pada pohon untuk
  melihat foto profil dan nama ketua divisi, jumlah tugas divisi,
  tenggat terdekat, dan progres penyelesaian. Hover ke tiap tugas pada
  detail jabatan menampilkan ketua divisi, penanggung jawab tugas,
  status, prioritas, dan tenggatnya. Semua tetap dapat diakses lewat
  klik dan fokus keyboard.
- Setiap jabatan dilengkapi penjelasan tugasnya, ikon divisi, dan pembagian
  tugas per jabatan.

### Jadwal dari Koordinator

- Jadwal hanya dapat dibuat dan diubah oleh **Koordinator** atau **Ketua**;
  anggota lain melihat jadwal yang sudah ditetapkan.
- Ada pemeriksaan konflik jadwal, tampilan Gantt dengan tanggal nyata, dan
  pengingat tenggat.
- Tombol yang terkunci selalu menampilkan alasannya, bukan sekadar nonaktif.

### Tugas & metode manajemen proyek

- Papan Kanban, daftar tugas per anggota, dan pembagian tugas otomatis.
- Teori manajemen proyek diterapkan langsung: **Agile Scrum, Waterfall,
  Kanban, CPM, PERT, dan Gantt Chart**, lengkap dengan diagram interaktif
  dan penjelasan berbahasa Indonesia.

### Keuangan milik Bendahara

Keuangan adalah bagian paling dilindungi di KalaArtha:

- **Bendahara adalah pemilik utama keuangan grup.** Ketua menunjuk siapa
  Bendahara dari daftar anggota.
- **Bendahara memilih sendiri** siapa saja yang boleh mengedit keuangan
  (editor keuangan). Ketua tidak otomatis bisa mengedit; Ketua hanya bisa
  bila dipilih Bendahara sebagai editor. Mengetahui password saja tidak
  cukup — pengguna juga harus Bendahara atau editor pilihan Bendahara.
- Saat Ketua pertama kali membuat project acara, **Ketua membuat password
  keuangan** (input + konfirmasi) dan muncul alert: password ini untuk
  Bendahara/tim keuangan, jangan dibagikan ke anggota lain. Password
  tidak pernah disimpan apa adanya, melainkan sebagai hash ber-salt.
- Mengedit keuangan memerlukan **buka kunci** dengan password tersebut.
  Sesi terbuka selama **10 menit**, lalu terkunci lagi; ada tombol
  **Kunci Sekarang**. Password salah berulang kali diberi jeda bertambah
  dan tercatat di audit log.
- Ganti password dilakukan Ketua dengan password lama (alert yang sama);
  reset password lupa dilakukan Ketua dengan konfirmasi.
- Fitur keuangan: anggaran per divisi beserta sisa pagu dan peringatan,
  RAB per item, pemasukan dan pengeluaran berkategori panitia dengan
  divisi, tanggal kejadian, penerima/vendor, metode pembayaran, nomor
  bukti, dan lampiran kwitansi (pdf/gambar maks 2 MB) beserta status
  verifikasi bukti. Pengajuan dana berlanjut sampai tuntas: divisi
  mengajukan → Bendahara memeriksa → Ketua menyetujui → Bendahara
  mencairkan uang muka → realisasi terhubung transaksi → selisih
  dikembalikan. Jejak audit mencatat transaksi, pagu, pengajuan,
  ekspor, dan penutupan beserta pelakunya; kolom "Dicatat Oleh" akurat.
- **Unduh LPJ**: dokumen Laporan Pertanggungjawaban siap cetak
  (HTML, buka di browser lalu Cetak untuk PDF) berisi narasi, peserta,
  struktur, rundown, RAB vs realisasi per divisi/item, transaksi,
  pengajuan dana, sisa dana, evaluasi, serah terima, lampiran bukti,
  dan pengesahan Ketua–Bendahara–Pembina.
- **Unduh Excel**: Bendahara/editor yang sedang membuka kunci keuangan
  dapat mengunduh laporan .xlsx (Ringkasan, Transaksi, Anggaran Divisi,
  RAB vs Realisasi, Pengajuan Dana, Bukti & Verifikasi, Audit).
  Struktur organisasi dapat diunduh dari menu Panitia lewat tombol
  **Unduh Struktur** (pilih format Excel atau gambar PNG pohon), tanpa
  data keuangan/password.
- **Siklus acara**: status Persiapan → Berjalan → Selesai → Pelaporan
  LPJ → Ditutup. Acara yang ditutup terkunci read-only (LPJ tetap
  dapat diunduh; Ketua dapat membuka kembali untuk revisi resmi dan
  itu tercatat di audit). Data tiap acara terisolasi (saldo, transaksi,
  jadwal, tugas, progres tidak tercampur; data contoh terpisah), dan
  satu acara dapat di-backup/restore sebagai berkas JSON tanpa
  password keuangan.
- Bila Bendahara diganti, Bendahara lama turun menjadi Anggota, daftar
  editor dikosongkan, dan Bendahara baru memilih editornya sendiri.

### AI lewat server MCP (Rust)

KalaArtha dilengkapi **server MCP** (Model Context Protocol) yang ditulis
dengan **Rust** di folder [`mcp-server/`](mcp-server/), agar asisten AI
dapat bekerja otomatis di dalam grup — menyusun draft jadwal, draft tugas
dan pembagiannya secara seimbang, draft struktur panitia, memeriksa
konflik jadwal. **AI dilarang mengakses keuangan** dalam bentuk apa pun;
keuangan murni diatur manusia Bendahara.

### Mode Usulan AI

Hasil AI **tidak langsung resmi**. Draft tugas, jadwal, pembagian tim,
dan struktur dari generator AI di aplikasi maupun server MCP masuk menu
**Usulan AI** berlabel jelas dan berstatus **Menunggu persetujuan**
(dengan badge jumlah menunggu). Ketua divisi memeriksa dan dapat
menggeser penanggung jawab draft di divisinya; Ketua Panitia/Koordinator
menyetujui (semua — dengan dialog konfirmasi ringkasan jumlah per
divisi — atau per draft) atau menolak. Baru setelah disetujui
tugas/jadwal tampil di Kanban/jadwal dan pengingat berlaku; draft yang
ditolak tidak menjadi tugas. Anggota biasa tidak dapat menyetujui, dan
setiap keputusan tercatat siapa yang memutuskan dan kapan.

Keamanannya dirancang sejak awal:

- AI hanya dapat memanggil **9 tools** yang disediakan; AI tidak pernah
  menyentuh database, berkas, atau shell secara bebas.
- Identitas dan jabatan pemanggil berasal dari **konfigurasi yang dipasang
  manusia**, bukan dari klaim AI.
- Tidak ada tool keuangan AI; panggilan tool keuangan lama ditolak.
  AI tidak pernah menerima, melihat, atau memasukkan password.
- Pembuatan/perubahan jadwal, tugas, pembagian tim, struktur, dan
  penghapusan data oleh AI selalu berupa usulan yang menunggu
  persetujuan manusia; AI tidak dapat menyetujui usulannya sendiri.
- Setiap panggilan tool tercatat di **audit log**.

Panduan lengkapnya ada di [docs/MCP.md](docs/MCP.md).

### Real-Time lewat server Anda sendiri & Pengaturan MCP/AI

Di **Pengaturan → Integrasi Real-Time / Database API** Anda memilih
mode **Lokal** atau **Real-Time**. Untuk real-time, deploy server
pendamping Rust yang disertakan (`kalaartha-mcp sync-serve`), buat
token dengan `kalaartha-mcp gen-sync-token`, lalu salin URL + token
ke Pengaturan, tekan **Tes Koneksi**, dan data acara tersinkron
antar-perangkat (antrean offline tersinkron saat online lagi; tugas/
jadwal last-write-wins; keuangan tidak pernah ditimpa diam-diam;
password keuangan tidak pernah ikut sinkron). Token hanya tersimpan
lokal, tampil tersamar, dan tidak masuk ekspor/backup/log.

Di **Pengaturan → MCP / AI** Anda mengatur aktif/nonaktif AI, alamat
server MCP, token, tes koneksi, dan izin per domain (jadwal, tugas,
struktur/pembagian tim). Izin keuangan untuk AI **terkunci permanen**
dan tidak dapat diaktifkan siapa pun: tidak ada tool MCP keuangan,
server menolak keras panggilan keuangan apa pun (termasuk nama tool
lama/variasi dan injeksi argumen) dan mencatat percobaannya di audit.

Panduan deploy dan kontrak API:
[docs/integrasi-realtime-mcp.md](docs/integrasi-realtime-mcp.md).

### Pengingat Telegram & Discord

- Pengingat jadwal dan tenggat dapat dikirim ke **Telegram** dan **Discord**
  memakai token/webhook milik pengguna sendiri, yang dimasukkan di
  Pengaturan dan hanya disimpan di memori sesi.

### Lainnya

- **Onboarding** 3 slide saat pertama kali dibuka: cukup isi nama dan
  peran, atau langsung gabung grup dengan kode invite.
- **Profil**: ganti nama tampilan dan foto; nama profil inilah yang tampil
  di daftar anggota grup.
- **Pengaturan**: tema terang/gelap/sistem, warna aksen bernama, indikator
  status online, integrasi Real-Time/Database API, dan MCP/AI.
- **Bantuan**: halaman FAQ dan glosarium istilah panitia serta teori
  manajemen proyek di dalam aplikasi.
- Penghapusan data selalu memakai dialog konfirmasi dan tombol **Urungkan**.
- Animasi halus dengan dukungan *reduced motion*, target klik besar, dan
  navigasi keyboard.

## Arsitektur & Model Deploy Sendiri

KalaArtha dirancang untuk **di-deploy sendiri oleh setiap pengguna/grup**.
Tidak ada database server pihak ketiga yang wajib, tidak ada akun layanan
pusat, dan data tidak dikirim ke server milik pengembang.

```text
┌────────────────────────────┐
│  Aplikasi Flutter (Dart)   │  Android · Windows · Linux · macOS
│  Akun lokal nama + jabatan │  Data persisten di perangkat pengguna
└─────────────┬──────────────┘
              │ ekspor Excel / PNG / berkas backup
              ▼
        Dibagikan manual antar-perangkat

┌────────────────────────────┐      ┌────────────────────────────┐
│  Asisten AI (MCP client)   │─────▶│  Server MCP Rust           │
│  di perangkat/server Anda  │ stdio│  di server Anda sendiri    │
└────────────────────────────┘      │  9 tools · cek jabatan ·   │
                                    │  Usulan AI · audit log     │
                                    └─────────────┬──────────────┘
                                                  │ JSON lokal
                                    ┌─────────────▼──────────────┐
                                    │  Folder data milik Anda    │
                                    └────────────────────────────┘
```

- **Aplikasi berjalan penuh lokal dan lancar tanpa database server.**
  Grup, anggota, jabatan, tim, jadwal, tugas, transaksi keuangan,
  notifikasi, audit keuangan, dan Usulan AI tersimpan persisten di
  perangkat.
- **Server MCP Rust dijalankan sendiri** di komputer/server Anda untuk
  AI jadwal/tugas/struktur. AI dilarang mengakses keuangan.
- **Batas jujur:** sinkronisasi multi-perangkat real-time belum tersedia.
  Kode invite bekerja untuk grup yang tersimpan di perangkat yang sama;
  berbagi antar-perangkat dilakukan lewat ekspor Excel, gambar struktur,
  atau berkas backup. Data aplikasi Flutter dan data server MCP saat ini
  juga masih terpisah.

Panduan lengkap: [docs/DEPLOY-SERVER-SENDIRI.md](docs/DEPLOY-SERVER-SENDIRI.md).

## Requirement

| Kebutuhan | Untuk apa |
|---|---|
| **Flutter SDK stable** | Membangun aplikasi; Dart sudah termasuk di dalamnya. |
| **Git** | Mengambil kode dari GitHub/fork Anda. |
| **Rust via rustup** | Membangun server MCP di `mcp-server/`. |
| **Android SDK + JDK 17** | Membangun APK sendiri. Android Studio adalah cara termudah memasangnya. |
| **Visual Studio 2022 + workload Desktop development with C++** | Hanya untuk membangun `.exe` Windows secara lokal. Tidak wajib bila memakai GitHub Actions. |

Perintah cek:

```bash
flutter doctor
flutter pub get
flutter test
cd mcp-server && cargo test && cd ..
```

## Cara Menjalankan Aplikasi

```bash
git clone <url-fork-atau-repository-anda>
cd kalaartha
flutter pub get

# Android (HP/emulator terhubung)
flutter run

# Desktop
flutter run -d windows   # atau -d linux / -d macos
```

Tanpa konfigurasi tambahan aplikasi berjalan dalam **Mode Lokal**.
AI generator opsional yang kompatibel OpenAI dapat dikonfigurasi lewat
`--dart-define` (lihat [`.env.example`](.env.example)); tanpa itu generator
lokal dipakai. Jangan commit API key/token asli.

## Deploy APK Sendiri

### Build APK di komputer Anda

Prasyarat: Flutter SDK, Android SDK, dan JDK 17. Periksa dengan
`flutter doctor`, lalu jalankan:

```bash
flutter pub get
flutter build apk --release
```

Hasil APK universal:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Untuk APK lebih kecil per arsitektur CPU:

```bash
flutter build apk --release --split-per-abi
```

Hasilnya berada di folder yang sama, misalnya
`app-arm64-v8a-release.apk`, `app-armeabi-v7a-release.apk`, dan
`app-x86_64-release.apk`. Salin APK ke HP Android lalu buka untuk
memasang; Android mungkin meminta izin memasang dari sumber tersebut.
Atau pasang dari komputer:

```bash
flutter install --release
# atau:
adb install build/app/outputs/flutter-apk/app-release.apk
```

### Build APK dari fork GitHub Anda

1. Fork repository ini ke akun GitHub Anda.
2. Buka tab **Actions** pada fork Anda.
3. Pilih **Build KalaArtha APK** lalu klik **Run workflow**.
4. Setelah selesai, unduh artifact **KalaArtha-APK** dan ekstrak APK-nya.

### Signing untuk rilis / Play Store

APK hasil build tanpa keystore rilis memakai debug signing dan cocok
untuk pengujian, bukan rilis Play Store. Untuk rilis Anda sendiri:

1. Buat keystore milik Anda dan simpan di luar repository.
2. Buat `android/key.properties` lokal berisi `storeFile`,
   `storePassword`, `keyAlias`, dan `keyPassword`.
3. Jalankan lagi `flutter build apk --release`.

`android/key.properties`, berkas `.keystore`, dan `.jks` sudah ditutup
`.gitignore`. **Jangan pernah commit keystore atau passwordnya ke
GitHub.** Untuk Play Store, format yang biasanya diminta adalah App
Bundle: `flutter build appbundle --release`.

## Deploy Server MCP Sendiri

```bash
cd mcp-server
cargo build --release
cargo test
./target/release/kalaartha-mcp --help
```

Server MCP berjalan lewat stdio dan biasanya dipanggil aplikasi AI di
komputer/server yang sama. Contoh Docker, systemd, token per pengguna,
backup, dan keamanan jaringan ada di
[docs/DEPLOY-SERVER-SENDIRI.md](docs/DEPLOY-SERVER-SENDIRI.md) dan
[docs/MCP.md](docs/MCP.md).

## Menjadikan .exe Windows

Fork/unggah proyek ini ke GitHub Anda, buka tab **Actions**, pilih
**Build KalaArtha Windows (.exe)**, klik **Run workflow**, lalu unduh
artifact **KalaArtha-Setup**: satu file installer `KalaArtha-Setup.exe`
(klik, install per-user tanpa admin, selesai; ada shortcut Desktop/Start
Menu dan uninstaller). Artifact **KalaArtha-Windows** (zip folder Release)
tetap tersedia untuk yang mau menjalankan tanpa install. Installer belum
ditandatangani (code signing), jadi Windows SmartScreen mungkin tampil —
klik **More info → Run anyway** bila percaya sumbernya. Detailnya ada di
[docs/PANDUAN-PUBLISH-GITHUB.md](docs/PANDUAN-PUBLISH-GITHUB.md) dan
[docs/PANDUAN-BUILD-EXE.md](docs/PANDUAN-BUILD-EXE.md).

## Keamanan & Model Jabatan

| Hal | Aturan |
|---|---|
| Membuat grup | Siapa pun; pembuat menjadi Ketua |
| Kode invite | Unik per grup; hanya Ketua yang dapat membuat kode baru |
| Mengubah jabatan / menunjuk Bendahara | Ketua |
| Jadwal | Dibuat/diubah Koordinator atau Ketua |
| Keuangan | Dimiliki Bendahara; editor dipilih Bendahara; wajib buka kunci password dari Ketua |
| Password keuangan | Dibuat Ketua saat membuat project acara, hanya untuk Bendahara/tim keuangan; tersimpan sebagai hash ber-salt; sesi 10 menit; percobaan salah dibatasi |
| AI (MCP) | Hanya lewat 9 tools; AI dilarang di keuangan; AI tidak tahu password; semua tercatat di audit log |
| Data | Tersimpan lokal/di server Anda sendiri; tidak ada layanan pihak ketiga wajib |
| Rahasia | Tidak ada API key/token/password tertanam; token berasal dari pengguna dan tidak boleh di-commit |

Detail lengkap: [SECURITY.md](SECURITY.md).

## Struktur Folder

```text
kalaartha/
├── android/              # Proyek Android untuk build APK
├── lib/                  # Aplikasi Flutter (Dart)
│   ├── main.dart         # Titik masuk aplikasi
│   ├── committee.dart    # Grup panitia, invite, anggota, jabatan
│   ├── finance_password.dart  # Hash & sesi password keuangan
│   ├── state.dart        # State, persistensi lokal, aturan akses
│   ├── pages/            # Beranda, Panitia, Jadwal, Tugas, Keuangan, dll.
│   ├── services/         # AI lokal/opsional, pengingat, ekspor Excel
│   └── widgets/          # Komponen UI bersama
├── mcp-server/           # Server MCP Rust untuk deploy sendiri
│   ├── Dockerfile        # Image server MCP
│   ├── docker-compose.yml
│   ├── src/              # Tools, keamanan, penyimpanan, audit log
│   └── tests/            # Uji integrasi stdio MCP
├── docs/                 # Panduan deploy, MCP, publish, build .exe
│   └── screenshots/      # Screenshot asli aplikasi
├── test/                 # Pengujian Flutter
├── assets/               # Logo aplikasi
└── .github/workflows/    # CI, build APK, build .exe, cargo test
```

## Biaya

KalaArtha dirancang agar bisa dipakai **gratis**. Rinciannya jujur:

| Kebutuhan | Biaya |
|---|---|
| Aplikasi lokal (Mode Lokal) | **Gratis** — tidak ada biaya lisensi KalaArtha (MIT), tidak ada biaya database pihak ketiga |
| Repository GitHub publik + GitHub Actions build `.exe`/APK | **Gratis** dalam batas wajar GitHub untuk repository publik |
| Deploy server sendiri di komputer/server rumah atau kampus | **Gratis**, hanya listrik + internet Anda sendiri |
| Menyewa VPS + domain (opsional) | Berbayar — perkiraan umum VPS kecil sekitar **Rp50.000–Rp150.000/bulan** dan domain sekitar **Rp100.000–Rp200.000/tahun**. Ini hanya **kisaran perkiraan**, bukan harga pasti; harga tiap penyedia berbeda dan bisa berubah. Ada juga opsi gratis terbatas dari penyedia tertentu, tetapi syarat dan kuotanya bisa berubah sewaktu-waktu |
| Install APK langsung ke HP (sideload) | **Gratis** |
| Publish resmi ke Google Play Store (opsional) | Ada biaya pendaftaran developer Google Play **sekali bayar** (saat ini US$25) bila ingin publish resmi; tidak wajib |

Tidak ada biaya wajib untuk memakai KalaArtha. Biaya hanya muncul bila Anda sendiri memilih menyewa VPS/domain atau publish ke Play Store.

## Collaboration / Kontribusi

Dukungan dan kontribusi Anda sangat kami harapkan. Ada beberapa cara:

- **Beri star ⭐ dan fork** repository ini agar lebih banyak panitia terbantu.
- **Laporkan bug / usulkan fitur** lewat tab **Issues** (tulis langkah reproduksi dan screenshot bila bisa).
- **Diskusi** ide dan pertanyaan lewat tab **Discussions** bila diaktifkan pemilik repo.
- **Kirim kode**: fork → buat branch → ubah → jalankan test → buka **Pull Request**.
  Panduan ringkasnya ada di [CONTRIBUTING.md](CONTRIBUTING.md).

### Siapa yang jadi collaborator GitHub?

| Peran | Akses GitHub yang disarankan |
|---|---|
| Pemilik proyek / Ketua panitia pengembang | **Admin** |
| Pengembang inti (menulis kode rutin) | **Write** atau **Maintain** |
| Peninjau / reviewer / dokumentasi | **Read** atau **Triage** |
| Anggota panitia biasa | **Tidak perlu** collaborator GitHub — cukup join grup di aplikasi dengan kode undangan `KALA-XXXXXX` |

Collaborator hanya untuk orang yang mengembangkan **kode**, bukan untuk memakai aplikasi.

Cara menambah collaborator (pemilik repo): buka repository di GitHub →
**Settings → Collaborators → Add people** → masukkan username/email →
pilih peran → kirim undangan. Orang tersebut harus menerima undangan dulu
sebelum bisa push.

### Aturan kontribusi singkat

- **Jangan commit rahasia**: token MCP, password keuangan, file `.env` asli,
  keystore (`.jks`/`.keystore`), dan `android/key.properties` tidak boleh masuk repo.
- Jalankan `flutter test` dan `cargo test` sebelum membuka Pull Request.
- **AI tidak boleh menyentuh keuangan** — jangan menambah tool/fitur AI untuk
  transaksi, anggaran, atau password keuangan.
- **Password keuangan hanya untuk Bendahara** dan editor yang dipilih Bendahara;
  jangan membuat jalan pintas yang melewati aturan ini.
- Usulan AI tetap harus menunggu persetujuan manusia (Ketua/Koordinator).

## Pengujian

```bash
flutter analyze --no-fatal-infos
flutter test
cd mcp-server && cargo test
```

## Dokumentasi

- [docs/DEPLOY-SERVER-SENDIRI.md](docs/DEPLOY-SERVER-SENDIRI.md) —
  deploy server MCP dan data di server Anda sendiri.
- [docs/MCP.md](docs/MCP.md) — server MCP Rust dan AI.
- [docs/PANDUAN-PUBLISH-GITHUB.md](docs/PANDUAN-PUBLISH-GITHUB.md) —
  publish/fork di GitHub, Release, APK, .exe, dan collaborator.
- [docs/PANDUAN-BUILD-EXE.md](docs/PANDUAN-BUILD-EXE.md) — build Windows.
- [SECURITY.md](SECURITY.md) — model keamanan.
- [CONTRIBUTING.md](CONTRIBUTING.md) — cara berkontribusi dan collaboration.

## Lisensi

Proyek ini dilisensikan di bawah [MIT License](LICENSE).
