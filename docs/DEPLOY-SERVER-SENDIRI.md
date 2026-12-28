# Deploy KalaArtha di Server Anda Sendiri

KalaArtha dirancang agar setiap pengguna/grup **men-deploy sendiri**.
Tidak ada database server pihak ketiga yang wajib, tidak ada akun layanan
pusat, dan data tidak dikirim ke server milik pengembang. Anda yang
memegang perangkat, folder data, token, dan backup Anda sendiri.

## Arsitektur

```text
Aplikasi Flutter (Android/Desktop)
  └─ Akun lokal nama + jabatan
  └─ Data persisten di perangkat pengguna
  └─ Berbagi antar-perangkat: ekspor Excel / PNG struktur / berkas backup

Aplikasi AI (MCP client) di komputer/server Anda
  └─ stdio JSON-RPC 2.0
      └─ Server MCP Rust di server Anda sendiri
          ├─ 9 tools jadwal/tugas/struktur (mode Usulan AI)
          ├─ AI dilarang mengakses keuangan
          └─ Folder data JSON + audit log milik Anda
```

Penting: server MCP KalaArtha saat ini berbicara lewat **stdio**, bukan
HTTP. Artinya aplikasi AI dan server MCP berjalan di komputer/server yang
sama, atau Anda masuk ke server lewat SSH lalu menjalankan client di sana.
Server ini **tidak membuka port jaringan** dan tidak boleh diekspos
langsung ke internet sebagai layanan HTTP.

## Batas yang Perlu Diketahui

- Sinkronisasi multi-perangkat tersedia lewat mode `sync-serve` pada
  binary yang sama: isi URL + token di Pengaturan aplikasi, lalu
  Sinkronkan Sekarang. Sinkron berjalan saat aplikasi aktif (bukan
  push latar belakang), dan penghapusan data belum menyebar otomatis.
- HTTP hanya untuk localhost/jaringan lokal; server di internet wajib
  HTTPS lewat reverse proxy. Aplikasi menolak HTTP publik.
- Data aplikasi Flutter/sync dan data server MCP saat ini masih terpisah;
  usulan MCP yang disetujui belum otomatis muncul di aplikasi.
- AI hanya mengusulkan jadwal, tugas, pembagian tim, dan struktur.
  Manusia menyetujui. AI tidak dapat mengakses keuangan atau password.

## Pilihan 1 — Build dan Jalankan Langsung di Linux Server

