import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';

/// Spending bars. Bars grow in with a stagger; tap a bar to see its amount.
class SpendBarChart extends StatefulWidget {
  const SpendBarChart({
    super.key,
    required this.values,
    required this.labels,
    this.highlight,
    this.height = 150,
  });

  final List<int> values; // paise
  final List<String> labels; // '' = no label under that bar
  final int? highlight; // today's index
  final double height;

  @override
  State<SpendBarChart> createState() => _SpendBarChartState();
}

class _SpendBarChartState extends State<SpendBarChart> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  int? _selected;

  @override
  void didUpdateWidget(SpendBarChart old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.values, widget.values)) {
      _selected = null;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final hidden = MoneyScope.of(context).hideAmounts;
    final n = widget.values.length;
    final maxV = widget.values.fold<int>(0, math.max);

    return SizedBox(
      height: widget.height + 50, // bars + value bubble + labels
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final slot = box.maxWidth / n;
              final barW = math.min(32.0, slot * (n > 10 ? 0.62 : 0.72));
              return AnimatedBuilder(
                animation: _ctrl,
                builder: (context, _) => Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(n, (i) {
                    // Each bar starts a little after the previous one.
                    final start = (i / n) * 0.45;
                    final t = Motion.emphasized.transform(
                        ((_ctrl.value - start) / 0.55).clamp(0.0, 1.0));
                    final v = widget.values[i];
                    final frac = maxV == 0 ? 0.0 : v / maxV;
                    final h = v == 0 ? 4.0 : math.max(6.0, frac * widget.height * t);
                    final isSel = _selected == i;
                    final isHi = widget.highlight == i;
                    final focused = isSel || (_selected == null && isHi);
                    final color = v == 0
                        ? c.faint.withValues(alpha: 0.6)
                        : focused
                            ? c.ink
                            : c.ink.withValues(alpha: _selected == null ? 0.78 : 0.25);
                    return SizedBox(
                      width: slot,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selected = isSel ? null : i);
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            // Floating value bubble for the tapped bar.
                            AnimatedOpacity(
                              duration: Motion.fast,
                              opacity: isSel ? 1 : 0,
                              child: SizedBox(
                                height: 16,
                                child: OverflowBox(
                                maxWidth: 120,
                                child: Text(
                                  money(v, hidden: hidden),
                                  style: T.label(c.ink, size: 11).w(FontWeight.w700),
                                ),
                              ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            AnimatedContainer(
                              duration: Motion.fast,
                              width: barW,
                              height: h,
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(math.min(8, barW / 2)),
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 16,
                              child: OverflowBox(
                                maxWidth: 40,
                                child: Text(
                                  widget.labels[i],
                                  style: T.label(isHi ? c.ink : c.muted, size: 13).w(isHi ? FontWeight.w700 : FontWeight.w500),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// Smooth area chart for net worth. Draws itself left-to-right on change.
class AreaChart extends StatefulWidget {
  const AreaChart({super.key, required this.values, this.height = 170});
  final List<int> values;
  final double height;

  @override
  State<AreaChart> createState() => _AreaChartState();
}

class _AreaChartState extends State<AreaChart> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();
  List<int>? _from;

  @override
  void didUpdateWidget(AreaChart old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.values, widget.values)) {
      _from = old.values;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return RepaintBoundary(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => CustomPaint(
            painter: _AreaPainter(
              from: _from,
              to: widget.values,
              t: Motion.emphasized.transform(_ctrl.value),
              color: c.chart,
              baseline: c.hairline,
            ),
          ),
        ),
      ),
    );
  }
}

class _AreaPainter extends CustomPainter {
  _AreaPainter({required this.from, required this.to, required this.t, required this.color, required this.baseline});
  final List<int>? from;
  final List<int> to;
  final double t;
  final Color color, baseline;

  @override
  void paint(Canvas canvas, Size size) {
    if (to.length < 2) return;
    // Morph from the previous series when the range changes; otherwise grow up.
    final vals = List<double>.generate(to.length, (i) {
      final target = to[i].toDouble();
      final start = (from != null && from!.length == to.length) ? from![i].toDouble() : 0.0;
      return start + (target - start) * t;
    });
    final lo = math.min(0.0, to.reduce(math.min).toDouble());
    final hi = math.max(1.0, to.reduce(math.max).toDouble());
    final span = (hi - lo) == 0 ? 1 : (hi - lo);
    final pts = [
      for (var i = 0; i < vals.length; i++)
        Offset(size.width * i / (vals.length - 1),
            size.height - 4 - (vals[i] - lo) / span * (size.height - 12)),
    ];

    // Smooth cubic segments with flat tangents: silky, and never overshoots
    // (a dip before a spike would lie about the data).
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final mx = (p1.dx + p2.dx) / 2;
      line.cubicTo(mx, p1.dy, mx, p2.dy, p2.dx, p2.dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawLine(Offset(0, size.height - 0.5), Offset(size.width, size.height - 0.5),
        Paint()..color = baseline..strokeWidth = 1);
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, color.withValues(alpha: 0.82)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_AreaPainter old) => old.t != t || old.to != to || old.color != color;
}
