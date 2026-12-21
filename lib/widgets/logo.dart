import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kalaartha/design_tokens.dart';

/// Logo KalaArtha: lingkaran jam/koin terbuka + huruf K.
///
/// Konsep minimal satu goresan tebal agar terbaca sampai ukuran kecil:
/// - lingkaran = kala (waktu/jam) sekaligus koin (artha),
/// - huruf K di tengah, lengannya menyerupai jarum jam,
/// - titik amber pada celah lingkaran = koin/nilai,
/// - ubin gradasi trust blue #2563EB -> teal #0D9488 (token desain).
///
/// Digambar vektor dengan [CustomPainter] sehingga tajam di semua
/// ukuran dan kontras di tema terang maupun gelap. Berkas PNG yang
/// sama tersedia di `assets/logo.png` (lihat `tool/generate_logo.py`).
class KalaArthaLogo extends StatelessWidget {
  const KalaArthaLogo({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Logo KalaArtha',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _LogoPainter()),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    final Rect rect = Rect.fromLTWH(
      (size.width - s) / 2,
      (size.height - s) / 2,
      s,
      s,
    );
    Offset p(double x, double y) => Offset(rect.left + x * s, rect.top + y * s);

    // Ubin gradasi diagonal.
    final RRect tile = RRect.fromRectAndRadius(
      rect,
      Radius.circular(0.24 * s),
    );
    canvas.drawRRect(
      tile,
      Paint()
        ..shader = const LinearGradient(
          colors: <Color>[AppColors.primary, AppColors.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect),
    );

    final double stroke = 0.088 * s;
    final Paint white = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Lingkaran jam/koin dengan celah di kanan atas.
    final Rect ring = Rect.fromCircle(center: p(0.5, 0.5), radius: 0.305 * s);
    canvas.drawArc(
      ring,
      -48 * math.pi / 180,
      298 * math.pi / 180,
      false,
      white,
    );

    // Huruf K: batang tegak + dua lengan jarum jam.
    final Path k = Path()
      ..moveTo(p(0.415, 0.335).dx, p(0.415, 0.335).dy)
      ..lineTo(p(0.415, 0.665).dx, p(0.415, 0.665).dy)
      ..moveTo(p(0.615, 0.345).dx, p(0.615, 0.345).dy)
      ..lineTo(p(0.435, 0.495).dx, p(0.435, 0.495).dy)
      ..lineTo(p(0.630, 0.670).dx, p(0.630, 0.670).dy);
    canvas.drawPath(k, white);

    // Titik koin amber pada celah lingkaran.
    final double angle = -48 * math.pi / 180;
    final Offset coin = Offset(
      p(0.5, 0.5).dx + 0.305 * s * math.cos(angle),
      p(0.5, 0.5).dy + 0.305 * s * math.sin(angle),
    );
    canvas.drawCircle(
      coin,
      0.058 * s,
      Paint()..color = const Color(0xFFFBBF24),
    );
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}
