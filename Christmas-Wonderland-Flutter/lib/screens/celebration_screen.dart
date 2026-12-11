import 'dart:math';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/participant.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';
import 'main_shell_screen.dart';
import 'swipe_screen.dart' show GiftBoxPainter;

/// Gift-opening sequence after a successful draw: the box shakes, the lid
/// pops, light spills out and the child's name rises in a burst of fireworks.
class CelebrationScreen extends ConsumerStatefulWidget {
  final Participant chosenPerson;
  const CelebrationScreen({super.key, required this.chosenPerson});

  @override
  ConsumerState<CelebrationScreen> createState() => _CelebrationScreenState();
}

class _CelebrationScreenState extends ConsumerState<CelebrationScreen>
    with TickerProviderStateMixin {
  late final ConfettiController _left = ConfettiController(duration: const Duration(seconds: 3));
  late final ConfettiController _right = ConfettiController(duration: const Duration(seconds: 3));
  late final AnimationController _open =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  late final AnimationController _rays =
      AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    _open.addListener(() {
      if (!_revealed && _open.value > 0.62) {
        _revealed = true;
        HapticFeedback.heavyImpact();
        _left.play();
        _right.play();
        ref.read(sceneProvider.notifier).burst(6);
        setState(() {});
      }
    });
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _open.forward();
    });
  }

  @override
  void dispose() {
    _left.dispose();
    _right.dispose();
    _open.dispose();
    _rays.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const colors = [Color(0xFFFF5252), Color(0xFF69F0AE), DesignTokens.warmGold, Colors.white, Color(0xFF40C4FF)];
    return SceneModeScope(
      mode: SceneMode.celebrate,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: ConfettiWidget(
                confettiController: _left,
                blastDirection: -pi / 4,
                emissionFrequency: 0.06,
                numberOfParticles: 18,
                maxBlastForce: 32,
                gravity: 0.18,
                colors: colors,
              ),
            ),
            Align(
              alignment: Alignment.topRight,
              child: ConfettiWidget(
                confettiController: _right,
                blastDirection: -3 * pi / 4,
                emissionFrequency: 0.06,
                numberOfParticles: 18,
                maxBlastForce: 32,
                gravity: 0.18,
                colors: colors,
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Spacer(),
                    SizedBox(
                      height: 260,
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_open, _rays]),
                        builder: (context, _) {
                          final t = _open.value;
                          final shake = t < 0.55 ? sin(t * 70) * 0.09 * (t / 0.55) : 0.0;
                          final lift = Curves.easeOutBack.transform(((t - 0.55) / 0.3).clamp(0.0, 1.0));
                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              Opacity(
                                opacity: lift,
                                child: Transform.rotate(
                                  angle: _rays.value * 2 * pi,
                                  child: const SizedBox(
                                    width: 260,
                                    height: 260,
                                    child: CustomPaint(painter: _RaysPainter()),
                                  ),
                                ),
                              ),
                              Transform.rotate(
                                angle: shake,
                                child: SizedBox(
                                  width: 170,
                                  height: 170,
                                  child: CustomPaint(
                                    painter: GiftBoxPainter(lidLift: lift, boxColor: const Color(0xFFE53935)),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    AnimatedOpacity(
                      opacity: _revealed ? 1 : 0,
                      duration: const Duration(milliseconds: 500),
                      child: Column(
                        children: [
                          const Text(
                            'Your Secret Santa child is',
                            style: TextStyle(color: DesignTokens.mutedText, fontSize: 17, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          if (_revealed)
                            ShaderMask(
                              shaderCallback: (r) => DesignTokens.goldGradient.createShader(r),
                              child: Text(
                                widget.chosenPerson.name,
                                textAlign: TextAlign.center,
                                style: DesignTokens.display(50, color: Colors.white),
                              ),
                            )
                                .animate()
                                .scaleXY(begin: 0.3, end: 1, duration: 900.ms, curve: Curves.elasticOut)
                                .then()
                                .shimmer(duration: 1800.ms, color: Colors.white),
                          const SizedBox(height: 10),
                          Tag(widget.chosenPerson.category, color: categoryColor(widget.chosenPerson.category)),
                          const SizedBox(height: 14),
                          const Text(
                            '🤫 Shh, keep it secret until the Grand Reveal!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: DesignTokens.creamText, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    AnimatedOpacity(
                      opacity: _revealed ? 1 : 0,
                      duration: const Duration(milliseconds: 700),
                      child: Column(
                        children: [
                          GlowButton(
                            label: 'See their Dream Gifts',
                            icon: Icons.redeem_rounded,
                            gradient: DesignTokens.greenGradient,
                            onPressed: _revealed
                                ? () {
                                    ref.read(shellTabProvider.notifier).state = ShellTabs.myChild;
                                    Navigator.of(context).pop();
                                  }
                                : null,
                          ),
                          const SizedBox(height: 10),
                          TextButton(
                            onPressed: _revealed ? () => Navigator.of(context).pop() : null,
                            child: const Text('Back to the Village'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RaysPainter extends CustomPainter {
  const _RaysPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    for (int i = 0; i < 16; i++) {
      final a = i * 2 * pi / 16;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + cos(a - 0.09) * r, c.dy + sin(a - 0.09) * r)
        ..lineTo(c.dx + cos(a + 0.09) * r, c.dy + sin(a + 0.09) * r)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = RadialGradient(
            colors: [DesignTokens.warmGold.withValues(alpha: 0.55), Colors.transparent],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
