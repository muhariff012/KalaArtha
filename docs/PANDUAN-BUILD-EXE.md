# Panduan Membuat KalaArtha Menjadi File .exe (Windows)

Panduan langkah demi langkah untuk pemula: mengubah kode sumber KalaArtha
(Flutter/Dart) menjadi aplikasi Windows `kalaartha.exe` yang bisa dijalankan
dan dibagikan. Semua perintah dijalankan di **PowerShell** atau **Command
Prompt** Windows, kecuali disebutkan lain.

> Catatan penting: aplikasi Flutter Windows **bukan** satu file .exe tunggal.
> Hasil build adalah satu folder berisi `kalaartha.exe` + file `.dll` +
> folder `data\`. Ketiganya harus selalu bersama — jangan membagikan
> `kalaartha.exe` sendirian.

## Cara Tercepat: Build Otomatis di GitHub (Tanpa Pasang Apa Pun)

Kalau proyek ini sudah diunggah ke GitHub, Anda **tidak perlu** memasang
Flutter SDK maupun Visual Studio. Repo ini menyertakan workflow
`.github/workflows/build-windows.yml` yang membangun aplikasi di mesin
Windows milik GitHub:

1. Buka repo KalaArtha di GitHub, lalu klik tab **Actions**.
2. Di daftar kiri, pilih **Build KalaArtha Windows (.exe)**.
3. Klik tombol **Run workflow** → **Run workflow** (branch `main`).
4. Tunggu beberapa menit sampai tanda centang hijau muncul. Workflow ini
   sekaligus menjalankan `flutter analyze` dan `flutter test` sebagai
   pemeriksaan terpisah.
5. Klik hasil run tersebut, gulir ke bagian **Artifacts**. Ada dua pilihan:
   - **KalaArtha-Setup** — satu file installer `KalaArtha-Setup.exe`.
     Inilah yang dibagikan ke pengguna: klik, install (per-user, tanpa hak
     admin), selesai. Ada shortcut Desktop/Start Menu dan uninstaller.
     Lampirkan file ini ke GitHub Release.
   - **KalaArtha-Windows** — folder Release lengkap dalam bentuk zip untuk
     yang mau tanpa install: ekstrak, lalu jalankan `kalaartha.exe` di
     dalamnya (jangan pisahkan dari DLL dan folder `data\`).

   Bila repo Anda belum punya folder `installer/`, buat filenya manual di
   GitHub: **Add file → Create new file**, nama file
   `installer/kalaartha.iss`, salin isi skrip Inno Setup dari repo ini,
   lalu **Commit changes**. Workflow akan berjalan sendiri dan artifact
   **KalaArtha-Setup** muncul setelah centang hijau.

Catatan: artifact tersimpan 30 hari. Workflow juga berjalan otomatis setiap
ada push ke branch `main` yang mengubah kode di `lib/` atau `test/`.

Bagian selanjutnya adalah cara manual bila Anda ingin membangun sendiri di
komputer Windows Anda.

## 0. Prasyarat

Siapkan dulu perangkat lunak berikut di Windows 10/11 (64-bit):

| Perangkat | Kegunaan | Unduh |
| --- | --- | --- |
| Flutter SDK ≥ 3.22 (Dart ≥ 3.4) | Compiler aplikasi | https://docs.flutter.dev/get-started/install/windows |
| Git | Mengambil kode & dibutuhkan Flutter | https://git-scm.com/download/win |
| Visual Studio 2022 | Compiler C++ untuk Windows desktop | https://visualstudio.microsoft.com/downloads/ |

Saat memasang **Visual Studio 2022** (edisi Community gratis sudah cukup),
centang workload **"Desktop development with C++"**. Ini wajib — tanpa
workload ini build Windows akan gagal. (Editor teks saja tidak cukup untuk build, karena yang dibutuhkan
adalah compiler C++-nya.)

Aktifkan juga **Developer Mode** Windows (dibutuhkan Flutter untuk symlink
plugin): buka **Settings → Privacy & security → For developers**, lalu nyalakan
**Developer Mode**.

## 1. Periksa Instalasi Flutter

Buka PowerShell baru, lalu jalankan:

```powershell
flutter doctor
```

Pastikan baris **Visual Studio** dan **Windows** tidak menunjukkan tanda
silang (✗). Bila ada yang kurang, `flutter doctor` akan menyebutkan persis
apa yang harus dipasang. Perbaiki dulu sebelum lanjut.

Aktifkan dukungan Windows desktop (sekali saja, biasanya sudah aktif):

```powershell
flutter config --enable-windows-desktop
flutter devices
```

Perintah kedua harus menampilkan **Windows (desktop)** sebagai salah satu
perangkat.

## 2. Ambil Kode KalaArtha

```powershell
git clone <url-repo-anda> kalaartha
cd kalaartha
```

(Bila Anda menerima proyek sebagai file zip, ekstrak dulu lalu `cd` ke folder
hasil ekstraknya.)

## 3. Buat Folder Platform Windows

Repo ini belum menyertakan folder `windows/`, jadi buat sekali di awal:

```powershell
flutter create --platforms=windows --project-name kalaartha .
```

Perintah ini hanya menambah folder `windows/` (dan file pendukungnya); kode
di `lib/` tidak ditimpa. Nama proyek `kalaartha` inilah yang menentukan nama
file hasil build: **`kalaartha.exe`**.

> Bila Anda juga ingin macOS/Linux, gunakan
> `--platforms=windows,macos,linux`. Untuk .exe, `windows` saja cukup.

## 4. Unduh Dependensi

```powershell
flutter pub get
```

Dependensi aplikasi mendukung Windows desktop dan data tersimpan
lokal tanpa database server.

## 5. Periksa Kode (Analyze & Test)

```powershell
flutter analyze --no-fatal-infos
flutter test
```

Keduanya harus lulus tanpa error sebelum build rilis. Bila `flutter analyze`
menemukan masalah, perbaiki dulu — jangan build dari kode yang error.

## 6. Coba Jalankan (Opsional, Disarankan)

```powershell
flutter run -d windows
```

Jendela aplikasi KalaArtha akan terbuka. Tutup jendela atau tekan `q` di
terminal untuk berhenti. Langkah ini memastikan aplikasi jalan sebelum
dibuatkan versi rilis.

## 7. Build Versi Rilis (.exe)

Mode lokal (tanpa server):

```powershell
flutter build windows --release
```

AI generator opsional yang kompatibel OpenAI dapat dikonfigurasi lewat
`--dart-define` (lihat `.env.example`). Nilai `--dart-define` tertanam di
aplikasi, jadi jangan masukkan rahasia yang tidak boleh dibaca pengguna
aplikasi. Tanpa konfigurasi AI, generator lokal dipakai.

Tunggu sampai selesai (build pertama bisa beberapa menit). Hasilnya ada di:

```text
build\windows\x64\runner\Release\
├── kalaartha.exe        <- file aplikasi
├── flutter_windows.dll  <- runtime Flutter (wajib ikut)
├── data\                <- aset & kode aplikasi (wajib ikut)
└── (file .dll lain bila ada)
```

Jalankan untuk memastikan:

```powershell
.\build\windows\x64\runner\Release\kalaartha.exe
```

## 8. Membagikan Aplikasi

Cara paling sederhana dan aman:

1. Salin **seluruh isi** folder `Release\` ke folder baru, misalnya
   `KalaArtha\`.
2. Kompres folder itu menjadi `KalaArtha-Windows.zip`.
3. Kirim zip-nya. Penerima cukup mengekstrak lalu menjalankan
   `kalaartha.exe` dari dalam folder hasil ekstrak.

Jangan hanya mengirim `kalaartha.exe` — tanpa `.dll` dan folder `data\`
aplikasi tidak akan terbuka.

## 9. Membuat Installer Tunggal (Inno Setup)

Repo ini sudah menyertakan skrip `installer/kalaartha.iss` (Inno Setup 6):
install per-user ke `%LOCALAPPDATA%\Programs\KalaArtha` tanpa hak admin,
shortcut Desktop (opsional) + Start Menu, uninstaller, kompresi lzma2.
Workflow GitHub Actions otomatis meng-compile-nya menjadi artifact
**KalaArtha-Setup** (lihat "Cara Tercepat" di atas).

Membuatnya manual di komputer Windows sendiri:

1. Pasang Inno Setup 6 dari https://jrsoftware.org/isinfo.php
2. Build rilis dulu (langkah 7), pastikan folder
   `build\windows\x64\runner\Release\` terisi.
3. Compile skripnya:

   ```powershell
   & "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" installer\kalaartha.iss
   ```

4. Hasilnya `installer\Output\KalaArtha-Setup.exe` — bagikan file installer
   itu saja, misalnya dilampirkan ke GitHub Release.

### MSIX (format paket resmi Microsoft)

Paket MSIX cocok bila aplikasi akan didistribusikan lewat Microsoft Store
atau diinstal terkelola di perusahaan. Flutter mendukungnya lewat paket
`msix` (menambah dependensi dev) atau lewat alat MSIX Packaging Tool dari
Microsoft. Perhatikan: MSIX mewajibkan penandatanganan (signing) sertifikat.

## 10. Catatan SmartScreen & Code Signing

Karena `kalaartha.exe` dan installer `KalaArtha-Setup.exe` hasil build
sendiri **belum ditandatangani** (code signing), Windows SmartScreen
mungkin menampilkan peringatan *"Windows protected your PC"* saat pertama
kali dijalankan di komputer orang lain. Penerima bisa klik
**More info → Run anyway** bila mereka percaya sumber file-nya.

Untuk distribusi publik yang serius, pertimbangkan membeli sertifikat code
signing (OV/EV) lalu menandatangani `.exe`/installer dengan `signtool`.
Itu menghilangkan sebagian besar peringatan SmartScreen dan antivirus.

## 11. Troubleshooting

| Masalah | Penyebab & solusi |
| --- | --- |
| `flutter doctor` menandai Visual Studio ✗ | Workload **Desktop development with C++** belum terpasang. Buka Visual Studio Installer → Modify → centang workload tersebut. |
| Error soal *symlink* saat `flutter pub get`/`run` | Developer Mode Windows belum aktif (lihat langkah 0), atau jalankan terminal sebagai Administrator. |
| Aplikasi tidak terbuka / "DLL was not found" | `kalaartha.exe` dipisahkan dari `.dll` dan folder `data\`. Jalankan dari folder `Release\` yang utuh. |
| Antivirus menghapus/menandai .exe | *False positive* umum untuk aplikasi Flutter yang belum ditandatangani. Tambahkan pengecualian, atau lakukan code signing (langkah 10). |
| Build gagal setelah mengubah nama proyek | Nama .exe mengikuti `--project-name` dan `BINARY_NAME` di `windows\CMakeLists.txt`. Samakan keduanya, lalu `flutter clean` dan build ulang. |
| Hasil build terasa basi/tidak berubah | Jalankan `flutter clean`, lalu ulangi langkah 4 dan 7. |

## Ringkasan Perintah

```powershell
flutter doctor
flutter config --enable-windows-desktop
git clone <url-repo-anda> kalaartha
cd kalaartha
flutter create --platforms=windows --project-name kalaartha .
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build windows --release
# Hasil: build\windows\x64\runner\Release\kalaartha.exe (+ .dll + data\)
```
