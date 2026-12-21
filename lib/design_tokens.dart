import 'package:flutter/material.dart';

/// Token desain KalaArtha.
///
/// Arah visual mengikuti panduan skill UI/UX Pro Max
/// (github.com/nextlevelbuilder/ui-ux-pro-max-skill) untuk produk
/// SaaS/finance/productivity dashboard:
/// - Gaya: Minimalism & Swiss Style + Flat Design, financial dashboard.
/// - Palet: trust blue (#2563EB) di atas latar terang #F8FAFC dengan
///   teks #1E293B; mode gelap navy #0F172A dengan kartu #192134.
/// - Tipografi: Plus Jakarta Sans (pasangan "Friendly SaaS" /
///   "Enterprise SaaS"), jatuh ke font sistem bila tidak tersedia.
/// - Aksesibilitas: teks normal kontras >= 4.5:1, target interaksi
///   >= 44-48px, fokus keyboard terlihat, ikon vektor (bukan emoji),
///   dan animasi menghormati pengaturan reduced-motion sistem.
abstract final class AppColors {
  // Palet terang (SaaS/finance).
  static const Color primary = Color(0xFF2563EB);
  static const Color secondary = Color(0xFF0D9488);
  static const Color accent = Color(0xFFEA580C);
  static const Color background = Color(0xFFF8FAFC);
  static const Color foreground = Color(0xFF1E293B);
  static const Color muted = Color(0xFFE9EFF8);
  static const Color mutedForeground = Color(0xFF475569);
  static const Color border = Color(0xFFE2E8F0);
  static const Color outline = Color(0xFF94A3B8);
  static const Color destructive = Color(0xFFDC2626);
  static const Color success = Color(0xFF15803D);
  static const Color warning = Color(0xFFB45309);

  // Palet gelap (navy, bukan hitam pekat).
  static const Color darkBackground = Color(0xFF0F172A);
  static const Color darkCard = Color(0xFF192134);
  static const Color darkForeground = Color(0xFFF8FAFC);
  static const Color darkMuted = Color(0xFF1E293B);
  static const Color darkMutedForeground = Color(0xFFB8C4D6);
  static const Color darkBorder = Color(0xFF2A364D);
  static const Color darkOutline = Color(0xFF64748B);
  static const Color darkDestructive = Color(0xFFF87171);

  /// Palet grafik kategorikal: berbeda rona DAN kecerahan agar tidak
  /// hanya mengandalkan warna; selalu disertai label/legenda teks.
  static const List<Color> chartPalette = <Color>[
    Color(0xFF2563EB), // biru
    Color(0xFF0D9488), // teal
    Color(0xFFEA580C), // oranye
    Color(0xFF7C3AED), // ungu
    Color(0xFFDB2777), // pink
    Color(0xFF65A30D), // hijau lime gelap
    Color(0xFF0891B2), // cyan gelap
    Color(0xFFB45309), // amber gelap
  ];
}

/// Ritme spasi 4/8dp.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double page = 32;
}

/// Radius sudut yang konsisten.
abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
}

/// Durasi gerak bersama: micro-interaction cepat, transisi halaman
/// 200-300ms, animasi data lebih panjang tetapi tidak menghalangi.
abstract final class AppMotion {
  static const int microMs = 160;
  static const int standardMs = 240;
  static const int pageMs = 280;
  static const int dataMs = 800;
}

/// Menghormati reduced-motion: bila sistem meminta animasi dikurangi,
/// durasi menjadi nol sehingga perubahan keadaan tetap jelas tanpa gerak.
Duration motionDuration(BuildContext context, int milliseconds) {
  return MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: milliseconds);
}

bool reducedMotion(BuildContext context) {
  return MediaQuery.disableAnimationsOf(context);
}
