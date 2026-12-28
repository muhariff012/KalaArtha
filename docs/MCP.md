# Panduan Server MCP KalaArtha (Rust)

Server MCP KalaArtha memungkinkan asisten AI bekerja otomatis di dalam grup
panitia: membuat jadwal, membuat dan membagi tugas, menyusun struktur
panitia, memeriksa konflik jadwal. AI dilarang mengakses keuangan. Server ini
ditulis dengan **Rust** dan berada di folder [`mcp-server/`](../mcp-server/).

MCP adalah singkatan dari *Model Context Protocol*: cara standar agar
aplikasi AI (disebut *MCP client*) memanggil "tools" yang disediakan
server. AI tidak pernah menyentuh database, berkas, atau shell secara
bebas — AI hanya dapat memanggil tools yang disediakan KalaArtha, dan
setiap panggilan divalidasi serta dicek jabatannya.

## Cara Build

Prasyarat: [Rust](https://rustup.rs/) terpasang (`cargo --version`).

```bash
cd mcp-server
cargo build --release
cargo test
```

Binary hasil build:

- Linux/macOS: `mcp-server/target/release/kalaartha-mcp`
- Windows: `mcp-server\target\release\kalaartha-mcp.exe`

## Cara Menjalankan

Server berjalan lewat **stdio** (JSON-RPC 2.0) dan biasanya dijalankan
otomatis oleh aplikasi AI, bukan diketik manual. Perintah manual yang
tersedia untuk manusia lewat terminal:

```text
kalaartha-mcp serve
kalaartha-mcp setup-password
kalaartha-mcp change-password
kalaartha-mcp reset-password
kalaartha-mcp unlock --user-id ID_BENDAHARA_ATAU_EDITOR
kalaartha-mcp lock
kalaartha-mcp status
kalaartha-mcp proposals
kalaartha-mcp approve --proposal ID_USULAN --approver ID_KETUA_ATAU_KOORDINATOR
kalaartha-mcp reject --proposal ID_USULAN --approver ID_KETUA_ATAU_KOORDINATOR
kalaartha-mcp appoint-treasurer --ketua-id ID --member-id ID
kalaartha-mcp set-finance-editor --bendahara-id ID --member-id ID --enabled true
```

Password keuangan **hanya** dimasukkan manusia lewat terminal ini. AI
tidak mempunyai tool password dan tidak pernah menerima password.

## Konfigurasi MCP Client

Tambahkan server ini ke konfigurasi MCP client Anda. Contoh generik
format `mcpServers` (dipakai banyak aplikasi AI):

```json
{
  "mcpServers": {
    "kalaartha": {
      "command": "/path/ke/kalaartha/mcp-server/target/release/kalaartha-mcp",
      "args": ["serve"],
      "env": {
        "KALAARTHA_CALLER_ID": "id-anggota-anda",
        "KALAARTHA_CALLER_NAME": "Nama Profil Anda",
        "KALAARTHA_CALLER_ROLE": "koordinator"
      }
    }
  }
}
```

Catatan:

- Ganti `/path/ke/kalaartha` dengan path sebenarnya di komputer Anda.
  Di Windows gunakan path berakhiran `kalaartha-mcp.exe` dan garis miring
  terbalik yang di-escape dalam JSON, misalnya
  `"C:\\kalaartha\\mcp-server\\target\\release\\kalaartha-mcp.exe"`.
- `KALAARTHA_CALLER_ID` adalah ID anggota Anda di grup,
  `KALAARTHA_CALLER_NAME` nama profil Anda, dan `KALAARTHA_CALLER_ROLE`
  jabatan Anda. Nilai jabatan yang dikenal: `ketua`, `wakil_ketua`,
  `sekretaris`, `bendahara`, `koordinator`, `anggota`.
- **Claude Desktop**: buka Settings → Developer → Edit Config, lalu
  tempel blok `mcpServers` di atas ke berkas
  `claude_desktop_config.json`, simpan, dan mulai ulang aplikasinya.
  Aplikasi MCP client lain memakai pola yang sama; sesuaikan lokasi
  berkas konfigurasinya.
- Setiap pengguna memasang konfigurasi dengan identitasnya sendiri di
  perangkatnya. Jangan membagikan berkas konfigurasi berisi token.

### Variabel lingkungan

| Variabel | Kegunaan |
|---|---|
| `KALAARTHA_CALLER_ID` | ID anggota pemanggil (wajib) |
| `KALAARTHA_CALLER_NAME` | Nama profil pemanggil (opsional) |
| `KALAARTHA_CALLER_ROLE` | Jabatan pemanggil (wajib) |
| `KALAARTHA_MCP_DATA_DIR` | Folder data server (bawaan: `~/.local/share/kalaartha-mcp`) |
| `KALAARTHA_MCP_TOKEN` + `KALAARTHA_MCP_TOKEN_HASH` | Token per pengguna (wajib); hash adalah SHA-256 hex dari token |
| `KALAARTHA_MCP_ALLOW_NO_TOKEN=1` | Pengecualian sadar untuk pemakaian lokal di komputer sendiri tanpa token |

## Daftar Tools

| Tool | Kegunaan | Siapa yang boleh |
|---|---|---|
| `buat_struktur_panitia` | Mengusulkan grup/panitia, anggota, dan pohon jabatan awal (draft) | Ketua |
| `buat_jadwal` | Mengusulkan jadwal panitia (draft) | Ketua, Koordinator |
| `ubah_jadwal` | Mengusulkan perubahan jadwal (draft) | Ketua, Koordinator |
| `buat_tugas` | Mengusulkan tugas untuk anggota (draft) | Ketua, Koordinator |
| `bagi_tugas` | Mengusulkan pembagian banyak tugas secara seimbang berdasarkan beban dan divisi (draft) | Ketua, Koordinator |
| `cek_konflik_jadwal` | Memeriksa konflik jadwal pada tanggal/jam tertentu | Semua anggota |
| `ringkas_progres` | Meringkas kemajuan tugas dan jadwal grup | Semua anggota |
| `daftar_anggota` | Daftar anggota beserta nama profil dan status jabatan | Semua anggota |
| `hapus_data` | Mengusulkan penghapusan jadwal/tugas (bukan transaksi) | Berupa usulan; menunggu persetujuan manusia |

## Model Kepercayaan & Keamanan

- **Identitas dari manusia, bukan dari AI.** ID, nama, dan jabatan
  pemanggil berasal dari konfigurasi MCP client yang dipasang manusia di
  perangkatnya. AI tidak dapat mengubah variabel lingkungan proses server
  dan tidak dapat mengklaim jabatan lain lewat argumen tool.
- **Server di-host wajib token per pengguna.** Bila
  `KALAARTHA_MCP_TOKEN_HASH` diisi, token pada `KALAARTHA_MCP_TOKEN`
  harus cocok sebelum identitas diterima. Token tidak pernah diterima
  lewat argumen tool.
- **AI dilarang di keuangan.** Tidak ada tool keuangan AI sama sekali
  (anggaran, transaksi, ringkasan keuangan, LPJ, hapus transaksi).
  Panggilan tool keuangan lama ditolak sebagai tidak dikenal. AI hanya
  untuk jadwal, tugas, pembagian tim, dan struktur (mode Usulan AI).
  Keuangan murni diatur manusia Bendahara/editor pilihannya.
- **Password tidak pernah ke AI.** Password keuangan dibuat Ketua saat
  pertama membuat project acara; alert mengingatkan password hanya untuk
  Bendahara/tim keuangan. Tersimpan sebagai hash Argon2id, hanya
  dimasukkan manusia lewat terminal/aplikasi. Tidak ada tool password.
- **Hapus data selalu usulan.** Tool `hapus_data` tidak langsung
  mengeksekusi; penghapusan menunggu persetujuan manusia.
- **Validasi ketat.** Setiap tool memvalidasi masukan: skema, batas
  panjang dan jumlah, tanggal yang valid, dan nominal yang masuk akal.
  Panggilan dengan jabatan yang salah ditolak.
- **Tidak ada akses bebas.** Server tidak menyediakan akses berkas atau
  shell untuk AI dan tidak menyimpan rahasia.

## Keuangan Tanpa AI

Keuangan tidak dapat diakses AI dalam bentuk apa pun. Bendahara mengatur
keuangan langsung di aplikasi KalaArtha sesudah membuka kunci dengan
password dari Ketua, dan dapat mengunduh laporan Excel dari halaman
Keuangan. Perintah terminal `setup-password`/`unlock`/`lock` hanya untuk
manusia yang mengelola data lokal server.

## Audit Log

Setiap panggilan tool — berhasil, berupa usulan, maupun ditolak — dicatat
di berkas `audit.jsonl` dalam folder data server. Setiap baris memuat
waktu, pemanggil, jabatan, nama tool, dan hasilnya, sehingga aktivitas AI
selalu dapat ditelusuri.

## Batas yang Perlu Diketahui

- Data server tersimpan sebagai **JSON lokal** di folder data Anda
  (`data.json`, `finance-session.json`, `audit.jsonl`). Tidak ada
  database server pihak ketiga.
- Grup di server MCP dan grup di aplikasi Flutter adalah data terpisah;
  usulan MCP yang disetujui belum otomatis muncul di aplikasi Flutter.
  Sinkronisasi antar-perangkat aplikasi tersedia terpisah lewat mode
  `sync-serve`. Lihat
  [DEPLOY-SERVER-SENDIRI.md](DEPLOY-SERVER-SENDIRI.md).
- Jalankan server ini hanya di perangkat yang Anda percayai, dan jangan
  membagikan folder datanya — folder itu memuat data grup dan hash
  password keuangan.


## Mode Usulan AI

Tools `buat_struktur_panitia`, `buat_jadwal`, `ubah_jadwal`,
`buat_tugas`, dan `bagi_tugas` tidak langsung membuat data resmi.
Hasilnya adalah draft berstatus `menunggu_persetujuan_manusia` dengan
`usulan_id`, AI tetap dilarang mengakses keuangan. Manusia
memeriksa daftar draft dengan perintah `proposals`, lalu menyetujui
atau menolak lewat terminal:

```bash
kalaartha-mcp proposals
kalaartha-mcp approve --proposal ID_USULAN --approver ID_KETUA_ATAU_KOORDINATOR
kalaartha-mcp reject --proposal ID_USULAN --approver ID_KETUA_ATAU_KOORDINATOR
```

Hanya Ketua/Koordinator yang dapat menyetujui draft tugas/jadwal/
struktur; anggota biasa ditolak. Untuk struktur awal yang belum resmi,
penyetuju adalah Ketua/Koordinator di dalam draft struktur itu sendiri.
AI tidak mempunyai tool persetujuan, sehingga tidak dapat menyetujui
usulannya sendiri. Draft yang ditolak tidak menjadi data resmi, dan
keputusan tercatat di audit log.
