import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerHoverEvent;
import 'package:flutter/material.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/format.dart';
import 'package:kalaartha/models.dart';

/// Diagram dan grafik interaktif KalaArtha.
///
/// Semuanya digambar dengan [CustomPainter] (tanpa paket grafik eksternal),
/// beranimasi saat tampil, dan merespons hover/klik untuk menampilkan
/// detail.

void _drawText(
  Canvas canvas,
  String text,
  Offset offset, {
  required Color color,
  double fontSize = 12,
  FontWeight fontWeight = FontWeight.w500,
  double maxWidth = 220,
  TextAlign align = TextAlign.left,
}) {
  final TextPainter painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        color: color,
        fontSize: fontSize,
        fontWeight: fontWeight,
      ),
    ),
    textDirection: TextDirection.ltr,
    textAlign: align,
    maxLines: 2,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  final double dx = align == TextAlign.center
      ? offset.dx - painter.width / 2
      : align == TextAlign.right
          ? offset.dx - painter.width
          : offset.dx;
  painter.paint(canvas, Offset(dx, offset.dy));
}

// -----------------------------------------------------------------------------
// Grafik arus kas 6 bulan (batang berkelompok, interaktif)
// -----------------------------------------------------------------------------

class CashflowChart extends StatefulWidget {
  const CashflowChart({super.key, required this.data, this.height = 260});

  final List<({DateTime month, int income, int expense})> data;
  final double height;

  @override
  State<CashflowChart> createState() => _CashflowChartState();
}

class _CashflowChartState extends State<CashflowChart> {
  int _selected = -1;

  int get _active => _selected >= 0 && _selected < widget.data.length
      ? _selected
      : widget.data.length - 1;

