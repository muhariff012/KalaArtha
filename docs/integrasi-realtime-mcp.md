# Integrasi Real-Time / Database API & MCP/AI

> Baru pertama kali? Mulai dari
> [PANDUAN-SERVER-REALTIME.md](PANDUAN-SERVER-REALTIME.md), yang
> menjelaskan langkah server, URL/token, indikator **Server
> terhubung**, perangkat kedua, dan pemecahan masalah dengan bahasa
> sederhana. Dokumen ini adalah ringkasan teknis dan kontrak API.

KalaArtha tetap **self-deploy**: tidak ada server pusat dan tidak ada
database yang wajib. Ada dua mode di **Pengaturan → Integrasi
Real-Time / Database API**:

- **Lokal** (bawaan): semua data tersimpan di perangkat ini.
- **Real-Time**: data acara tersinkron antar-perangkat lewat server
  pendamping yang Anda deploy sendiri. Anda yang punya server dan
  databasenya; aplikasi hanya membutuhkan **URL + token**.

## Menyalakan real-time (5 menit)

1. Buat token sinkronisasi di komputer/server Anda:

   ```bash
   kalaartha-mcp gen-sync-token
   ```

2. Jalankan server pendamping (satu binary Rust, tanpa database
   server terpisah; data disimpan sebagai berkas JSON per acara di
   folder data server):

   ```bash
   KALAARTHA_SYNC_TOKEN=<token-dari-langkah-1> \
   KALAARTHA_SYNC_DATA_DIR=./kalaartha-sync-data \
   kalaartha-mcp sync-serve --port 8787
   ```

   Atau dengan Docker dari folder `mcp-server/`:

   ```bash
   KALAARTHA_SYNC_TOKEN=<token> docker compose up -d kalaartha-sync
   ```

3. Di aplikasi: **Pengaturan → Integrasi Real-Time / Database API**,
   pilih **Real-Time**, isi **URL API** (mis.
   `https://server-anda.example:8787`) dan **token** dari langkah 1,
   lalu tekan **Tes Koneksi**.
4. Tekan **Sinkronkan Sekarang**. Perangkat lain memakai URL + token
   yang sama untuk acara yang sama; perubahan tugas/jadwal/struktur
   (dan keuangan antar-perangkat manusia) akan bertemu di server.

Untuk akses dari internet, taruh server di belakang HTTPS
(reverse proxy) dan jangan bagikan token ke orang di luar panitia.
Token hanya tersimpan lokal di perangkat, ditampilkan tersamar di
Pengaturan, dan tidak masuk ekspor/backup/log aplikasi.

## Cara sinkronisasi bekerja

- Setiap perubahan saat mode Real-Time masuk **antrean offline** dan
  tersinkron otomatis beberapa detik kemudian; bila jaringan putus,
  antrean tetap ada dan dicoba lagi pada perubahan berikutnya atau
  tombol **Sinkronkan Sekarang**. Status dan waktu sinkron terakhir
  tampil di Pengaturan.
- **Tugas & jadwal**: gabungan per item, *last-write-wins*
  berdasarkan waktu ubah terakhir.
- **Keuangan tidak pernah ditimpa diam-diam**: bila transaksi,
  pengajuan dana, pagu, atau RAB yang sama berbeda di dua perangkat,
  sinkronisasi berhenti dengan pesan konflik dan meminta bendahara
  menyamakan manual.
- **Password keuangan tidak pernah ikut sinkronisasi** dan server
  menolak payload yang memuatnya. Setiap perangkat mengatur password
  keuangannya sendiri lewat ketua/bendahara.
- Batas versi ini: penghapusan item belum menyebar antar-perangkat
  (item yang dihapus di satu perangkat dapat muncul lagi dari
  perangkat lain), dan sinkronisasi berjalan saat aplikasi aktif
  (bukan push latar belakang).

## Kontrak API (untuk yang ingin membuat server sendiri)

Autentikasi semua endpoint: header `Authorization: Bearer <token>`.

| Endpoint | Keterangan |
| --- | --- |
| `GET /health` | `{ok, service, version}` |
| `GET /v1/events/{eventId}/state` | `{revision, updatedAt, state}` atau 404 |
| `PUT /v1/events/{eventId}/state` | body `{baseRevision, state, clientId}` → `{revision, updatedAt}`; 409 + keadaan server bila `baseRevision` kedaluwarsa |

`state` adalah format backup satu acara (`kalaartha-backup-v1`)
tanpa password keuangan.

## MCP / AI di Pengaturan

**Pengaturan → MCP / AI**: aktif/nonaktif, alamat server MCP (URL
atau perintah, mis. `kalaartha-mcp serve`), token, tombol **Tes
Koneksi MCP**, dan izin per domain yang diatur ketua/koordinator:

- Jadwal / rundown
- Tugas / pembagian kerja
- Struktur / pembagian tim

AI hanya membuat **Usulan AI** yang menunggu persetujuan manusia;
AI tidak memutuskan final dan tidak dapat menyetujui usulannya
sendiri.

### Keuangan untuk AI: ditolak berlapis

- Izin keuangan AI di Pengaturan **terkunci permanen** dan tidak
  dapat diaktifkan siapa pun, termasuk ketua.
- Tidak ada tool MCP keuangan (9 tool yang ada semuanya
  non-keuangan).
- Server MCP menolak keras panggilan keuangan apa pun, termasuk
  nama tool lama/variasi (mis. `ringkas_keuangan`, `lihat_saldo`,
  `finance_summary`) dan injeksi lewat argumen; percobaan dicatat
  di audit log.
- AI tidak dapat membaca siapa editor keuangan, tidak tahu password
  keuangan, dan token MCP berbeda dari token sinkronisasi sehingga
  AI tidak punya jalan ke endpoint sinkronisasi.
- Keuangan hanya dikelola bendahara dan editor pilihan bendahara,
  dengan password yang dibuat ketua saat acara dibuat.
