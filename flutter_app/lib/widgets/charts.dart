import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'ui.dart';

String kisaBin(double n) => n >= 1000 ? '${(n / 1000).round()}B' : n.round().toString();

/// Dikey sütun grafiği. [forecastFrom] indeksinden sonraki sütunlar kesikli (tahmin) çizilir.
class ColumnChart extends StatelessWidget {
  final List<(String, double)> data;
  final String Function(double) format;
  final double height;
  final int? forecastFrom;
  final Color color;
  const ColumnChart({
    super.key,
    required this.data,
    required this.format,
    this.height = 150,
    this.forecastFrom,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    final max = data.map((d) => d.$2).fold<double>(1, (a, b) => b > a ? b : a);
    // Sütun üstündeki değer yazısının yeri; büyük yazı ayarında da sütun sığsın
    final etiket = MediaQuery.textScalerOf(context).scale(9) * 1.5 + 4;
    final enUzun = (height - etiket).clamp(8.0, height);
    return Column(
      children: [
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < data.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(format(data[i].$2), style: const TextStyle(fontSize: 9, color: AppColors.muted)),
                      ),
                      const SizedBox(height: 4),
                      FractionallySizedBox(
                        widthFactor: 0.78,
                        child: _Bar(
                          height: (data[i].$2 / max * enUzun).clamp(4, enUzun),
                          color: color,
                          dashed: forecastFrom != null && i >= forecastFrom!,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < data.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Text(data[i].$1, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  final double height;
  final Color color;
  final bool dashed;
  const _Bar({required this.height, required this.color, required this.dashed});

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.vertical(top: Radius.circular(8));
    if (!dashed) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color, color.withValues(alpha: 0.76)],
          ),
          borderRadius: radius,
        ),
      );
    }
    return Container(
      height: height,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: radius),
      child: CustomPaint(painter: _DashedRectPainter(color)),
    );
  }
}

class _DashedRectPainter extends CustomPainter {
  final Color color;
  _DashedRectPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final r = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: const Radius.circular(8),
      topRight: const Radius.circular(8),
    );
    final path = Path()..addRRect(r.deflate(0.75));
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
        d += 7;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRectPainter old) => old.color != color;
}

/// Yatay çubuk listesi
class BarList extends StatelessWidget {
  final List<(String label, double value, String? sub)> data;
  final String Function(double) format;
  final String? highlight;
  final Color color;
  const BarList({super.key, required this.data, required this.format, this.highlight, this.color = AppColors.primary});

  @override
  Widget build(BuildContext context) {
    final max = data.map((d) => d.$2).fold<double>(1, (a, b) => b > a ? b : a);
    return Column(
      children: [
        for (final (label, value, sub) in data)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: label,
                          style: TextStyle(
                            fontSize: 14,
                            color: label == highlight ? AppColors.primary : AppColors.text,
                            fontWeight: label == highlight ? FontWeight.w800 : FontWeight.w400,
                          ),
                          children: [
                            if (sub != null) TextSpan(text: '  $sub', style: smallText),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Dar ekranda / büyük yazıda değer en fazla satırın yarısını kaplar, sığmazsa küçülür
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(format(value), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                _Track(fraction: value / max, color: label == highlight ? AppColors.accent : color),
              ],
            ),
          ),
      ],
    );
  }
}

class _Track extends StatelessWidget {
  final double fraction;
  final Color color;
  final double height;
  const _Track({required this.fraction, required this.color, this.height = 8});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: Container(
          height: height,
          color: AppColors.track,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: fraction.clamp(0, 1),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [color.withValues(alpha: 0.78), color]),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
        ),
      );
}

class ScoreMeter extends StatelessWidget {
  final int value;
  final String label;
  const ScoreMeter({super.key, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = value >= 70 ? AppColors.success : (value >= 45 ? AppColors.accent : AppColors.danger);
    final t = value >= 70 ? 'Güçlü' : (value >= 45 ? 'Orta' : 'Zayıf');
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
            const SizedBox(width: 8),
            Flexible(
              child: Text.rich(
                TextSpan(
                  text: '$value',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c),
                  children: [TextSpan(text: ' / 100 · $t', style: smallText)],
                ),
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _Track(fraction: value / 100, color: c, height: 12),
      ],
    );
  }
}

/// Değer aralığı: alt — tahmin — üst, bölge ortalamasıyla birlikte.
class RangeBar extends StatelessWidget {
  final double low, mid, high, avg;
  final String Function(double) format;
  const RangeBar({super.key, required this.low, required this.mid, required this.high, required this.avg, required this.format});

  @override
  Widget build(BuildContext context) {
    final min = (low < avg ? low : avg) * 0.92;
    final max = (high > avg ? high : avg) * 1.08;
    double pos(double v) => (v - min) / (max - min);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth;
            return SizedBox(
              height: 22,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 4,
                    child: Container(
                      height: 14,
                      decoration: BoxDecoration(color: AppColors.track, borderRadius: BorderRadius.circular(99)),
                    ),
                  ),
                  Positioned(
                    left: pos(low) * w,
                    width: (pos(high) - pos(low)) * w,
                    top: 4,
                    child: Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: AppColors.primary),
                      ),
                    ),
                  ),
                  Positioned(left: pos(mid) * w - 2, top: 0, child: _tick(AppColors.navy)),
                  Positioned(left: pos(avg) * w - 2, top: 0, child: _tick(AppColors.accent)),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text('Alt: ${format(low)}', style: smallText)),
              const SizedBox(width: 8),
              Flexible(child: Text('Üst: ${format(high)}', style: smallText, textAlign: TextAlign.end)),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 12, runSpacing: 4, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [_dot(AppColors.navy), const Text('Tahmin', style: smallText)]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              _dot(AppColors.accent),
              const Flexible(child: Text('Bölge ortalaması (aynı alan)', style: smallText)),
            ]),
          ]),
        ],
      ),
    );
  }

  Widget _tick(Color c) =>
      Container(width: 4, height: 22, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)));
  Widget _dot(Color c) => Container(
        width: 8,
        height: 8,
        margin: const EdgeInsets.only(right: 4),
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );
}