  void _pick(Offset local, double width) {
    if (widget.data.isEmpty) {
      return;
    }
    const double axisWidth = 68;
    final double slot = (width - axisWidth) / widget.data.length;
    final int index = ((local.dx - axisWidth) / slot).floor().clamp(
          0,
          widget.data.length - 1,
        );
    setState(() => _selected = index);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    if (widget.data.isEmpty) {
      return const SizedBox.shrink();
    }
    final ({DateTime month, int income, int expense}) active =
        widget.data[_active];
    final int net = active.income - active.expense;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 16,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            _legendDot(theme.colorScheme.primary, 'Pemasukan'),
            _legendDot(theme.colorScheme.error, 'Pengeluaran'),
            Text(
              '${namaBulanSingkat(active.month.month)} ${active.month.year}: '
              '${formatRupiahRingkas(active.income)} masuk • '
              '${formatRupiahRingkas(active.expense)} keluar • '
              'selisih ${formatRupiahRingkas(net)}',
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return MouseRegion(
              onHover: (PointerHoverEvent e) =>
                  _pick(e.localPosition, constraints.maxWidth),
              child: GestureDetector(
                onTapDown: (TapDownDetails d) =>
                    _pick(d.localPosition, constraints.maxWidth),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: motionDuration(context, 900),
                  curve: Curves.easeOutCubic,
                  builder: (
                    BuildContext context,
                    double progress,
                    Widget? child,
                  ) {
                    return CustomPaint(
                      size: Size(constraints.maxWidth, widget.height),
                      painter: _CashflowPainter(
                        data: widget.data,
                        progress: progress,
                        selected: _active,
                        incomeColor: theme.colorScheme.primary,
                        expenseColor: theme.colorScheme.error,
                        gridColor: theme.colorScheme.outlineVariant,
                        labelColor: theme.colorScheme.onSurfaceVariant,
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12.5)),
      ],
    );
  }
}

class _CashflowPainter extends CustomPainter {
  _CashflowPainter({
    required this.data,
    required this.progress,
    required this.selected,
    required this.incomeColor,
    required this.expenseColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<({DateTime month, int income, int expense})> data;
  final double progress;
  final int selected;
  final Color incomeColor;
  final Color expenseColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    const double labelHeight = 24;
    // Ruang kiri untuk label sumbu nilai (skala Rupiah).
    const double axisWidth = 68;
    final double chartHeight = size.height - labelHeight;
    final double plotWidth = size.width - axisWidth;
    int maxValue = 1;
    for (final item in data) {
      maxValue = math.max(maxValue, math.max(item.income, item.expense));
    }
    final Paint gridPaint = Paint()
      ..color = gridColor.withOpacity(0.55)
      ..strokeWidth = 1;
    for (int i = 0; i <= 4; i++) {
      final double y = chartHeight - chartHeight * i / 4;
      canvas.drawLine(
        Offset(axisWidth, y),
        Offset(size.width, y),
        gridPaint,
      );
      _drawText(
        canvas,
        formatRupiahRingkas((maxValue * i / 4).round()),
        Offset(axisWidth - 8, y - 7),
        color: labelColor,
        fontSize: 11,
        align: TextAlign.right,
        maxWidth: axisWidth - 12,
      );
    }
    final double slot = plotWidth / data.length;
    final double barWidth = math.min(26, slot * 0.26);
    for (int i = 0; i < data.length; i++) {
      final item = data[i];
      final double centerX = axisWidth + slot * i + slot / 2;
      final bool isSelected = i == selected;
      void bar(double x, int value, Color color) {
        final double h = chartHeight * (value / maxValue) * progress;
        final RRect rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(x, chartHeight - h, barWidth, h),
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        );
        canvas.drawRRect(
          rect,
          Paint()..color = color.withOpacity(isSelected ? 1 : 0.55),
        );
      }

      bar(centerX - barWidth - 3, item.income, incomeColor);
      bar(centerX + 3, item.expense, expenseColor);
      _drawText(
        canvas,
        namaBulanSingkat(item.month.month),
        Offset(centerX, chartHeight + 6),
        color: labelColor,
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
        align: TextAlign.center,
        maxWidth: slot,
      );
    }
  }

  @override
  bool shouldRepaint(_CashflowPainter old) {
    return old.progress != progress ||
        old.selected != selected ||
        old.data != data;
  }
}

// -----------------------------------------------------------------------------
// Diagram donat kategori pengeluaran (interaktif)
// -----------------------------------------------------------------------------

class DonutChart extends StatefulWidget {
  const DonutChart({super.key, required this.data, this.size = 230});

  final List<({String category, int total})> data;
  final double size;

  static const List<Color> palette = AppColors.chartPalette;

  @override
  State<DonutChart> createState() => _DonutChartState();
}

class _DonutChartState extends State<DonutChart> {
  int _selected = 0;

  int get _total =>
      widget.data.fold<int>(0, (int sum, item) => sum + item.total);

  void _pickFromAngle(Offset local, double chartSize) {
    if (widget.data.isEmpty || _total == 0) {
      return;
    }
    final Offset center = Offset(chartSize / 2, chartSize / 2);
    double angle = math.atan2(local.dy - center.dy, local.dx - center.dx);
    angle += math.pi / 2;
    if (angle < 0) {
      angle += math.pi * 2;
    }
    double acc = 0;
    for (int i = 0; i < widget.data.length; i++) {
      acc += widget.data[i].total / _total * math.pi * 2;
      if (angle <= acc) {
        setState(() => _selected = i);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    if (widget.data.isEmpty) {
      return const Text('Belum ada pengeluaran tercatat.');
    }
    final int selected = _selected.clamp(0, widget.data.length - 1);
    final item = widget.data[selected];
    final double percent = _total == 0 ? 0 : item.total / _total * 100;
    final Widget legend = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < widget.data.length; i++)
          MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _selected = i),
            child: GestureDetector(
              onTap: () => setState(() => _selected = i),
              child: AnimatedContainer(
                duration: motionDuration(context, 160),
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: i == selected
                      ? DonutChart.palette[i % DonutChart.palette.length]
                          .withOpacity(0.13)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color:
                            DonutChart.palette[i % DonutChart.palette.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(widget.data[i].category)),
                    Text(
                      formatRupiah(widget.data[i].total),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool stacked = constraints.maxWidth < 560;
        final double chartSize =
            stacked ? math.min(210, constraints.maxWidth) : widget.size;
        final Widget chart = GestureDetector(
          onTapDown: (TapDownDetails d) =>
              _pickFromAngle(d.localPosition, chartSize),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: motionDuration(context, 900),
            curve: Curves.easeOutCubic,
            builder: (BuildContext context, double progress, Widget? child) {
              return CustomPaint(
                size: Size(chartSize, chartSize),
                painter: _DonutPainter(
                  data: widget.data,
                  progress: progress,
                  selected: selected,
                  centerTitle: item.category,
                  centerValue: formatRupiahRingkas(item.total),
                  centerPercent: '${percent.toStringAsFixed(1)}%',
                  textColor: theme.colorScheme.onSurface,
                  subTextColor: theme.colorScheme.onSurfaceVariant,
                ),
              );
            },
          ),
        );
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(child: chart),
              const SizedBox(height: 12),
              legend,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            chart,
            const SizedBox(width: 22),
            Expanded(child: legend),
          ],
        );
      },
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.data,
    required this.progress,
    required this.selected,
    required this.centerTitle,
    required this.centerValue,
    required this.centerPercent,
    required this.textColor,
    required this.subTextColor,
  });

