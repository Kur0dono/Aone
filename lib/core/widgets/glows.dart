import 'package:material_ui/material_ui.dart';

/// One soft light blob: a [color] circle of [radius] that fades out at its edge.
/// [y] (and [x]) is the centre in logical pixels from the top-left; no [x] = centred.
class Glow {
  const Glow(this.color, this.radius, this.y, {this.x, this.opacity = 1});
  final Color color;
  final double radius;
  final double y;
  final double? x;
  final double opacity;
}

/// Draws [glows] behind [child], like the Kotlin app's `glows()` (Home, Library, Now Playing).
/// Example (Home): `Glows(const [Glow(Color(0x40353535), 260, 30)], child: ...)`.
class Glows extends StatelessWidget {
  const Glows(this.glows, {super.key, required this.child});
  final List<Glow> glows;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _GlowPainter(glows), child: child);
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.glows);
  final List<Glow> glows;

  @override
  void paint(Canvas canvas, Size size) {
    for (final g in glows) {
      final c = g.color.withValues(alpha: g.color.a * g.opacity);
      final center = Offset(g.x ?? size.width / 2, g.y);
      final shader = RadialGradient(
        colors: [c, c.withValues(alpha: c.a * 0.6), c.withValues(alpha: 0)],
        stops: const [0, 0.45, 1],
      ).createShader(Rect.fromCircle(center: center, radius: g.radius));
      canvas.drawCircle(center, g.radius, Paint()..shader = shader);
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) => !identical(old.glows, glows);
}
