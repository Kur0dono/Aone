import 'package:material_ui/material_ui.dart';

/// The page background of the Kotlin app (theme/Atmosphere.kt screenGlow): near-black with a soft,
/// tall glow from the top centre. Radial gradient radii 275.77 × 1641.9 on a 390-wide screen.
// shortcut: lives in Search until the theme (#5) has a shared page background; then use that instead
class PageGlow extends StatelessWidget {
  const PageGlow({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.topCenter,
          radius: 275.77 / 390, // fraction of the screen width (the shorter side)
          transform: _StretchDown(1641.9 / 275.77),
          colors: [Color(0x33353535), Color(0x99222222), Color(0xFF0E0E0E), Color(0xFF0E0E0E)],
          stops: [0, 0.25, 0.5, 1],
        ),
      ),
      child: SizedBox.expand(),
    );
  }
}

/// Stretches the round gradient into a tall ellipse, keeping its centre at the top middle.
class _StretchDown extends GradientTransform {
  const _StretchDown(this.factor);
  final double factor;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final c = bounds.topCenter;
    return Matrix4.translationValues(c.dx, c.dy, 0)
      ..multiply(Matrix4.diagonal3Values(1, factor, 1))
      ..multiply(Matrix4.translationValues(-c.dx, -c.dy, 0));
  }
}
