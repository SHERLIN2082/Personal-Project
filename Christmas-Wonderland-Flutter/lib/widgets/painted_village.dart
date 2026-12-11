import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../theme/design_tokens.dart';

/// Hand-painted 2D village: the backdrop shown while the three.js scene
/// boots, and permanently on platforms without WebGL (desktop, tests).
class PaintedVillageBackdrop extends StatefulWidget {
  const PaintedVillageBackdrop({super.key});

  @override
  State<PaintedVillageBackdrop> createState() => _PaintedVillageBackdropState();
}

class _PaintedVillageBackdropState extends State<PaintedVillageBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Star> _stars;
  late final List<_Snowflake> _flakes;
  StreamSubscription<AccelerometerEvent>? _accelSub;
  double _tiltX = 0;

  @override
  void initState() {
    super.initState();
    final rng = Random(2026);
    _stars = List.generate(
      60,
      (_) => _Star(
        x: rng.nextDouble(),
        y: rng.nextDouble() * 0.5,
        size: 0.8 + rng.nextDouble() * 1.8,
        phase: rng.nextDouble() * 2 * pi,
      ),
    );
    _flakes = List.generate(
      70,
      (i) => _Snowflake(x: rng.nextDouble(), y: rng.nextDouble(), layer: i % 3),
    );
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 16))
      ..repeat();
    try {
      _accelSub = accelerometerEventStream().listen(
        (event) => _tiltX = event.x.clamp(-5.0, 5.0) * 0.015,
        onError: (_) {},
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _accelSub?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) _controller.stop();
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _VillagePainter(
            progress: reduceMotion ? 0.0 : _controller.value,
            stars: _stars,
            flakes: _flakes,
            tiltX: _tiltX,
          ),
        ),
      ),
    );
  }
}

class _Star {
  final double x, y, size, phase;
  _Star({required this.x, required this.y, required this.size, required this.phase});
}

class _Snowflake {
  final double x, y;
  final int layer;
  _Snowflake({required this.x, required this.y, required this.layer});
}

class _VillagePainter extends CustomPainter {
  final double progress;
  final List<_Star> stars;
  final List<_Snowflake> flakes;
  final double tiltX;

  _VillagePainter({
    required this.progress,
    required this.stars,
    required this.flakes,
    required this.tiltX,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Night Sky
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [DesignTokens.nightSkyTop, DesignTokens.nightSkyBottom],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), skyPaint);

