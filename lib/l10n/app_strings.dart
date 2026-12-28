import 'package:flutter/material.dart';

/// Bahasa antarmuka yang dapat dipilih di Pengaturan.
enum AppLanguage {
  indonesian('id', 'Bahasa Indonesia'),
  english('en', 'English');

  const AppLanguage(this.code, this.label);

  final String code;
  final String label;

  Locale get locale => Locale(code);

  static AppLanguage fromCode(String? code) {
    return values.firstWhere(
      (AppLanguage language) => language.code == code,
      orElse: () => AppLanguage.indonesian,
    );
  }
}

/// Teks antarmuka dwibahasa.
///
/// Data yang dimasukkan pengguna (nama acara, uraian transaksi,
/// keterangan LPJ, dan sebagainya) tidak diterjemahkan otomatis.
/// Teks domain yang panjang tetap dapat memakai Bahasa Indonesia
/// sampai diterjemahkan satu per satu; navigasi, Pengaturan,
/// indikator server, dan LPJ Keuangan mengikuti pilihan bahasa.
class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;

  bool get isEnglish => language == AppLanguage.english;

  String t(String indonesian, String english) =>
      isEnglish ? english : indonesian;

  List<String> get destinations => isEnglish
      ? const <String>[
          'Home',
          'Schedule',
          'Tasks',
          'Finance',
          'Teams & Methods',
          'Committee',
          'Discussion',
          'AI Proposals',
          'Notifications',
          'Settings',
          'Profile',
          'Help',
        ]
      : const <String>[
          'Beranda',
          'Jadwal',
          'Tugas',
          'Keuangan',
          'Tim & Metode',
          'Panitia',
          'Diskusi',
          'Usulan AI',
          'Notifikasi',
          'Pengaturan',
          'Profil',
          'Bantuan',
        ];

  String get more => t('Lainnya', 'More');
  String get moreMenu => t('Menu Lainnya', 'More Menu');
  String get moreMenuSubtitle => t(
        'Semua fitur KalaArtha, ketuk untuk membuka.',
        'All KalaArtha features. Tap to open.',
      );
  String get lightMode => t('Mode Terang', 'Light Mode');
  String get darkMode => t('Mode Gelap', 'Dark Mode');
  String get logout => t('Keluar', 'Log Out');
  String get notifications => t('Notifikasi', 'Notifications');
  String get discussion => t('Diskusi', 'Discussion');
  String get profile => t('Profil', 'Profile');
  String get settings => t('Pengaturan', 'Settings');
  String get languageLabel => t('Bahasa aplikasi', 'App language');
  String get languageHelp => t(
        'Pilih Bahasa Indonesia atau English. Pilihan tersimpan di '
            'perangkat ini dan langsung diterapkan.',
        'Choose Bahasa Indonesia or English. Your choice is saved on '
            'this device and applied immediately.',
      );
}