  final List<({String category, int total})> data;
  final double progress;
  final int selected;
  final String centerTitle;
  final String centerValue;
  final String centerPercent;
  final Color textColor;
  final Color subTextColor;

  @override
  void paint(Canvas canvas, Size size) {
    final int total = data.fold<int>(0, (int s, item) => s + item.total);
    if (total == 0) {
      return;
    }
    final Rect rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: size.width / 2 - 24,
    );
    double start = -math.pi / 2;
    for (int i = 0; i < data.length; i++) {
      final double sweep = data[i].total / total * math.pi * 2 * progress;
      final Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = i == selected ? 40 : 30
        ..strokeCap = StrokeCap.butt
        ..color = DonutChart.palette[i % DonutChart.palette.length]
            .withOpacity(i == selected ? 1 : 0.65);
      canvas.drawArc(
          rect, start + 0.015, math.max(0, sweep - 0.03), false, paint);
      start += data[i].total / total * math.pi * 2;
    }
    final Offset center = Offset(size.width / 2, size.height / 2);
    _drawText(
      canvas,
      centerTitle,
      Offset(center.dx, center.dy - 34),
      color: subTextColor,
      fontSize: 13,
      align: TextAlign.center,
      maxWidth: size.width - 90,
    );
    _drawText(
      canvas,
      centerValue,
      Offset(center.dx, center.dy - 14),
      color: textColor,
      fontSize: 21,
      fontWeight: FontWeight.w800,
      align: TextAlign.center,
      maxWidth: size.width - 80,
    );
    _drawText(
      canvas,
      centerPercent,
      Offset(center.dx, center.dy + 14),
      color: subTextColor,
      fontSize: 13,
      fontWeight: FontWeight.w700,
      align: TextAlign.center,
      maxWidth: size.width - 90,
    );
  }

  @override
  bool shouldRepaint(_DonutPainter old) {
    return old.progress != progress ||
        old.selected != selected ||
        old.data != data;
  }
}

// -----------------------------------------------------------------------------
// Diagram Waterfall: tahapan menurun bertingkat (interaktif)
// -----------------------------------------------------------------------------

class WaterfallDiagram extends StatelessWidget {
  const WaterfallDiagram({
    super.key,
    required this.steps,
    required this.selected,
    required this.onSelect,
  });

  final List<MethodStep> steps;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            const double height = 330;
            return GestureDetector(
              onTapDown: (TapDownDetails details) {
                final int index = _hitTest(
                  details.localPosition,
                  Size(width, height),
                );
                if (index >= 0) {
                  onSelect(index);
                }
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: motionDuration(context, 1000),
                  curve: Curves.easeOutCubic,
                  builder: (
                    BuildContext context,
                    double progress,
                    Widget? child,
                  ) {
                    return CustomPaint(
                      size: Size(width, height),
                      painter: _WaterfallPainter(
                        steps: steps,
                        selected: selected,
                        progress: progress,
                        baseColor: theme.colorScheme.primary,
                        textColor: theme.colorScheme.onSurface,
                        subTextColor: theme.colorScheme.onSurfaceVariant,
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (int i = 0; i < steps.length; i++)
              ChoiceChip(
                label: Text('${i + 1}. ${steps[i].name}'),
                selected: i == selected,
                onSelected: (_) => onSelect(i),
              ),
          ],
        ),
      ],
    );
  }

