import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';
import 'swipe_screen.dart' show GiftBoxPainter;

class GrandRevealScreen extends ConsumerStatefulWidget {
  const GrandRevealScreen({super.key});

  @override
  ConsumerState<GrandRevealScreen> createState() => _GrandRevealScreenState();
}

class _GrandRevealScreenState extends ConsumerState<GrandRevealScreen>
    with SingleTickerProviderStateMixin {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;
  int _seconds = 0;
  Timer? _timer;
  bool _unwrapped = false;
  late final AnimationController _unwrap =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void initState() {
    super.initState();
    _load();
    _unwrap.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        HapticFeedback.heavyImpact();
        ref.read(sceneProvider.notifier).burst(8);
        setState(() => _unwrapped = true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _unwrap.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).getReveal();
      if (!mounted) return;
      _timer?.cancel();
      _seconds = (res['secondsToReveal'] as num?)?.toInt() ?? 0;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_seconds > 0) {
          setState(() => _seconds--);
          if (_seconds == 0) _load();
        }
      });
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Couldn\'t reach the reveal vault.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRevealed = _data?['isRevealed'] == true;
    return FestiveScaffold(
      title: 'Grand Reveal',
      mode: isRevealed || _unwrapped ? SceneMode.reveal : SceneMode.deck,
      body: _loading
          ? const OrnamentLoader(label: 'Unlocking the vault…')
          : _error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : isRevealed
                  ? _revealed()
                  : _locked(),
    );
  }

  Widget _locked() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text('🔒', style: TextStyle(fontSize: 64))
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .shakeX(hz: 1.2, amount: 2, duration: 2.seconds),
            const SizedBox(height: 10),
            Text('The vault opens in', style: DesignTokens.display(32)),
            const SizedBox(height: 18),
            FittedBox(child: CountdownTiles(seconds: _seconds, tileSize: 70)),
            const SizedBox(height: 24),
            const FrostedCard(
              child: Text(
                'When the clock strikes zero, every Secret Santa is unmasked. '
                'Until then, try guessing yours for bonus points!',
                textAlign: TextAlign.center,
                style: TextStyle(color: DesignTokens.creamText, height: 1.5),
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 500.ms),
    );
  }

  Widget _revealed() {
    final santa = _data?['mySanta'] as Map<String, dynamic>?;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              _unwrapped ? 'Your Secret Santa was…' : 'Tap the gift to unwrap the truth',
              textAlign: TextAlign.center,
              style: DesignTokens.display(30),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: () {
                if (_unwrap.isAnimating || _unwrapped) return;
                HapticFeedback.mediumImpact();
                _unwrap.forward();
              },
              child: AnimatedBuilder(
                animation: _unwrap,
                builder: (_, __) {
                  final t = _unwrap.value;
                  final shake = t < 0.6 ? sin(t * 80) * 0.1 * (t / 0.6) : 0.0;
                  final lift = Curves.easeOutBack.transform(((t - 0.6) / 0.4).clamp(0.0, 1.0));
                  return Transform.rotate(
                    angle: shake,
                    child: SizedBox(
                      width: 190,
                      height: 190,
                      child: CustomPaint(
                        painter: GiftBoxPainter(lidLift: lift, boxColor: const Color(0xFF1B8A5A)),
                      ),
                    ),
                  );
                },
              ),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true), target: _unwrapped ? 0 : 1)
                .scaleXY(begin: 1, end: 1.05, duration: 900.ms),
            const SizedBox(height: 16),
            if (_unwrapped) ...[
              ShaderMask(
                shaderCallback: (r) => DesignTokens.goldGradient.createShader(r),
                child: Text(
                  santa?['name'] as String? ?? 'A mystery elf',
                  textAlign: TextAlign.center,
                  style: DesignTokens.display(52, color: Colors.white),
                ),
              ).animate().scaleXY(begin: 0.2, end: 1, curve: Curves.elasticOut, duration: 1.seconds),
              if (santa?['category'] != null) ...[
                const SizedBox(height: 10),
                Tag(santa!['category'] as String, color: categoryColor(santa['category'] as String)),
              ],
              const SizedBox(height: 18),
              const Text(
                'Go thank them in person. Merry Christmas! 🎄',
                textAlign: TextAlign.center,
                style: TextStyle(color: DesignTokens.creamText, fontWeight: FontWeight.w600),
              ).animate().fadeIn(delay: 800.ms),
            ],
          ],
        ),
      ),
    );
  }
}