Prasyarat: Git dan Rust dari [rustup.rs](https://rustup.rs).

```bash
git clone <url-fork-atau-repository-anda>
cd kalaartha/mcp-server
cargo build --release --locked
cargo test
./target/release/kalaartha-mcp --help
```

Siapkan folder data khusus dan identitas pemanggil. Token di bawah hanya
contoh bentuk; buat token acak panjang Anda sendiri dan jangan commit
token asli ke GitHub.

```bash
mkdir -p "$HOME/kalaartha-data"
chmod 700 "$HOME/kalaartha-data"

export KALAARTHA_MCP_DATA_DIR="$HOME/kalaartha-data"
export KALAARTHA_CALLER_ID="id-anggota-anda"
export KALAARTHA_CALLER_NAME="Nama Profil Anda"
export KALAARTHA_CALLER_ROLE="koordinator"
export KALAARTHA_MCP_TOKEN="token-acak-panjang-milik-anda"
export KALAARTHA_MCP_TOKEN_HASH="$(printf %s "$KALAARTHA_MCP_TOKEN" | sha256sum | cut -d' ' -f1)"
./target/release/kalaartha-mcp status
```

Nilai `KALAARTHA_CALLER_ROLE` yang dikenal: `ketua`, `wakil_ketua`,
`sekretaris`, `bendahara`, `koordinator`, `anggota`.

Untuk pemakaian harian, variabel yang sama dipasang pada konfigurasi MCP
client Anda. Contoh format `mcpServers` ada di [MCP.md](MCP.md). Setiap
pengguna harus memakai ID, jabatan, dan tokennya sendiri.

## Pilihan 2 — Docker

Di folder `mcp-server/` sudah tersedia `Dockerfile` dan
`docker-compose.yml`. Buat berkas `.env` lokal di folder yang sama
(jangan commit berkas ini):

```dotenv
KALAARTHA_CALLER_ID=id-anggota-anda
KALAARTHA_CALLER_NAME=Nama Profil Anda
KALAARTHA_CALLER_ROLE=koordinator
KALAARTHA_MCP_TOKEN=token-acak-panjang-milik-anda
KALAARTHA_MCP_TOKEN_HASH=sha256-hex-dari-token-anda
```

Hitung hash token:

```bash
printf %s 'token-acak-panjang-milik-anda' | sha256sum
```

Build dan jalankan sebagai proses stdio interaktif:

```bash
cd mcp-server
docker compose build
docker compose run --rm kalaartha-mcp status
docker compose run --rm -T kalaartha-mcp serve
```

Data tersimpan pada Docker volume `kalaartha-data` yang dipasang ke
`/data`. Container berjalan sebagai pengguna non-root, filesystem
read-only selain volume data, dan tanpa capability Linux tambahan.

Perintah manusia lain dapat dijalankan lewat container yang sama, misalnya:

```bash
docker compose run --rm kalaartha-mcp proposals
docker compose run --rm kalaartha-mcp approve \
  --proposal ID_USULAN --approver ID_KETUA_ATAU_KOORDINATOR
```

Password keuangan hanya dimasukkan manusia lewat terminal/aplikasi. AI
tidak mempunyai tool password dan tidak dapat mengakses keuangan.

## Pilihan 3 — systemd di Linux Server

Karena MCP memakai stdio, systemd cocok untuk menjalankan perintah
manusia terjadwal atau membungkus proses di server yang juga menjalankan
MCP client. Contoh unit berikut menjalankan server sebagai pengguna khusus
`kalaartha`; sesuaikan path binary, folder data, dan berkas environment.

Buat pengguna dan folder:

```bash
sudo useradd --system --home /var/lib/kalaartha --create-home kalaartha
sudo mkdir -p /var/lib/kalaartha/data /etc/kalaartha
sudo chown -R kalaartha:kalaartha /var/lib/kalaartha
sudo chmod 700 /var/lib/kalaartha/data
```

Pasang binary hasil build:

```bash
sudo install -m 0755 target/release/kalaartha-mcp /usr/local/bin/kalaartha-mcp
```

Buat `/etc/kalaartha/mcp.env` dengan izin `600`:

```dotenv
KALAARTHA_MCP_DATA_DIR=/var/lib/kalaartha/data
KALAARTHA_CALLER_ID=id-anggota-anda
KALAARTHA_CALLER_NAME=Nama Profil Anda
KALAARTHA_CALLER_ROLE=koordinator
KALAARTHA_MCP_TOKEN=token-acak-panjang-milik-anda
KALAARTHA_MCP_TOKEN_HASH=sha256-hex-dari-token-anda
```

```bash
sudo chown root:kalaartha /etc/kalaartha/mcp.env
sudo chmod 640 /etc/kalaartha/mcp.env
```

Contoh `/etc/systemd/system/kalaartha-mcp.service`:

```ini
[Unit]
Description=Server MCP KalaArtha (stdio)
After=network.target

[Service]
Type=simple
User=kalaartha
Group=kalaartha
EnvironmentFile=/etc/kalaartha/mcp.env
ExecStart=/usr/local/bin/kalaartha-mcp serve
WorkingDirectory=/var/lib/kalaartha
Restart=on-failure
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=/var/lib/kalaartha/data

[Install]
WantedBy=multi-user.target
```

Aktifkan:

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now kalaartha-mcp
sudo systemctl status kalaartha-mcp
journalctl -u kalaartha-mcp -n 50 --no-pager
```

Catatan jujur: unit di atas menjaga proses server tetap hidup di server
Anda, tetapi MCP client tetap harus dapat berbicara lewat stdin/stdout
proses tersebut. Untuk pemakaian interaktif, pola yang paling sederhana
adalah MCP client menjalankan binary/container secara langsung, atau Anda
masuk lewat SSH dan menjalankan client di server yang sama.

## Keamanan Server

- **Token per pengguna wajib** bila server dipakai bersama/di-host:
  pasang `KALAARTHA_MCP_TOKEN` dan `KALAARTHA_MCP_TOKEN_HASH`. Token
  tidak diterima lewat argumen tool AI.
- **Jangan ekspos tanpa token.** Server stdio tidak membuka port; jangan
  membungkusnya menjadi layanan jaringan publik tanpa autentikasi,
  firewall, dan HTTPS/reverse proxy yang Anda kelola sendiri.
- Batasi SSH hanya untuk orang yang berhak, gunakan kunci SSH, dan
  perbarui sistem operasi server secara berkala.
- Folder data berisi data grup, audit log, dan hash password keuangan.
  Batasi izin folder (`700`) dan jangan bagikan isinya.
- Jangan commit `.env`, token, keystore Android, password, atau folder
  data ke GitHub.
- AI dilarang mengakses keuangan. Keuangan hanya diatur Bendahara/editor
  pilihannya di aplikasi sesudah membuka kunci password dari Ketua.

## Backup dan Pemulihan

Backup folder data server secara berkala. Contoh untuk instalasi langsung:

```bash
tar -czf "kalaartha-backup-$(date +%F).tar.gz" -C "$HOME" kalaartha-data
```

Untuk Docker volume:

```bash
docker run --rm \
  -v kalaartha-data:/data:ro \
  -v "$PWD":/backup \
  alpine tar -czf /backup/kalaartha-data-backup.tar.gz -C /data .
```

Simpan backup terenkripsi di tempat lain. Untuk memulihkan, hentikan
server, salin kembali isi folder data, periksa izin folder, lalu jalankan
`kalaartha-mcp status`.

Data aplikasi Flutter berada di perangkat masing-masing. Gunakan ekspor
Excel keuangan dan gambar/Excel struktur untuk arsip acara, serta backup
perangkat Anda sendiri untuk data aplikasi.

## Deploy Aplikasi dan APK

- APK sendiri: lihat bagian **Deploy APK Sendiri** di
  [README](../README.md), termasuk `flutter build apk --release`,
  `--split-per-abi`, lokasi hasil, dan signing Play Store.
- APK dari fork GitHub: workflow **Build KalaArtha APK** menghasilkan
  artifact **KalaArtha-APK**.
- Windows `.exe`: workflow **Build KalaArtha Windows (.exe)** menghasilkan
  artifact **KalaArtha-Windows**.