  int _hitTest(Offset point, Size size) {
    final int n = steps.length;
    if (n == 0) {
      return -1;
    }
    final double blockW = size.width / (n + 0.7);
    final double blockH = 62;
    final double stepY = (size.height - blockH - 30) / math.max(1, n - 1);
    for (int i = n - 1; i >= 0; i--) {
      final Rect rect = Rect.fromLTWH(
        i * (blockW * 0.92),
        8 + i * stepY,
        blockW * 1.55,
        blockH,
      );
      if (rect.contains(point)) {
        return i;
      }
    }
    return -1;
  }
}

class _WaterfallPainter extends CustomPainter {
  _WaterfallPainter({
    required this.steps,
    required this.selected,
    required this.progress,
    required this.baseColor,
    required this.textColor,
    required this.subTextColor,
  });

  final List<MethodStep> steps;
  final int selected;
  final double progress;
  final Color baseColor;
  final Color textColor;
  final Color subTextColor;

  @override
  void paint(Canvas canvas, Size size) {
    final int n = steps.length;
    if (n == 0) {
      return;
    }
    final double blockW = size.width / (n + 0.7);
    const double blockH = 62;
    final double stepY = (size.height - blockH - 30) / math.max(1, n - 1);
    final List<Rect> rects = <Rect>[
      for (int i = 0; i < n; i++)
        Rect.fromLTWH(
          i * (blockW * 0.92),
          8 + i * stepY,
          blockW * 1.55,
          blockH,
        ),
    ];

    // Garis penghubung menurun antar-tahap (efek air terjun).
    final Paint connector = Paint()
      ..color = baseColor.withOpacity(0.55)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    for (int i = 0; i < n - 1; i++) {
      final Offset from = Offset(rects[i].left + 26, rects[i].bottom);
      final Offset to = Offset(rects[i + 1].left + 26, rects[i + 1].top);
      final Path path = Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(from.dx, to.dy - 8)
        ..lineTo(to.dx - 8, to.dy - 8);
      canvas.drawPath(path, connector);
      // Kepala panah kecil.
      final Path arrow = Path()
        ..moveTo(to.dx - 2, to.dy - 13)
        ..lineTo(to.dx + 6, to.dy - 8)
        ..lineTo(to.dx - 2, to.dy - 3)
        ..close();
      canvas.drawPath(arrow, Paint()..color = baseColor.withOpacity(0.8));
    }

    for (int i = 0; i < n; i++) {
      final double local = ((progress * n) - i).clamp(0.0, 1.0).toDouble();
      if (local <= 0) {
        continue;
      }
      final Rect rect = rects[i].shift(Offset(0, (1 - local) * -14));
      final bool isSelected = i == selected;
      final Color color = Color.lerp(
        baseColor,
        AppColors.secondary,
        n == 1 ? 0 : i / (n - 1),
      )!;
      final RRect rrect = RRect.fromRectAndRadius(
        rect,
        const Radius.circular(14),
      );
      canvas.drawRRect(
        rrect,
        Paint()..color = color.withOpacity((isSelected ? 1 : 0.78) * local),
      );
      if (isSelected) {
        canvas.drawRRect(
          rrect.inflate(2.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = color,
        );
      }
      // Lencana nomor tahap.
      canvas.drawCircle(
        Offset(rect.left + 26, rect.top + 22),
        13,
        Paint()..color = Colors.white.withOpacity(0.92 * local),
      );
      _drawText(
        canvas,
        '${i + 1}',
        Offset(rect.left + 26, rect.top + 13),
        color: color,
        fontSize: 14,
        fontWeight: FontWeight.w800,
        align: TextAlign.center,
        maxWidth: 30,
      );
      _drawText(
        canvas,
        steps[i].name,
        Offset(rect.left + 48, rect.top + 10),
        color: Colors.white.withOpacity(local),
        fontSize: 14.5,
        fontWeight: FontWeight.w800,
        maxWidth: rect.width - 58,
      );
      _drawText(
        canvas,
        'Hari ${steps[i].offsetDays + 1} • ${steps[i].durationDays} hari',
        Offset(rect.left + 48, rect.top + 34),
        color: Colors.white.withOpacity(0.85 * local),
        fontSize: 12,
        maxWidth: rect.width - 58,
      );
    }
  }

  @override
  bool shouldRepaint(_WaterfallPainter old) {
    return old.progress != progress ||
        old.selected != selected ||
        old.steps != steps;
  }
}

// -----------------------------------------------------------------------------
// Diagram jaringan CPM (interaktif)
// -----------------------------------------------------------------------------

class CpmNode {
  const CpmNode(this.id, this.name, this.duration, this.x, this.y);