    // 2. Soft Aurora
    final auroraPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment(-0.3 + 0.2 * sin(progress * 2 * pi), -0.65),
        radius: 0.9,
        colors: [
          const Color(0xFF1B5E20).withValues(alpha: 0.25),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height * 0.6));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height * 0.6), auroraPaint);

    // 3. Twinkling Stars
    for (final s in stars) {
      final alpha = 0.4 + 0.6 * (0.5 + 0.5 * sin(progress * 2 * pi * 2 + s.phase));
      canvas.drawCircle(
        Offset(s.x * size.width, s.y * size.height),
        s.size,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
    }

    // 4. Santa Claus in his sleigh crossing the sky & dropping a glowing gift
    final sleighX = ((progress * 1.4) % 1.4 - 0.2) * size.width;
    final sleighY = size.height * 0.16 + sin(progress * 2 * pi * 2) * 8;
    // Reindeer & glowing red nose
    canvas.drawCircle(
      Offset(sleighX + 24, sleighY - 2),
      4.5,
      Paint()..color = const Color(0xFF8D6E63),
    );
    canvas.drawCircle(
      Offset(sleighX + 29, sleighY - 3),
      2.2,
      Paint()..color = Colors.redAccent,
    );
    // Sleigh body
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(sleighX, sleighY + 2), width: 28, height: 10),
        const Radius.circular(4),
      ),
      Paint()..color = DesignTokens.christmasRed,
    );
    // Santa Claus (suit + hat + pom-pom)
    canvas.drawCircle(
      Offset(sleighX - 2, sleighY - 6),
      5.5,
      Paint()..color = DesignTokens.christmasRed,
    );
    canvas.drawCircle(
      Offset(sleighX - 2, sleighY - 12),
      3.5,
      Paint()..color = const Color(0xFFFFCCBC),
    );
    canvas.drawCircle(
      Offset(sleighX - 5, sleighY - 15),
      2.0,
      Paint()..color = Colors.white,
    );
    // Dropped gift card floating down with a ribbon
    final dropPhase = (progress * 2) % 1.0;
    final giftX = sleighX - dropPhase * 18;
    final giftY = sleighY + 14 + dropPhase * (size.height * 0.28);
    final giftAlpha = (1.0 - dropPhase).clamp(0.0, 1.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(giftX, giftY), width: 12, height: 15),
        const Radius.circular(3),
      ),
      Paint()..color = DesignTokens.christmasRed.withValues(alpha: giftAlpha),
    );
    canvas.drawLine(
      Offset(giftX, giftY - 7),
      Offset(giftX, giftY + 7),
      Paint()
        ..color = DesignTokens.warmGold.withValues(alpha: giftAlpha)
        ..strokeWidth = 1.5,
    );

    // 5. Rolling Snowy Hills
    final backHill = Path()
      ..moveTo(0, size.height * 0.66)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.58,
        size.width,
        size.height * 0.64,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(backHill, Paint()..color = const Color(0xFF16324A));

    final frontHill = Path()
      ..moveTo(0, size.height * 0.74)
      ..quadraticBezierTo(
        size.width * 0.6,
        size.height * 0.67,
        size.width,
        size.height * 0.75,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(frontHill, Paint()..color = const Color(0xFF1E3F5A));

    // 6. Cottage with glowing window
    final cx = size.width * 0.16;
    final cy = size.height * 0.67;
    canvas.drawRect(
      Rect.fromLTWH(cx, cy - 26, 36, 26),
      Paint()..color = const Color(0xFF3E2723),
    );
    final roof = Path()
      ..moveTo(cx - 5, cy - 26)
      ..lineTo(cx + 18, cy - 44)
      ..lineTo(cx + 41, cy - 26)
      ..close();
    canvas.drawPath(roof, Paint()..color = DesignTokens.christmasRed);
    canvas.drawRect(
      Rect.fromLTWH(cx + 12, cy - 18, 12, 10),
      Paint()..color = DesignTokens.warmGold.withValues(alpha: 0.9),
    );

    // 6b. Decorated Christmas Tree with twinkling ornaments on the right hill
    final tx = size.width * 0.78;
    final ty = size.height * 0.69;
    canvas.drawRect(
      Rect.fromLTWH(tx - 4, ty - 12, 8, 14),
      Paint()..color = const Color(0xFF4E342E),
    );
    for (int tier = 0; tier < 3; tier++) {
      final w = 44.0 - tier * 10.0;
      final baseY = ty - 10.0 - tier * 18.0;
      final topY = baseY - 26.0;
      final treePath = Path()
        ..moveTo(tx - w / 2, baseY)
        ..lineTo(tx, topY)
        ..lineTo(tx + w / 2, baseY)
        ..close();
      canvas.drawPath(treePath, Paint()..color = DesignTokens.evergreen);
    }
    // Star on top
    final starPulse = 0.7 + 0.3 * sin(progress * 2 * pi * 3);
    canvas.drawCircle(
      Offset(tx, ty - 74),
      4.5,
      Paint()..color = DesignTokens.warmGold.withValues(alpha: starPulse),
    );
    // Twinkling ornaments
    final ornaments = [
      Offset(tx - 10, ty - 18),
      Offset(tx + 9, ty - 22),
      Offset(tx - 6, ty - 38),
      Offset(tx + 7, ty - 42),
      Offset(tx, ty - 56),
    ];
    for (int i = 0; i < ornaments.length; i++) {
      final glow = 0.5 + 0.5 * sin(progress * 2 * pi * 2 + i * 1.3);
      final color = i.isEven ? DesignTokens.christmasRed : DesignTokens.warmGold;
      canvas.drawCircle(ornaments[i], 2.6, Paint()..color = color.withValues(alpha: glow));
    }

    // 7. Three layers of snowfall
    for (final f in flakes) {
      final speed = 0.6 + f.layer * 0.5;
      final radius = 1.2 + f.layer * 0.9;
      final alpha = 0.3 + f.layer * 0.22;
      final dy = ((f.y + progress * speed) % 1.0) * size.height;
      final dx = ((f.x + tiltX * (f.layer + 1)) % 1.0) * size.width;
      canvas.drawCircle(
        Offset(dx, dy),
        radius,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VillagePainter oldDelegate) => true;
}
