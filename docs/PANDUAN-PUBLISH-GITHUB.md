# Panduan Publish KalaArtha ke GitHub (Step by Step)

Panduan ini untuk pemilik proyek yang ingin menerbitkan KalaArtha di
repository GitHub miliknya sendiri, mendapatkan file `.exe` Windows,
membuat Release, dan mengatur siapa saja yang menjadi *collaborator*.
Tidak perlu pengalaman Git — cara unggah manual lewat browser dijelaskan
paling dulu.

> Ringkasnya: buat repository → unggah isi zip → jalankan Actions untuk
> membuat `.exe` → buat Release → atur collaborator seperlunya.

## Sebelum Mulai

- Akun GitHub (gratis cukup). Bila belum punya, daftar di
  [github.com](https://github.com) dan aktifkan **autentikasi dua faktor
  (2FA)** di Settings → Password and authentication.
- File `kalaartha-github.zip` versi final.
- Browser di komputer (mengunggah folder lebih mudah dari komputer
  daripada dari HP).

> Ingin menguji dulu sebelum publish? Lihat bagian **Requirement** di
> [README](../README.md): Flutter SDK stable (Dart termasuk), Git, Rust
> via rustup, Android SDK + JDK 17 untuk APK, dan Visual Studio 2022
> (Desktop development with C++) hanya untuk build Windows lokal.
> Cek dengan `flutter doctor`, `flutter pub get`, `flutter test`, dan
> `cargo test` di folder `mcp-server`.

## Langkah 1 — Buat Repository Baru

1. Masuk ke GitHub, klik tombol **+** di kanan atas → **New repository**.
2. **Repository name**: misalnya `kalaartha`.
3. **Description**: misalnya
   `Aplikasi panitia lokal: grup & kode invite, jadwal koordinator, keuangan bendahara, AI via MCP Rust`.
4. Pilih **Public** bila ingin semua orang dapat melihat dan mengunduh,
   atau **Private** bila hanya untuk tim Anda.
5. **Jangan** centang "Add a README file", "Add .gitignore", atau
   "Choose a license" — proyek ini sudah membawanya sendiri. Repository
   yang benar-benar kosong membuat unggahan pertama lebih mudah.
6. Klik **Create repository**.

## Langkah 2 — Ekstrak Zip

1. Ekstrak `kalaartha-github.zip`. Di dalamnya ada satu folder bernama
   `kalaartha`.
2. Buka folder `kalaartha` itu. Yang akan diunggah adalah **seluruh isi
   folder ini** (berkas `README.md`, folder `lib`, `mcp-server`, `docs`,
   `android`, dan seterusnya), **bukan** file zip-nya dan bukan folder
   pembungkusnya.
3. Perhatikan folder tersembunyi **`.github`** — folder ini berisi
   workflow pembuat `.exe` dan **wajib ikut terunggah**. Bila folder itu
   tidak terlihat, aktifkan "tampilkan berkas tersembunyi" di pengelola
   berkas Anda:
   - Windows File Explorer: tab **View** → centang **Hidden items**.
   - macOS Finder: tekan **Cmd + Shift + .** (titik).
   - Linux: tekan **Ctrl + H**.

> **Peringatan keamanan:** jangan pernah mengunggah berkas `.env`, token,
> password, API key, token server, atau keystore Android. Proyek ini tidak
> memuat rahasia apa pun; `.env.example` hanya berisi nama variabel tanpa
> nilai asli dan aman diunggah.

## Langkah 3 — Unggah Manual Lewat Browser

1. Di halaman repository baru Anda, klik tautan
   **uploading an existing file** (atau **Add file → Upload files**).
2. Seret (*drag and drop*) **semua isi** folder `kalaartha` ke area
   unggahan — termasuk folder `.github`. Anda dapat menyeret banyak
   berkas dan folder sekaligus.
3. Tunggu sampai semua berkas selesai diproses. Periksa daftar berkas:
   pastikan ada `README.md`, `lib/`, `mcp-server/`, `docs/`,
   `android/`, `.github/workflows/build-windows.yml`, dan
   `.github/workflows/build-apk.yml`.
   Bila `.github` tidak ikut, ulangi unggahan khusus folder itu.
4. Di kotak **Commit changes**, tulis pesan misalnya
   `Rilis awal KalaArtha`.
5. Klik **Commit changes**.

Selesai — halaman utama repository sekarang menampilkan README KalaArtha
beserta screenshotnya.

### Alternatif: unggah dengan Git (bila sudah terbiasa)

```bash
cd kalaartha
git init
git add .
git commit -m "Rilis awal KalaArtha"
git branch -M main
git remote add origin https://github.com/USERNAME/kalaartha.git
git push -u origin main
```

Ganti `USERNAME` dengan nama pengguna GitHub Anda. Cara ini lebih nyaman
untuk pembaruan berikutnya: cukup `git add .`, `git commit`, `git push`.

## Langkah 4 — Buat File .exe Windows dengan GitHub Actions

Anda tidak perlu memasang Flutter atau Visual Studio; GitHub yang
mem-build untuk Anda.

1. Di repository, buka tab **Actions**.
2. Bila muncul tombol **I understand my workflows, enable them**, klik
   tombol itu (hanya sekali, pada repository baru).
3. Di daftar workflow sebelah kiri, pilih
   **Build KalaArtha Windows (.exe)**.
4. Klik tombol **Run workflow** di kanan → **Run workflow** lagi untuk
   mengonfirmasi.
5. Tunggu proses selesai (beberapa menit). Tanda centang hijau berarti
   berhasil. Workflow ini juga menjalankan analisis kode, pengujian
   Flutter, dan pengujian Rust (`cargo test`) secara otomatis.
6. Klik proses yang selesai, gulir ke bagian **Artifacts**, lalu unduh
   **KalaArtha-Windows**.
7. Ekstrak hasil unduhan. Di dalamnya ada `kalaartha.exe` beserta DLL dan
   folder `data`. **Seluruh folder itu harus tetap bersama** — jangan
   memindahkan `.exe`-nya sendirian. Buat pintasan (*shortcut*) ke
   `kalaartha.exe` bila ingin membukanya dari Desktop.

Catatan: artifact tersimpan 30 hari. Untuk unduhan permanen bagi
pengguna, buat Release (langkah berikutnya). Windows mungkin menampilkan
peringatan SmartScreen karena aplikasi belum ditandatangani digital
(*code signing*); klik **More info → Run anyway** bila Anda yakin file
itu berasal dari repository Anda sendiri.

## Langkah 4B — Buat APK Android dari Fork Anda

1. Di tab **Actions**, pilih **Build KalaArtha APK**.
2. Klik **Run workflow** dan tunggu tanda centang hijau.
3. Unduh artifact **KalaArtha-APK**, ekstrak, lalu salin APK ke HP.
4. Untuk build sendiri di komputer: pasang Android SDK + JDK 17, lalu
   jalankan `flutter build apk --release` atau
   `flutter build apk --release --split-per-abi`. Hasil berada di
   `build/app/outputs/flutter-apk/`.
5. APK workflow memakai debug signing untuk pengujian. Untuk Play Store,
   buat keystore Anda sendiri dan `android/key.properties` lokal; jangan
   commit keystore/password ke GitHub.

## Langkah 5 — Buat Release

Release membuat versi resmi yang dapat diunduh siapa pun dari halaman
repository.

1. Siapkan zip hasil build: kompres folder Release dari langkah 4
   (berisi `kalaartha.exe`, DLL, dan folder `data`) menjadi misalnya
   `KalaArtha-Windows-v1.0.0.zip`.
2. Di repository, klik **Releases** (di sisi kanan halaman utama) →
   **Create a new release** (atau **Draft a new release**).
3. **Choose a tag**: ketik `v1.0.0`, lalu pilih
   **Create new tag: v1.0.0 on publish**.
4. **Release title**: misalnya `KalaArtha v1.0.0`.
5. **Describe this release**: tulis ringkasan fitur, misalnya grup
   panitia dengan kode invite, keuangan Bendahara berpassword, dan AI
   lewat MCP Rust. Cantumkan juga cara menjalankan: ekstrak zip, lalu
   jalankan `kalaartha.exe`.
6. Seret zip Windows dan/atau APK hasil build ke area
   **Attach binaries by dropping them here**.
7. Klik **Publish release**.

Pengguna sekarang dapat mengunduh KalaArtha dari halaman Releases
repository Anda.

## Langkah 6 — Lengkapi Profil Repository

Agar repository mudah ditemukan dan terlihat meyakinkan:

1. Di halaman utama repository, klik ikon roda gigi di samping **About**.
2. Isi **Description** singkat dan **Website** bila ada.
3. Tambahkan **Topics**, misalnya: `flutter`, `dart`, `rust`, `mcp`,
   `panitia`, `keuangan`, `jadwal`, `desktop-app`, `indonesia`.
4. Simpan dengan **Save changes**.

## Collaborator: Siapa Saja yang Perlu?

*Collaborator* adalah orang yang diberi akses mengelola repository
GitHub. Ini **berbeda** dari anggota grup panitia di dalam aplikasi.

**Anggota panitia biasa tidak perlu menjadi collaborator GitHub.**
Mereka cukup memasang aplikasi dan bergabung ke grup memakai **kode
invite** `KALA-XXXXXX`. Memberi akses repository kepada orang yang hanya
memakai aplikasi adalah risiko keamanan yang tidak perlu.

Yang layak menjadi collaborator hanyalah orang yang ikut mengembangkan
kode:

| Orang | Peran GitHub yang disarankan |
|---|---|
| Pemilik repository / Ketua proyek | **Admin** (pemilik) |
| Bendahara & Koordinator yang ikut mengembangkan kode | **Write** |
| Pengembang lain yang dipercaya penuh | **Maintain** |
| Peninjau yang hanya membaca dan memberi masukan | **Read** atau **Triage** |
| Anggota panitia yang hanya memakai aplikasi | **Tidak perlu collaborator** — join grup dengan kode invite |

### Cara menambah collaborator

1. Buka repository → **Settings** → **Collaborators**
   (pada repository milik organisasi: **Settings → Collaborators and teams**).
2. Klik **Add people**.
3. Ketik username GitHub atau alamat email orang tersebut, pilih orangnya.
4. Pilih peran aksesnya, lalu klik **Add ... to this repository**.
5. Orang tersebut menerima undangan lewat email/GitHub dan harus
   menerimanya sebelum akses berlaku.

Untuk mencabut akses: halaman yang sama → ikon tempat sampah di samping
nama collaborator → konfirmasi.

### Perbedaan peran GitHub

| Peran | Kemampuan |
|---|---|
| **Read** | Melihat dan mengunduh kode, membuka issue. Cocok untuk peninjau. |
| **Triage** | Read + mengelola issue dan pull request (label, tutup, dsb.) tanpa mengubah kode. |
| **Write** | Mengubah kode (push), membuat branch dan Release. Untuk pengembang aktif. |
| **Maintain** | Write + mengatur sebagian pengaturan repository, tanpa akses sensitif/destruktif. |
| **Admin** | Akses penuh, termasuk menghapus repository dan mengatur collaborator. Hanya pemilik. |

Catatan: pada repository pribadi milik akun perorangan, pilihan peran
dapat lebih terbatas; peran berjenjang penuh tersedia pada repository
milik organisasi.

## Keamanan Repository

- Aktifkan **2FA** untuk akun Anda dan minta collaborator melakukan hal
  yang sama.
- **Jangan pernah membagikan token** GitHub, password, API key AI, token
  Telegram, webhook Discord, token MCP, atau keystore Android — termasuk
  lewat chat. Siapa pun yang memegangnya dapat bertindak atas nama Anda.
- Beri akses **Write** hanya kepada orang yang benar-benar mengembangkan
  kode, dan cabut akses orang yang sudah tidak terlibat.
- Opsional tetapi dianjurkan: aktifkan **branch protection** untuk branch
  `main` (Settings → Branches → Add branch protection rule) agar
  perubahan harus lewat pull request dan lulus pengujian Actions sebelum
  digabungkan.
- Bila rahasia terlanjur terunggah, anggap rahasia itu sudah bocor:
  segera ganti/cabut rahasia tersebut di layanan asalnya, bukan hanya
  menghapus berkasnya dari GitHub.

## Pembaruan Berikutnya

Setiap kali ada versi baru:

1. Unggah perubahan (manual lewat **Add file → Upload files**, atau
   `git push`).
2. Actions berjalan otomatis pada perubahan kode aplikasi; atau jalankan
   manual lewat **Run workflow**.
3. Unduh artifact baru, lalu buat Release baru dengan tag versi berikutnya,
   misalnya `v1.1.0`.

Selamat — KalaArtha Anda sudah terbit dan siap dipakai panitia.