  final String id;
  final String name;
  final int duration;

  /// Posisi relatif 0..1.
  final double x;
  final double y;
}

const List<CpmNode> cpmNodes = <CpmNode>[
  CpmNode('A', 'Analisis', 3, 0.07, 0.50),
  CpmNode('B', 'Desain UI', 4, 0.30, 0.18),
  CpmNode('C', 'Desain DB', 2, 0.30, 0.82),
  CpmNode('D', 'Frontend', 5, 0.55, 0.18),
  CpmNode('E', 'Backend', 6, 0.55, 0.82),
  CpmNode('F', 'Integrasi', 3, 0.78, 0.50),
  CpmNode('G', 'Rilis', 1, 0.94, 0.50),
];

/// (dari, ke, kritis)
const List<(String, String, bool)> cpmEdges = <(String, String, bool)>[
  ('A', 'B', false),
  ('A', 'C', true),
  ('B', 'D', false),
  ('C', 'E', true),
  ('D', 'F', false),
  ('E', 'F', true),
  ('F', 'G', true),
];

/// Jalur kritis A-C-E-F-G = 3+2+6+3+1 = 15 hari.
const int cpmCriticalDuration = 15;

class CpmDiagram extends StatefulWidget {
  const CpmDiagram({super.key, this.height = 320});

  final double height;

