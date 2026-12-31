import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Animated orbital emblem: wine rings, orbiting dots and a soft halo.
///
/// Every piece of motion is a simple stroke or circle (no blur, no backdrop
/// filter), wrapped in a [RepaintBoundary] so only the emblem repaints.
class OrbitalAura extends StatefulWidget {
  const OrbitalAura({
    super.key,
    this.size = 96,
    this.intensity = 1.0,
    this.ringsOnly = false,
    this.child,
    this.period = const Duration(seconds: 14),
  });

  final double size;
  final double intensity;
  final bool ringsOnly;
  final Widget? child;
  final Duration period;

  @override
  State<OrbitalAura> createState() => _OrbitalAuraState();
}

class _OrbitalAuraState extends State<OrbitalAura>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.period)
      ..repeat();
  }

  @override
  void didUpdateWidget(covariant OrbitalAura oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) {
      _controller.duration = widget.period;
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasChild = widget.child != null;
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return CustomPaint(
              painter: _AuraPainter(
                t: _controller.value,
                intensity: widget.intensity,
                ringsOnly: widget.ringsOnly,
                drawCore: !hasChild && !widget.ringsOnly,
              ),
              child: child,
            );
          },
          child: hasChild ? Center(child: widget.child) : null,
        ),
      ),
    );
  }
}

class _AuraPainter extends CustomPainter {
  _AuraPainter({
    required this.t,
    required this.intensity,
    required this.ringsOnly,
    required this.drawCore,
  });

  final double t;
  final double intensity;
  final bool ringsOnly;
  final bool drawCore;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    if (radius <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final angle = t * 2 * math.pi;
    final dim = intensity.clamp(0.0, 1.0).toDouble();

    final haloAlpha = (0.24 * dim).clamp(0.0, 1.0).toDouble();
    if (haloAlpha > 0.01) {
      final halo = Paint()
        ..shader = ui.Gradient.radial(
          center,
          radius,
          <Color>[
            AppColors.wine.withValues(alpha: haloAlpha),
            AppColors.wineDeep.withValues(alpha: haloAlpha * 0.45),
            AppColors.wineDeep.withValues(alpha: 0),
          ],
          <double>[0.0, 0.55, 1.0],
        );
      canvas.drawCircle(center, radius, halo);
    }

    if (!ringsOnly) {
      canvas.drawCircle(
        center,
        radius * 0.60,
        Paint()..color = const Color(0xFF0B0B10),
      );
      canvas.drawCircle(
        center,
        radius * 0.60,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, radius * 0.02)
          ..color = AppColors.outline,
      );
    }

    final stroke = math.max(1.0, radius * 0.045);

    void arc(
      double ringRadius,
      double start,
      double sweep,
      Color color,
      double width,
      double alpha,
    ) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: ringRadius),
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: (alpha * dim).clamp(0.0, 1.0).toDouble()),
      );
    }

    arc(radius * 0.86, angle, 1.35, AppColors.wineBright, stroke * 1.15, 0.9);
    arc(radius * 0.86, angle + math.pi, 0.38, AppColors.rose, stroke, 0.55);
    arc(radius * 0.72, -angle * 1.6, 2.1, AppColors.wine, stroke * 0.8, 0.75);
    arc(radius * 0.72, -angle * 1.6 + math.pi * 0.92, 0.62, AppColors.rose,
        stroke * 0.8, 0.5);
    if (!ringsOnly) {
      arc(radius * 0.46, angle * 2.2, 0.9, AppColors.wineBright, stroke * 0.6,
          0.5);
    }

    for (var i = 0; i < 10; i++) {
      final a = -angle * 0.9 + i * (2 * math.pi / 10);
      final orbit = i.isEven ? radius * 0.93 : radius * 0.655;
      final dotRadius =
          (i % 3 == 0 ? radius * 0.032 : radius * 0.02).clamp(0.9, 3.2).toDouble();
      final pulse = 0.55 + 0.45 * (0.5 + 0.5 * math.sin(angle * 2.0 + i * 1.7));
      final color = i % 3 == 0 ? AppColors.wineBright : AppColors.rose;
      canvas.drawCircle(
        center + Offset(math.cos(a), math.sin(a)) * orbit,
        dotRadius,
        Paint()
          ..color =
              color.withValues(alpha: (0.85 * dim * pulse).clamp(0.0, 1.0).toDouble()),
      );
    }

    if (drawCore) {
      final rot = angle * 0.35;
      final d = radius * 0.21;
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final a = rot + i * math.pi / 2;
        final p = center + Offset(math.cos(a), math.sin(a)) * d;
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()..color = AppColors.wineDeep.withValues(alpha: 0.9 * dim),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, radius * 0.03)
          ..color = AppColors.wineBright.withValues(alpha: 0.95 * dim),
      );
      canvas.drawCircle(
        center,
        radius * 0.045,
        Paint()..color = AppColors.rose.withValues(alpha: 0.9 * dim),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AuraPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.intensity != intensity ||
      oldDelegate.ringsOnly != ringsOnly ||
      oldDelegate.drawCore != drawCore;
}
