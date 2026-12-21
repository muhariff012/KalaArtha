# Berkontribusi ke KalaArtha

Terima kasih sudah mau membantu. KalaArtha adalah aplikasi panitia
open-source (MIT) yang di-deploy sendiri oleh tiap pengguna di
perangkat/server mereka — tidak ada layanan pihak ketiga wajib.

## Cara berkontribusi

1. **Star ⭐ dan fork** repository ini.
2. **Laporkan bug / usulkan fitur** lewat tab **Issues**: tulis langkah
   reproduksi, hasil yang diharapkan, hasil sebenarnya, dan screenshot
   bila bisa.
3. **Diskusi** ide lewat tab **Discussions** bila diaktifkan pemilik repo.
4. **Kirim kode**:
   - Fork repository, lalu clone fork Anda.
   - Buat branch baru, misalnya `fix/jadwal-bentrok` atau `fitur/ekspor-baru`.
   - Lakukan perubahan kecil dan fokus pada satu hal.
   - Jalankan test (lihat di bawah) sampai lulus.
   - Push branch ke fork Anda, lalu buka **Pull Request** ke branch `main`
     repository ini dan jelaskan perubahan Anda.

## Menjalankan test

Requirement netral: Flutter SDK, Git, Rust (via rustup), Android SDK + JDK 17
untuk APK, Visual Studio C++ hanya untuk build `.exe` lokal.

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
cd mcp-server && cargo test
```

## Aturan penting

- **Jangan commit rahasia**: token MCP, password keuangan, file `.env` asli,
  keystore Android (`.jks`/`.keystore`), dan `android/key.properties`
  tidak boleh masuk repository. Gunakan `.env.example` untuk contoh nama
  variabel tanpa nilai asli.
- **AI tidak boleh menyentuh keuangan.** Jangan menambah tool MCP atau fitur
  AI untuk transaksi, anggaran, pengajuan dana, atau password keuangan.
- **Password keuangan hanya untuk Bendahara** dan editor yang dipilih
  Bendahara. Ketua tidak otomatis punya akses edit keuangan.
- **Usulan AI menunggu persetujuan manusia** (Ketua/Koordinator) sebelum
  menjadi jadwal/tugas resmi. AI tidak boleh menyetujui usulannya sendiri.
- Foto anggota hanya dari profil akun masing-masing.
- Jangan mengklaim fitur yang belum ada di README/dokumentasi — tulis batas
  jujurnya (misalnya sinkronisasi multi-perangkat real-time belum ada).

## Collaborator GitHub

Collaborator hanya untuk orang yang mengembangkan **kode**, bukan untuk
memakai aplikasi. Anggota panitia biasa cukup join grup di aplikasi dengan
kode undangan `KALA-XXXXXX`.

| Peran | Akses yang disarankan |
|---|---|
| Pemilik proyek | Admin |
| Pengembang inti | Write / Maintain |
| Peninjau / dokumentasi | Read / Triage |

Pemilik repo menambah collaborator lewat **Settings → Collaborators →
Add people**, lalu orang tersebut menerima undangannya.

## Biaya

Memakai dan mengembangkan KalaArtha gratis (MIT). GitHub repository publik
dan Actions untuk build `.exe`/APK gratis dalam batas wajar GitHub.
Deploy di komputer/server sendiri gratis selain listrik + internet;
biaya hanya muncul bila Anda menyewa VPS/domain atau publish resmi ke
Google Play Store (biaya pendaftaran developer sekali bayar). Rincian
kisaran perkiraannya ada di bagian **Biaya** pada [README.md](README.md).
