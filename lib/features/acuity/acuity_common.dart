import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/acuity.dart';
import '../../state/providers.dart';

/// Pixels logiques par millimètre réel sur cet écran.
/// Priorité : calibration avec une carte, sinon densité déclarée par Android.
double logicalPxPerMm(WidgetRef ref, BuildContext context) {
  final stored = ref.watch(screenPxPerMmProvider).valueOrNull;
  if (stored != null) return stored;
  final xdpi = ref.watch(screenXdpiProvider).valueOrNull;
  final dpr = MediaQuery.devicePixelRatioOf(context);
  if (xdpi != null) return xdpi / 25.4 / dpr;
  return 160 / 25.4; // repère Android : 160 px logiques par pouce
}

/// Le « E » : 5 × 5 unités, branches tournées vers [direction].
class OptotypeE extends StatelessWidget {
  const OptotypeE({super.key, required this.direction, required this.size});

  final EDirection direction;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _EPainter(direction),
      );
}

class _EPainter extends CustomPainter {
  _EPainter(this.direction);
  final EDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 5;
    final paint = Paint()..color = Colors.black;
    final angle = switch (direction) {
      EDirection.right => 0.0,
      EDirection.down => pi / 2,
      EDirection.left => pi,
      EDirection.up => -pi / 2,
    };
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(angle);
    canvas.translate(-size.width / 2, -size.height / 2);
    // Barre verticale + trois branches vers la droite.
    canvas.drawRect(Rect.fromLTWH(0, 0, u, 5 * u), paint);
    canvas.drawRect(Rect.fromLTWH(0, 0, 5 * u, u), paint);
    canvas.drawRect(Rect.fromLTWH(0, 2 * u, 5 * u, u), paint);
    canvas.drawRect(Rect.fromLTWH(0, 4 * u, 5 * u, u), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EPainter old) => old.direction != direction;
}
