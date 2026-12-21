# Keamanan & Privasi

## Model keamanan

KalaArtha punya dua lapisan yang saling menguatkan:

1. **Aplikasi Flutter (Dart)** — antarmuka pengguna. Tombol yang tidak
   berhak dipakai dinonaktifkan **beserta alasannya**, dan layer state
   menolak mutasi tanpa hak.
2. **Server MCP Rust** (`mcp-server/`) — inti keamanan untuk AI. AI hanya
   dapat memanggil 9 tools yang disediakan; setiap panggilan divalidasi
   ketat, dicek jabatannya, dan tercatat di audit log. Lihat
   [docs/MCP.md](docs/MCP.md).
Mode pemakaian:

- **Mode Lokal / deploy sendiri**: masuk dengan nama + jabatan; grup,
  kode invite, anggota, jabatan, tim, jadwal, tugas, transaksi,
  notifikasi, audit, Usulan AI, anggaran, dan hash password keuangan
  tersimpan persisten di perangkat pengguna. Server MCP Rust opsional
  dijalankan di komputer/server pengguna sendiri. Tidak ada database
  server pihak ketiga yang wajib.

## Aturan akses

- **Ketua** membuat grup, mengubah jabatan, menunjuk Bendahara, dan dapat
  membuat kode invite baru. Ketua **tidak otomatis** dapat mengedit
  keuangan.
- **Bendahara adalah pemilik utama keuangan grup.** Hanya Bendahara dan
  **editor keuangan yang dipilih Bendahara** yang dapat mengatur keuangan.
  Mengetahui password keuangan saja tidak cukup — pengguna juga harus
  Bendahara atau editor pilihan Bendahara. Bila Bendahara diganti,
  Bendahara lama turun menjadi Anggota, daftar editor dikosongkan, dan
  sesi keuangan ditutup.
- **Jadwal** hanya dapat dibuat/diubah oleh Koordinator atau Ketua;
  anggota lain hanya melihat.
- **Kode invite** unik per grup (format `KALA-XXXXXX`). Hanya Ketua yang
  dapat membuat kode baru, dan kode lama langsung gugur. Daftar anggota,
  nama profil, dan status jabatan tersimpan lokal di perangkat.
- Penegakan berlapis: UI, layer state aplikasi, dan server MCP Rust
  untuk panggilan AI.

## Password keuangan dari Ketua

- Password keuangan dibuat **Ketua saat pertama membuat project acara**
  (input + konfirmasi). Muncul alert: "Password ini digunakan untuk tim
  keuangan (Bendahara). Berikan password ini hanya kepada
  Bendahara/tim keuangan, jangan dibagikan ke anggota lain." Minimal 8
  karakter serta memuat huruf dan angka. Bendahara/editor pilihannya
  memasukkan password itu untuk membuka sesi keuangan.
- Password asli **tidak pernah disimpan**. Yang disimpan hanya hash
  ber-salt yang kuat:
  - aplikasi lokal: PBKDF2-HMAC-SHA256, salt acak 16 byte, 60.000
    iterasi, perbandingan konstan;
  - server MCP Rust: Argon2id;
- Mengedit keuangan memerlukan **buka kunci** dengan password tersebut.
  Sesi terbuka selama **10 menit**, lalu terkunci lagi; ada tombol
  **Kunci Sekarang**.
- Percobaan password salah dibatasi: lima kali salah menyebabkan jeda
  1 menit, kemudian 5 menit, lalu 15 menit. Percobaan salah dan aktivitas
  keuangan penting dicatat dalam audit log.
- Ganti password dilakukan Ketua dengan password lama + konfirmasi,
  disertai alert yang sama. Reset password lupa dilakukan Ketua dengan
  konfirmasi eksplisit. Jaga password ini baik-baik dan jangan
  membagikannya ke anggota lain atau AI.

## AI dan server MCP

- Identitas serta jabatan pemanggil berasal dari **konfigurasi MCP client
  yang dipasang manusia**, bukan dari argumen tool yang dibuat AI. Untuk
  server yang di-host, token per pengguna wajib cocok (hash SHA-256)
  sebelum identitas diterima.
- **AI dilarang di keuangan.** Tidak ada tool keuangan AI (anggaran,
  transaksi, ringkasan, LPJ, hapus transaksi); panggilan tool keuangan
  lama ditolak. AI hanya mengusulkan jadwal, tugas, pembagian tim, dan
  struktur sebagai draft menunggu persetujuan Ketua/Koordinator.
  Keuangan murni diatur manusia Bendahara/editor pilihannya, termasuk
  unduhan laporan Excel yang hanya tersedia saat sesi keuangan terbuka.
- **AI tidak pernah menerima, melihat, atau memasukkan password.**
  Password hanya dimasukkan manusia lewat terminal server MCP; tidak ada
  tool password.
- Penghapusan data oleh AI selalu berupa usulan yang menunggu persetujuan
  manusia.
- Server tidak menyediakan akses berkas atau shell bebas untuk AI, tidak
  menyimpan rahasia, dan mencatat setiap panggilan tool ke audit log
  (`audit.jsonl`).

## Rahasia & kredensial

- **Tidak ada secret di kode.** Tidak ada API key, token, atau password
  yang tertanam (hardcoded) di repositori ini.
- **Akun lokal** hanya nama + jabatan di perangkat; tidak ada password
  akun server. Password keuangan hanya tersimpan sebagai hash.
- **Token Telegram, webhook Discord, dan API key AI** hanya berasal dari
  input pengguna / `--dart-define`, disimpan di memori sesi, dan tidak
  pernah ditulis ke berkas, di-commit, atau dicetak ke log.
- `.gitignore` menutup `.env` (kecuali `.env.example` tanpa nilai),
  keystore, dan berkas kredensial lain. Jangan mengunggah `.env`, token,
  atau password ke GitHub; bila terlanjur terunggah, segera ganti/cabut
  rahasia itu di layanan asalnya.

## Praktik aman untuk pengguna & pengelola

- Jangan bagikan kode invite ke publik; bagikan hanya kepada calon
  anggota. Bila bocor, Ketua membuat kode baru.
- Jangan bagikan token bot Telegram/webhook Discord; siapa pun yang
  memegangnya dapat mengirim pesan atas nama bot/kanal Anda. Untuk
  produksi, simpan token sebagai secret di server Anda sendiri dan
  kirim pengingat dari server tersebut.
- Aktifkan 2FA pada akun GitHub dan beri akses Write hanya kepada orang
  yang ikut mengembangkan kode — anggota panitia biasa cukup bergabung
  dengan kode invite, tidak perlu menjadi collaborator GitHub.
- Bila server MCP di-host, wajib token per pengguna, firewall, dan
  backup folder data terenkripsi. Jangan ekspos server tanpa token.
- Untuk distribusi Windows, pertimbangkan *code signing* agar pengguna
  tidak terkena peringatan SmartScreen/antivirus. Lihat
  [docs/PANDUAN-BUILD-EXE.md](docs/PANDUAN-BUILD-EXE.md).

## Melaporkan kerentanan

Bila Anda menemukan masalah keamanan, silakan buat *issue* di repo ini
dengan label `security` (atau hubungi pengelola repo secara privat bila
masalahnya sensitif). Mohon jangan menyertakan data pribadi, token, atau
password dalam laporan.
