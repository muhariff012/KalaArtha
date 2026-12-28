# Panduan Server Real-Time KalaArtha untuk Pemula

Panduan ini untuk menyambungkan KalaArtha di beberapa HP/komputer
melalui **server milik Anda sendiri**. Tidak ada database server
terpisah yang wajib dipasang: server pendamping KalaArtha menyimpan
satu berkas JSON per acara di folder datanya.

Kalau hanya memakai satu HP, Anda **tidak perlu** server ini. Tetap
pakai **Mode Lokal**.

## Gambaran Sederhana

```text
HP Ketua ─────┐
HP Bendahara ─┼─ URL + token ─ Server KalaArtha Anda
HP Koordinator┘                 (komputer/VPS yang menyala)
```

- **URL** adalah alamat server, misalnya
  `http://192.168.1.10:8787` di Wi-Fi yang sama atau
  `https://kalaartha.contoh.com` di internet.
- **Token** adalah kunci rahasia server. Semua perangkat panitia yang
  boleh sinkron memakai token yang sama.
- Indikator di bagian atas aplikasi menunjukkan keadaan server.
  Hijau **Server terhubung** berarti server benar-benar menjawab.

> **Penting:** tulisan **Online** hanya berarti HP punya internet.
> Itu belum berarti server KalaArtha terhubung. Selalu lihat
> indikator server.

## Pilih Cara Pakai

### A. Wi-Fi yang sama — paling mudah untuk mencoba

Cocok bila server dan HP berada di jaringan rumah/kantor yang sama.
URL memakai alamat IP lokal komputer server, misalnya
`http://192.168.1.10:8787`.

Kelebihan: tidak perlu domain dan HTTPS.
Batas: dari luar Wi-Fi itu, HP tidak dapat menjangkau server.

### B. Internet — untuk panitia di tempat berbeda

Server harus dapat dijangkau dari internet dan **wajib HTTPS**
melalui reverse proxy, misalnya Caddy, Nginx, atau layanan tunnel
yang Anda kelola. URL-nya misalnya `https://kalaartha.contoh.com`.

Aplikasi menolak HTTP publik agar token dan data tidak lewat
jaringan tanpa enkripsi. Jangan membuka port server langsung ke
internet tanpa HTTPS, firewall, dan token yang kuat.

## Langkah 1 — Siapkan Program Server