  @override
  State<CpmDiagram> createState() => _CpmDiagramState();
}

class _CpmDiagramState extends State<CpmDiagram> {
  String _selected = 'E';

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final CpmNode node = cpmNodes.firstWhere(
      (CpmNode n) => n.id == _selected,
    );
    final bool critical = cpmEdges.any(
      (e) => e.$3 && (e.$1 == node.id || e.$2 == node.id),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final Size size = Size(constraints.maxWidth, widget.height);
            return GestureDetector(
              onTapDown: (TapDownDetails details) {
                for (final CpmNode n in cpmNodes) {
                  final Offset center = Offset(
                    n.x * size.width,
                    n.y * size.height,
                  );
                  if ((details.localPosition - center).distance <= 34) {
                    setState(() => _selected = n.id);
                    break;
                  }
                }
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: motionDuration(context, 900),
                  curve: Curves.easeOutCubic,
                  builder: (
                    BuildContext context,
                    double progress,
                    Widget? child,
                  ) {
                    return CustomPaint(
                      size: size,
                      painter: _CpmPainter(
                        selected: _selected,
                        progress: progress,
                        primary: theme.colorScheme.primary,
                        criticalColor: theme.colorScheme.error,
                        surface: theme.colorScheme.surface,
                        textColor: theme.colorScheme.onSurface,
                        subTextColor: theme.colorScheme.onSurfaceVariant,
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: motionDuration(context, 250),
          child: Container(
            key: ValueKey<String>(_selected),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  critical ? Icons.warning_amber : Icons.check_circle_outline,
                  color: critical
                      ? theme.colorScheme.error
                      : theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Aktivitas ${node.id} — ${node.name} (${node.duration} '
                    'hari). ${critical ? 'Berada di jalur kritis: keterlambatan langsung menggeser tanggal rilis.' : 'Di luar jalur kritis: masih punya kelonggaran (float).'} '
                    'Jalur kritis A → C → E → F → G = '
                    '$cpmCriticalDuration hari. Klik simpul lain untuk detail.',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CpmPainter extends CustomPainter {
  _CpmPainter({
    required this.selected,
    required this.progress,
    required this.primary,
    required this.criticalColor,
    required this.surface,
    required this.textColor,
    required this.subTextColor,
  });

  final String selected;
  final double progress;
  final Color primary;
  final Color criticalColor;
  final Color surface;
  final Color textColor;
  final Color subTextColor;

  Offset _pos(CpmNode node, Size size) =>
      Offset(node.x * size.width, node.y * size.height);

  @override
  void paint(Canvas canvas, Size size) {
    final Map<String, CpmNode> byId = <String, CpmNode>{
      for (final CpmNode n in cpmNodes) n.id: n,
    };
    for (final edge in cpmEdges) {
      final Offset from = _pos(byId[edge.$1]!, size);
      final Offset to = _pos(byId[edge.$2]!, size);
      final Offset direction = (to - from) / (to - from).distance;
      final Offset start = from + direction * 30;
      final Offset end = to - direction * 34;
      final Offset animatedEnd = Offset.lerp(start, end, progress)!;
      final Paint paint = Paint()
        ..color = (edge.$3 ? criticalColor : primary).withOpacity(0.85)
        ..strokeWidth = edge.$3 ? 3.5 : 2
        ..style = PaintingStyle.stroke;
      canvas.drawLine(start, animatedEnd, paint);
      // Kepala panah.
      final double angle = math.atan2(direction.dy, direction.dx);
      for (final double spread in <double>[2.65, -2.65]) {
        canvas.drawLine(
          animatedEnd,
          animatedEnd +
              Offset(
                math.cos(angle + spread) * 11,
                math.sin(angle + spread) * 11,
              ),
          paint,
        );
      }
    }
    for (final CpmNode node in cpmNodes) {
      final Offset center = _pos(node, size);
      final bool isSelected = node.id == selected;
      final bool critical = cpmEdges.any(
        (e) => e.$3 && (e.$1 == node.id || e.$2 == node.id),
      );
      final Color ring = critical ? criticalColor : primary;
      canvas.drawCircle(
        center,
        isSelected ? 31 : 28,
        Paint()..color = surface,
      );
      canvas.drawCircle(
        center,
        isSelected ? 31 : 28,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected ? 4 : 2.5
          ..color = ring,
      );
      _drawText(
        canvas,
        node.id,
        Offset(center.dx, center.dy - 15),
        color: textColor,
        fontSize: 16,
        fontWeight: FontWeight.w800,
        align: TextAlign.center,
        maxWidth: 56,
      );
      _drawText(
        canvas,
        '${node.duration} hr',
        Offset(center.dx, center.dy + 5),
        color: subTextColor,
        fontSize: 11,
        align: TextAlign.center,
        maxWidth: 56,
      );
      _drawText(
        canvas,
        node.name,
        Offset(center.dx, center.dy + 36),
        color: subTextColor,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        align: TextAlign.center,
        maxWidth: 110,
      );
    }
  }

  @override
  bool shouldRepaint(_CpmPainter old) {
    return old.selected != selected || old.progress != progress;
  }
}

// -----------------------------------------------------------------------------
// Kalkulator PERT tiga titik + kurva distribusi
// -----------------------------------------------------------------------------

class PertCalculator extends StatefulWidget {
  const PertCalculator({super.key});

  @override
  State<PertCalculator> createState() => _PertCalculatorState();
}

class _PertCalculatorState extends State<PertCalculator> {
  double _optimistic = 4;
  double _mostLikely = 7;
  double _pessimistic = 16;

  double get _te => (_optimistic + 4 * _mostLikely + _pessimistic) / 6;
  double get _sigma => (_pessimistic - _optimistic) / 6;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool wide = constraints.maxWidth > 640;
            final Widget sliders = Column(
              children: <Widget>[
                _slider(
                  'Optimistis (O)',
                  _optimistic,
                  (double v) => setState(() {
                    _optimistic = math.min(v, _mostLikely);
                  }),
                ),
                _slider(
                  'Paling mungkin (M)',
                  _mostLikely,
                  (double v) => setState(() {
                    _mostLikely = v.clamp(_optimistic, _pessimistic).toDouble();
                  }),
                ),
                _slider(
                  'Pesimistis (P)',
                  _pessimistic,
                  (double v) => setState(() {
                    _pessimistic = math.max(v, _mostLikely);
                  }),
                ),
              ],
            );
            final Widget result = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                CustomPaint(
                  size: const Size(double.infinity, 150),
                  painter: _PertCurvePainter(
                    optimistic: _optimistic,
                    mostLikely: _mostLikely,
                    pessimistic: _pessimistic,
                    te: _te,
                    color: theme.colorScheme.primary,
                    labelColor: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    _resultChip(
                      context,
                      'TE = (O + 4M + P) / 6',
                      '${_te.toStringAsFixed(1)} hari',
                    ),
                    _resultChip(
                      context,
                      'σ = (P − O) / 6',
                      '${_sigma.toStringAsFixed(1)} hari',
                    ),
                    _resultChip(
                      context,
                      'Rentang ±1σ (≈68%)',
                      '${(_te - _sigma).toStringAsFixed(1)}–'
                          '${(_te + _sigma).toStringAsFixed(1)} hari',
                    ),
                  ],
                ),
              ],
            );
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  sliders,
                  const SizedBox(height: 16),
                  result,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: sliders),
                const SizedBox(width: 28),
                Expanded(child: result),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _slider(String label, double value, ValueChanged<double> onChanged) {
    return Row(
      children: <Widget>[
        SizedBox(width: 150, child: Text(label)),
        Expanded(
          child: Slider(
            value: value,
            min: 1,
            max: 30,
            divisions: 29,
            label: '${value.round()} hari',
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 64,
          child: Text(
            '${value.round()} hari',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _resultChip(BuildContext context, String label, String value) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withOpacity(0.09),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _PertCurvePainter extends CustomPainter {
  _PertCurvePainter({
    required this.optimistic,
    required this.mostLikely,
    required this.pessimistic,
    required this.te,
    required this.color,
    required this.labelColor,
  });

  final double optimistic;
  final double mostLikely;
  final double pessimistic;
  final double te;
  final Color color;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    const double pad = 26;
    final double width = size.width - pad * 2;
    final double height = size.height - 34;
    double xFor(double days) {
      final double t =
          (days - optimistic) / math.max(1, pessimistic - optimistic);
      return pad + t.clamp(0.0, 1.0).toDouble() * width;
    }

    // Kurva beta PERT didekati kurva lonceng miring ke arah M.
    final Path path = Path();
    final Path fill = Path();
    const int samples = 60;
    for (int i = 0; i <= samples; i++) {
      final double t = i / samples;
      final double days = optimistic + t * (pessimistic - optimistic);
      final double peakT =
          (mostLikely - optimistic) / math.max(1, pessimistic - optimistic);
      final double spread = t < peakT ? peakT : 1 - peakT;
      final double z = spread <= 0 ? 0 : (t - peakT) / (spread * 0.62);
      final double y = height - math.exp(-z * z) * (height - 14);
      final Offset point = Offset(xFor(days), y);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
        fill.moveTo(point.dx, height);
        fill.lineTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
        fill.lineTo(point.dx, point.dy);
      }
    }
    fill
      ..lineTo(xFor(pessimistic), height)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withOpacity(0.16));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    canvas.drawLine(
      Offset(pad, height),
      Offset(size.width - pad, height),
      Paint()..color = labelColor.withOpacity(0.5),
    );
    // Penanda TE.
    final double teX = xFor(te);
    canvas.drawLine(
      Offset(teX, 8),
      Offset(teX, height),
      Paint()
        ..color = color
        ..strokeWidth = 2,
    );
    _drawText(
      canvas,
      'TE ${te.toStringAsFixed(1)}',
      Offset(teX, height + 6),
      color: color,
      fontSize: 12,
      fontWeight: FontWeight.w800,
      align: TextAlign.center,
      maxWidth: 90,
    );
    _drawText(
      canvas,
      'O ${optimistic.round()}',
      Offset(xFor(optimistic), height + 6),
      color: labelColor,
      fontSize: 11.5,
      align: TextAlign.center,
      maxWidth: 60,
    );
    _drawText(
      canvas,
      'P ${pessimistic.round()}',
      Offset(xFor(pessimistic), height + 6),
      color: labelColor,
      fontSize: 11.5,
      align: TextAlign.center,
      maxWidth: 60,
    );
  }

  @override
  bool shouldRepaint(_PertCurvePainter old) {
    return old.optimistic != optimistic ||
        old.mostLikely != mostLikely ||
        old.pessimistic != pessimistic;
  }
}

// -----------------------------------------------------------------------------
// Gantt chart garis waktu (interaktif)
// -----------------------------------------------------------------------------

class GanttBar {
  const GanttBar({
    required this.label,
    required this.startOffsetDays,
    required this.durationDays,
    required this.color,
    this.detail = '',
  });

  final String label;
  final int startOffsetDays;
  final int durationDays;
  final Color color;
  final String detail;
}

class GanttChart extends StatefulWidget {
  const GanttChart({
    super.key,
    required this.bars,
    this.totalDays = 30,
    this.todayOffset = 0,
    this.startDate,
  });

  final List<GanttBar> bars;
  final int totalDays;

  /// Tanggal hari pertama garis waktu; bila diisi skala menampilkan
  /// tanggal nyata (mis. "21 Des") bukan hanya "Hari 1".
  final DateTime? startDate;

  /// Posisi garis "hari ini" dalam hari dari awal garis waktu.
  final int todayOffset;

  @override
  State<GanttChart> createState() => _GanttChartState();
}

class _GanttChartState extends State<GanttChart> {
  int _selected = -1;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    if (widget.bars.isEmpty) {
      return const Text('Belum ada batang garis waktu.');
    }
    final bool phone = MediaQuery.sizeOf(context).width < 600;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Skala hari.
        Row(
          children: <Widget>[
            if (!phone) const SizedBox(width: 232),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  for (int d = 0; d <= widget.totalDays; d += phone ? 10 : 5)
                    Flexible(
                      child: Text(
                        widget.startDate == null
                            ? 'Hari ${d + 1}'
                            : formatTanggalSingkat(
                                widget.startDate!.add(Duration(days: d)),
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (int i = 0; i < widget.bars.length; i++)
          _row(context, i, phone: phone),
        if (_selected >= 0 && _selected < widget.bars.length) ...<Widget>[
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: motionDuration(context, 220),
            child: Text(
              key: ValueKey<int>(_selected),
              '${widget.bars[_selected].label} — mulai hari '
              '${widget.bars[_selected].startOffsetDays + 1}, durasi '
              '${widget.bars[_selected].durationDays} hari'
              '${widget.bars[_selected].detail.isEmpty ? '' : ' • ${widget.bars[_selected].detail}'}',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, int index, {required bool phone}) {
    final GanttBar bar = widget.bars[index];
    final ThemeData theme = Theme.of(context);
    final bool selected = index == _selected;
    final Widget label = SizedBox(
      width: phone ? null : 232,
      child: Tooltip(
        message:
            bar.detail.isEmpty ? bar.label : '${bar.label} — ${bar.detail}',
        child: Text(
          bar.label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
    final Widget track = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double dayWidth = constraints.maxWidth / widget.totalDays;
        final double left = bar.startOffsetDays * dayWidth;
        final double width = math.max(
          14,
          bar.durationDays * dayWidth - 3,
        );
        return SizedBox(
          height: 26,
          child: Stack(
            children: <Widget>[
              // Latar rel + garis hari ini.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withOpacity(
                      0.045,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              Positioned(
                left: widget.todayOffset * dayWidth,
                top: 0,
                bottom: 0,
                child: Container(
                  width: 2,
                  color: theme.colorScheme.error.withOpacity(0.7),
                ),
              ),
              Positioned(
                left: left,
                top: 3,
                child: Tooltip(
                  message: bar.detail.isEmpty
                      ? bar.label
                      : '${bar.label} — ${bar.detail}',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onEnter: (_) => setState(() => _selected = index),
                    child: GestureDetector(
                      onTap: () => setState(() => _selected = index),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: width),
                        duration: Duration(
                          milliseconds: 650 + index * 90,
                        ),
                        curve: Curves.easeOutCubic,
                        builder: (
                          BuildContext context,
                          double animatedWidth,
                          Widget? child,
                        ) {
                          return Container(
                            width: animatedWidth,
                            height: 20,
                            decoration: BoxDecoration(
                              color: bar.color.withOpacity(
                                selected ? 1 : 0.78,
                              ),
                              borderRadius: BorderRadius.circular(7),
                              boxShadow: selected
                                  ? <BoxShadow>[
                                      BoxShadow(
                                        color: bar.color.withOpacity(
                                          0.45,
                                        ),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    return Padding(
      padding: EdgeInsets.only(bottom: phone ? 14 : 8),
      child: phone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                label,
                const SizedBox(height: 5),
                track,
              ],
            )
          : Row(
              children: <Widget>[
                label,
                Expanded(child: track),
              ],
            ),
    );
  }
}
