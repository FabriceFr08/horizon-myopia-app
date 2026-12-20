import 'dart:math';

import 'package:flutter/material.dart';

/// Identité visuelle d'Horizon : un soleil qui se lève sur l'horizon.
class Brand {
  Brand._();

  static const night = Color(0xFF0B1F3A);
  static const deepBlue = Color(0xFF16407A);
  static const sky = Color(0xFF2B6CB0);
  static const teal = Color(0xFF1FA2A6);
  static const sun = Color(0xFFF5A623);
  static const coral = Color(0xFFF2765B);

  // Une couleur par fonction, pour se repérer d'un coup d'œil.
  static const light = Color(0xFFF5A623);
  static const distance = Color(0xFF1FA2A6);
  static const pause = Color(0xFF7C5CFF);
  static const nightUse = Color(0xFF4256C8);
  static const acuity = Color(0xFFF2765B);
  static const challenge = Color(0xFFE0A100);
  static const lighting = Color(0xFFE8B10E);
  static const reminders = Color(0xFF2B6CB0);
  static const scroll = Color(0xFF8E6CB8);

  /// Ciel du matin (thème clair).
  static const dawn = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF16407A), Color(0xFF2B6CB0), Color(0xFF3FA7C9)],
  );

  /// Ciel du soir (thèmes sombres).
  static const dusk = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF060E1C), Color(0xFF0B1F3A), Color(0xFF16407A)],
  );

  static LinearGradient skyFor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dusk : dawn;
}

/// Logo : un soleil à moitié levé au-dessus d'une ligne d'horizon.
class HorizonLogo extends StatelessWidget {
  const HorizonLogo({super.key, this.size = 96, this.onDark = true});

  final double size;

  /// true : dessiné pour un fond sombre (horizon blanc).
  final bool onDark;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _LogoPainter(onDark: onDark),
      );
}

class _LogoPainter extends CustomPainter {
  _LogoPainter({required this.onDark});
  final bool onDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final horizonY = w * 0.62;
    final center = Offset(w / 2, horizonY);
    final r = w * 0.26;

    // Rayons
    final rayPaint = Paint()
      ..color = Brand.sun
      ..strokeWidth = w * 0.045
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 7; i++) {
      final a = pi + pi * (i + 1) / 8;
      final p1 = center + Offset(cos(a), sin(a)) * (r * 1.35);
      final p2 = center + Offset(cos(a), sin(a)) * (r * 1.75);
      canvas.drawLine(p1, p2, rayPaint);
    }

    // Demi-soleil
    final sunPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFC857), Brand.coral],
      ).createShader(Rect.fromCircle(center: center, radius: r));
    canvas.drawArc(Rect.fromCircle(center: center, radius: r), pi, pi, true, sunPaint);

    // Ligne d'horizon
    final linePaint = Paint()
      ..color = onDark ? Colors.white : Brand.deepBlue
      ..strokeWidth = w * 0.05
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.12, horizonY), Offset(w * 0.88, horizonY), linePaint);
    final thin = Paint()
      ..color = (onDark ? Colors.white : Brand.deepBlue).withValues(alpha: 0.55)
      ..strokeWidth = w * 0.035
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.26, horizonY + w * 0.1), Offset(w * 0.74, horizonY + w * 0.1), thin);
    canvas.drawLine(Offset(w * 0.38, horizonY + w * 0.19), Offset(w * 0.62, horizonY + w * 0.19), thin);
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.onDark != onDark;
}

/// Pastille d'icône colorée, utilisée partout dans l'app.
class IconBadge extends StatelessWidget {
  const IconBadge({super.key, required this.icon, required this.color, this.size = 44});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: Icon(icon, color: color, size: size * 0.55),
      );
}