Anda membutuhkan folder proyek KalaArtha dan Rust dari
[rustup.rs](https://rustup.rs), atau Docker.

### Cara Linux/macOS tanpa Docker

Buka terminal di folder proyek:

```bash
cd mcp-server
cargo build --release --locked
```

Program hasil build berada di:

```text
target/release/kalaartha-mcp
```

### Cara Windows tanpa Docker

Buka PowerShell di folder proyek:

```powershell
cd mcp-server
cargo build --release --locked
```

Program hasil build berada di:

```text
target\release\kalaartha-mcp.exe
```

### Cara Docker

Docker tidak memerlukan Rust di komputer host. Langkah Docker ada
setelah pembuatan token di bawah.

## Langkah 2 — Buat Token

Token dibuat oleh program server. Jangan membuat token pendek seperti
nama acara atau tanggal lahir.

Linux/macOS:

```bash
./target/release/kalaartha-mcp gen-sync-token
```

Windows PowerShell:

```powershell
.\target\release\kalaartha-mcp.exe gen-sync-token
```

Simpan hasil token di pengelola kata sandi Anda. Token ini akan
ditempel ke server dan ke aplikasi. Jangan kirim token ke grup
publik, jangan unggah ke GitHub, dan jangan tampilkan di screenshot.

## Langkah 3 — Jalankan Server

Server harus tetap menyala selama panitia ingin sinkron. Menutup
terminal/proses server akan memutus koneksi, tetapi data di HP tetap
aman dan perubahan masuk antrean.

### Linux/macOS

Ganti `TOKEN_ANDA` dengan token dari Langkah 2:

```bash
mkdir -p "$HOME/kalaartha-sync-data"
KALAARTHA_SYNC_TOKEN='TOKEN_ANDA' \
KALAARTHA_SYNC_DATA_DIR="$HOME/kalaartha-sync-data" \
./target/release/kalaartha-mcp sync-serve --port 8787
```

Biarkan terminal itu terbuka.

### Windows PowerShell

```powershell
New-Item -ItemType Directory -Force "$HOME\kalaartha-sync-data"
$env:KALAARTHA_SYNC_TOKEN = 'TOKEN_ANDA'
$env:KALAARTHA_SYNC_DATA_DIR = "$HOME\kalaartha-sync-data"
.\target\release\kalaartha-mcp.exe sync-serve --port 8787
```

Biarkan jendela PowerShell itu terbuka. Bila Windows Firewall
bertanya, izinkan hanya pada jaringan pribadi bila server memang
untuk Wi-Fi sendiri.

### Docker

Dari folder `mcp-server`:

```bash
KALAARTHA_SYNC_TOKEN='TOKEN_ANDA' docker compose up -d kalaartha-sync
docker compose ps
```

Untuk melihat log:

```bash
docker compose logs -f kalaartha-sync
```

Untuk berhenti:

```bash
docker compose stop kalaartha-sync
```

Data Docker tersimpan pada volume `kalaartha-sync-data`.

## Langkah 4 — Tentukan URL Server

### Di Wi-Fi yang sama

Cari alamat IP lokal komputer server:

- Linux: `hostname -I`
- macOS: Pengaturan Sistem → Wi-Fi → Detail, atau `ipconfig getifaddr en0`
- Windows: `ipconfig`, lihat **IPv4 Address**

Contoh bila IP server `192.168.1.10`, URL aplikasi adalah:

```text
http://192.168.1.10:8787
```

Jangan memakai `localhost` di HP. Di HP, `localhost` berarti HP itu
sendiri, bukan komputer server. `localhost` hanya cocok bila aplikasi
dan server berjalan di komputer yang sama.

### Di internet

Pakai alamat HTTPS reverse proxy Anda, misalnya:

```text
https://kalaartha.contoh.com
```

Reverse proxy meneruskan permintaan ke server KalaArtha di port
`8787`. Pastikan sertifikat HTTPS valid dan firewall hanya membuka
port yang diperlukan.

## Langkah 5 — Sambungkan Aplikasi Pertama

1. Buka acara nyata yang akan disinkronkan. Data contoh tidak
   disinkronkan.
2. Buka **Pengaturan → Integrasi Real-Time / Database API**.
3. Pilih **Real-Time**.
4. Isi **URL API database/server** dari Langkah 4.
5. Isi **API key / token server** dari Langkah 2.
6. Tekan **Tes Koneksi**.
7. Berhasil bila indikator menjadi hijau dan bertuliskan
   **Server terhubung**.
8. Tekan **Sinkronkan Sekarang**.
9. Berhasil bila status menunjukkan **Tersinkron** dan waktu sinkron
   terakhir terisi.

Jangan lanjut ke HP lain sebelum indikator perangkat pertama hijau.

## Langkah 6 — Sambungkan HP/Perangkat Lain

Perangkat lain harus membuka **acara yang sama**, bukan membuat acara
baru dengan nama yang sama. Identitas acara harus sama agar bertemu
di server.

1. Di perangkat pertama, buka **Panitia** lalu **Backup Acara**.
2. Kirim berkas backup itu ke perangkat lain melalui cara yang aman.
   Backup tidak memuat password keuangan.
3. Di perangkat lain, buka **Panitia → Restore Backup** dan pilih
   berkas tersebut.
4. Ketua membuat password keuangan baru di perangkat itu bila
   diminta. Password keuangan memang tidak ikut sinkronisasi.
5. Buka **Pengaturan → Integrasi Real-Time / Database API**.
6. Pilih **Real-Time**, isi URL dan token yang sama.
7. Tekan **Tes Koneksi** sampai indikator hijau.
8. Tekan **Sinkronkan Sekarang**.

Uji sederhana: buat tugas percobaan di HP pertama, tunggu beberapa
detik atau tekan **Sinkronkan Sekarang**, lalu sinkronkan HP kedua.
Tugas itu harus muncul di HP kedua.

## Arti Indikator Server

| Indikator | Arti | Yang dilakukan |
| --- | --- | --- |
| **Mode lokal** | Data hanya di perangkat ini | Nyalakan Real-Time di Pengaturan bila perlu |
| **Server belum diatur** | URL atau token kosong | Isi keduanya |
| **Server belum dites** | URL/token ada, tetapi belum diperiksa pada sesi ini | Tekan Tes Koneksi |
| **Memeriksa server…** | Aplikasi sedang menghubungi server | Tunggu sebentar |
| **Server terhubung** | Server menjawab dengan token yang benar | Tekan Sinkronkan Sekarang bila perlu |
| **Menyinkronkan…** | Data sedang dikirim/diambil | Jangan tutup aplikasi sebentar |
| **Menunggu sinkron** | Ada perubahan belum sampai ke server | Periksa jaringan, lalu Sinkronkan Sekarang |
| **Server tidak terhubung** | Server tidak menjawab atau token/URL salah | Ikuti pemecahan masalah di bawah |
| **Konflik sinkron** | Data keuangan berbeda di dua perangkat | Samakan manual bersama Bendahara; aplikasi tidak menimpa diam-diam |

Ketuk indikator di bagian atas aplikasi untuk membuka Pengaturan.

## Pemecahan Masalah

### Indikator tetap “Server belum diatur”

URL atau token masih kosong. Isi keduanya, pilih **Real-Time**, lalu
tekan **Tes Koneksi**. Token yang sudah tersimpan tampil tersamar;
kolom token kosong saat membuka Pengaturan bukan berarti token
hilang.

### “Tidak terhubung” di Wi-Fi yang sama

Periksa satu per satu:

1. Server `sync-serve` masih menyala.
2. HP dan komputer server berada di Wi-Fi yang sama.
3. URL memakai IP komputer server, bukan `localhost`.
4. Port URL adalah `8787`, kecuali Anda mengubahnya.
5. Firewall komputer mengizinkan program/port pada jaringan pribadi.
6. Token di aplikasi sama persis dengan token server, tanpa spasi
   tambahan di awal/akhir.

### Server menjawab 401

Token salah atau token server sudah diganti. Tempel token yang benar
di aplikasi. Bila token pernah bocor, hentikan server, buat token
baru, jalankan server dengan token baru, lalu ganti token di semua
perangkat.

### HTTP publik ditolak aplikasi

Itu perlindungan keamanan. Untuk internet gunakan HTTPS. HTTP hanya
diizinkan untuk `localhost` dan jaringan lokal.

### Indikator hijau, tetapi data HP lain belum berubah

1. Pastikan kedua perangkat membuka acara hasil restore yang sama.
2. Tekan **Sinkronkan Sekarang** di perangkat yang mengubah data.
3. Tekan **Sinkronkan Sekarang** di perangkat penerima.
4. Sinkronisasi berjalan saat aplikasi aktif, bukan push latar
   belakang. Buka aplikasi penerima agar data diambil.

### Menunggu sinkron terus

Data belum hilang; perubahan berada di antrean perangkat. Sambungkan
jaringan, pastikan server menyala, lalu tekan **Sinkronkan
Sekarang**. Jangan menghapus data aplikasi sebelum antrean berhasil
terkirim.

### Konflik keuangan

Aplikasi sengaja berhenti agar transaksi, pagu, RAB, atau pengajuan
dana tidak tertimpa diam-diam. Bendahara membandingkan data di kedua
perangkat, menyamakan yang benar, lalu sinkronkan lagi. AI tidak
terlibat dalam keuangan.

## Keamanan dan Backup

- Token sinkronisasi berbeda dari token MCP/AI. AI tidak mempunyai
  akses ke endpoint sinkronisasi.
- Password keuangan tidak pernah ikut sinkronisasi dan server
  menolak payload yang memuat password/hash keuangan.
- Batasi folder data server hanya untuk pengguna server.
- Backup folder data server secara berkala dan simpan salinannya di
  tempat lain yang aman.
- Perbarui sistem operasi dan program server secara berkala.
- Bila server tidak lagi dipakai, hentikan proses/container dan
  cabut token dengan menggantinya sebelum server dinyalakan lagi.

## Batas yang Perlu Diketahui

- Sinkronisasi berjalan saat aplikasi aktif; bukan notifikasi push
  latar belakang.
- Penghapusan item belum menyebar otomatis antar-perangkat dan dapat
  muncul lagi dari perangkat lain.
- Data aplikasi/sinkronisasi dan data server MCP saat ini masih
  terpisah; Usulan AI yang disetujui di server MCP belum otomatis
  muncul di aplikasi.
- Satu token bersama dipakai perangkat panitia. Siapa pun yang
  memegang token dapat menghubungi server sinkronisasi, jadi jaga
  token seperti kata sandi.

Panduan teknis dan kontrak API ada di
[integrasi-realtime-mcp.md](integrasi-realtime-mcp.md). Panduan
deploy server lengkap ada di
[DEPLOY-SERVER-SENDIRI.md](DEPLOY-SERVER-SENDIRI.md).
