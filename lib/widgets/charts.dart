import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'ui.dart';

/// 이번 달과 지난달의 쌓인 지출.
class PaceLine extends StatelessWidget {
  final List<double> now; // 오늘까지
  final List<double> before;
  final int days;
  const PaceLine({
    super.key,
    required this.now,
    required this.before,
    required this.days,
  });

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey('${now.length}/${now.isEmpty ? 0 : now.last}'),
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 650),
    curve: Curves.easeOutCubic,
    builder: (_, t, _) => CustomPaint(
      size: const Size(double.infinity, 64),
      painter: _PacePainter(now, before, days, t),
    ),
  );
}

class _PacePainter extends CustomPainter {
  final List<double> now, before;
  final int days;
  final double t;
  _PacePainter(this.now, this.before, this.days, this.t);

  @override
  void paint(Canvas canvas, Size z) {
    final top = [
      1.0,
      if (now.isNotEmpty) now.last,
      if (before.isNotEmpty) before.last,
    ].reduce(math.max);
    Offset at(int i, double v) => Offset(
      days <= 1 ? 0 : i / (days - 1) * z.width,
      z.height - 3 - v / top * (z.height - 10),
    );
    Path path(List<double> a) {
      final p = Path();
      for (var i = 0; i < a.length; i++) {
        final o = at(i, a[i]);
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      return p;
    }

    if (before.isNotEmpty && before.last > 0) {
      final dash = Paint()
        ..color = Colors.white.withValues(alpha: .5)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (final m in path(before).computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 6) {
          canvas.drawPath(m.extractPath(d, d + 1), dash);
        }
      }
    }
    if (now.length < 2) {
      if (now.isNotEmpty && now.last > 0) {
        canvas.drawCircle(at(0, now.last), 4.5, Paint()..color = Colors.white);
      }
      return;
    }
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(-8, -8, at(now.length - 1, 0).dx * t + 8, z.height + 8),
    );
    final line = path(now);
    final fill = Path.from(line)
      ..lineTo(at(now.length - 1, 0).dx, z.height)
      ..lineTo(0, z.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = Colors.white.withValues(alpha: .12));
    canvas.drawPath(
      line,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    final end = at(now.length - 1, now.last);
    canvas.drawCircle(
      end,
      8,
      Paint()..color = Colors.white.withValues(alpha: .24),
    );
    canvas.drawCircle(end, 4.5, Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PacePainter o) =>
      o.t != t || o.now != now || o.before != before;
}

class Donut extends StatelessWidget {
  final List<(Color, double)> parts;
  final Widget center;
  final double size;
  const Donut({
    super.key,
    required this.parts,
    required this.center,
    this.size = 150,
  });

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => CustomPaint(
        painter: _DonutPainter(parts, t),
        child: Center(child: child),
      ),
      child: center,
    ),
  );
}

class _DonutPainter extends CustomPainter {
  final List<(Color, double)> parts;
  final double t;
  _DonutPainter(this.parts, this.t);

  @override
  void paint(Canvas canvas, Size z) {
    final total = parts.fold<double>(0, (a, b) => a + b.$2);
    if (total <= 0) return;
    const w = 19.0;
    final rect = (Offset.zero & z).deflate(w / 2);
    final gap = parts.length > 1 ? 2 / (rect.width / 2) : 0.0;
    var a = -math.pi / 2;
    for (final (c, v) in parts) {
      final sweep = v / total * math.pi * 2 * t;
      canvas.drawArc(
        rect,
        a,
        math.max(.01, sweep - gap),
        false,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = w,
      );
      a += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter o) => o.t != t || o.parts != parts;
}

class BarData {
  final String label;
  final String spoken;
  final double a; // 수입
  final double b; // 지출
  final bool on;
  final VoidCallback? onTap;
  const BarData(
    this.label,
    this.a,
    this.b, {
    this.spoken = '',
    this.on = false,
    this.onTap,
  });
}

/// 달마다 수입과 지출. [single]이면 막대 하나씩(요일).
class BarsChart extends StatelessWidget {
  final List<BarData> bars;
  final bool single;
  final double height;
  const BarsChart({
    super.key,
    required this.bars,
    this.single = false,
    this.height = 132,
  });

  static const outColor = Color(0xFFD9774B);

  static double _nice(double v) {
    if (v <= 0) return 1;
    final p = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    final n = v / p;
    return (n <= 1
            ? 1
            : n <= 2
            ? 2
            : n <= 2.5
            ? 2.5
            : n <= 5
            ? 5
            : 10) *
        p;
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final top = _nice(
      bars.fold<double>(0, (m, b) => math.max(m, math.max(b.a, b.b))),
    );
    Widget guide(double at, String t) => Positioned(
      left: 0,
      right: 0,
      top: height * at,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: s.outlineVariant)),
        ),
        padding: const EdgeInsets.only(top: 2),
        child: Text(t, style: TextStyle(fontSize: 11, color: s.outline)),
      ),
    );
    Widget bar(double v, Color c, bool on) => Flexible(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: v / top),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        builder: (_, k, _) => Container(
          constraints: BoxConstraints(maxWidth: single ? 24 : 12),
          margin: const EdgeInsets.symmetric(horizontal: 1),
          height: v <= 0 ? 0 : math.max(2, height * k),
          decoration: BoxDecoration(
            color: c.withValues(alpha: on ? 1 : .36),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ),
      ),
    );
    return SizedBox(
      height: height + 26,
      child: Stack(
        children: [
          if (!single) ...[
            guide(0, wonShort(context, top)),
            guide(.5, wonShort(context, top / 2)),
          ],
          Positioned(
            left: 0,
            right: 0,
            top: height,
            child: Container(height: 1, color: s.outlineVariant),
          ),
          Padding(
            padding: EdgeInsets.only(left: single ? 0 : 38),
            child: Row(
              children: [
                for (final b in bars)
                  Expanded(
                    child: Semantics(
                      label: b.spoken,
                      button: b.onTap != null,
                      excludeSemantics: b.spoken.isNotEmpty,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: b.onTap,
                        child: Column(
                          children: [
                            SizedBox(
                              height: height,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: single
                                    ? [
                                        bar(
                                          b.b,
                                          b.on ? outColor : s.primary,
                                          true,
                                        ),
                                      ]
                                    : [
                                        bar(b.a, s.primary, b.on),
                                        bar(b.b, outColor, b.on),
                                      ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              b.label,
                              maxLines: 1,
                              overflow: TextOverflow.visible,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: b.on
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: b.on ? s.onSurface : s.outline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
