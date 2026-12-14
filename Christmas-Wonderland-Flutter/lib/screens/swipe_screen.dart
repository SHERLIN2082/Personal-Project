import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/participant.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../services/api_client.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';
import 'celebration_screen.dart';

class SwipeScreen extends ConsumerStatefulWidget {
  const SwipeScreen({super.key});

  @override
  ConsumerState<SwipeScreen> createState() => _SwipeScreenState();
}

class _SwipeScreenState extends ConsumerState<SwipeScreen> {
  final CardSwiperController _swiperController = CardSwiperController();
  List<Participant> _cards = [];
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  int _deckSeed = 0;

  @override
  void initState() {
    super.initState();
    _loadAvailable();
  }

  @override
  void dispose() {
    _swiperController.dispose();
    super.dispose();
  }

  Future<void> _loadAvailable() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(apiClientProvider).getAvailablePicks();
      if (!mounted) return;
      setState(() {
        _cards = list;
        _deckSeed++;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'The elves couldn\'t bring out the gifts. Please retry.';
        _loading = false;
      });
    }
  }

  void _shuffleDeck() {
    HapticFeedback.selectionClick();
    setState(() {
      _cards.shuffle(Random());
      _deckSeed++;
    });
  }

  Future<bool> _confirmAndPick(Participant target, int displayNumber) async {
    if (_submitting) return false;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => RibbonHoldDialog(targetName: 'Mystery Gift #$displayNumber'),
    );
    if (confirmed != true) return false;

    setState(() => _submitting = true);
    try {
      final picked = await ref.read(apiClientProvider).createPick(target.id);
      if (!mounted) return false;
      HapticFeedback.heavyImpact();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => CelebrationScreen(chosenPerson: picked)),
      );
      return true;
    } on PickConflictException catch (e) {
      _showFriendlyError(e.message);
      await _loadAvailable();
      return false;
    } on PickValidationException catch (e) {
      _showFriendlyError(e.message);
      await _loadAvailable();
      return false;
    } on NetworkException catch (e) {
      _showFriendlyError(e.message);
      return false;
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showFriendlyError(String message) {
    if (mounted) showFestiveSnack(context, message, error: true);
  }

  @override
  Widget build(BuildContext context) {
    return FestiveScaffold(
      title: 'Elf\'s Choice',
      mode: SceneMode.deck,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const OrnamentLoader(label: 'The elves are wrapping the gifts…');
    if (_error != null) return ErrorRetry(message: _error!, onRetry: _loadAvailable);

    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: _ElfIntro(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Tag(
                '${_cards.length} ${_cards.length == 1 ? 'gift' : 'gifts'} waiting to be picked',
                icon: Icons.redeem_rounded,
              ),
              TextButton.icon(
                onPressed: _cards.length > 1 && !_submitting ? _shuffleDeck : null,
                style: TextButton.styleFrom(foregroundColor: DesignTokens.warmGold),
                icon: const Icon(Icons.shuffle_rounded, size: 18),
                label: const Text('Shuffle the Deck'),
              ),
            ],
          ),
        ),
        if (_cards.isEmpty)
          const Expanded(
            child: EmptyState(
              emoji: '🎄',
              title: 'Nothing under the tree',
              message: 'Every gift has been picked. The elves are all out of wrapping paper!',
            ),
          )
        else
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
              child: CardSwiper(
                key: ValueKey('deck_$_deckSeed'),
                controller: _swiperController,
                cardsCount: _cards.length,
                numberOfCardsDisplayed: min(3, _cards.length),
                backCardOffset: const Offset(0, 34),
                scale: 0.92,
                isLoop: true,
                allowedSwipeDirection: const AllowedSwipeDirection.only(left: true, right: true),
                onSwipe: (previousIndex, currentIndex, direction) async {
                  if (direction == CardSwiperDirection.right) {
                    return _confirmAndPick(_cards[previousIndex], previousIndex + 1);
                  }
                  HapticFeedback.lightImpact();
                  return true;
                },
                cardBuilder: (context, index, dx, __) => OrnamentCard(
                  number: index + 1,
                  dragPercent: dx.toDouble(),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 16),
          child: Row(
            children: [
              Expanded(
                child: GlowButton(
                  label: 'Skip',
                  icon: Icons.close_rounded,
                  height: 54,
                  shine: false,
                  gradient: LinearGradient(colors: [
                    Colors.white.withValues(alpha: 0.22),
                    Colors.white.withValues(alpha: 0.12),
                    Colors.white.withValues(alpha: 0.06),
                  ]),
                  onPressed: _submitting || _cards.isEmpty
                      ? null
                      : () => _swiperController.swipe(CardSwiperDirection.left),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: GlowButton(
                  label: 'Choose',
                  icon: Icons.favorite_rounded,
                  height: 54,
                  gradient: DesignTokens.greenGradient,
                  loading: _submitting,
                  onPressed: _submitting || _cards.isEmpty
                      ? null
                      : () => _swiperController.swipe(CardSwiperDirection.right),
                ),
              ),
            ],
          ),
        ),
        const Text(
          'Swipe left to skip · swipe right to choose',
          style: TextStyle(color: Colors.white54, fontSize: 12.5),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// The elf mascot who hosts the draw.
class _ElfIntro extends StatelessWidget {
  const _ElfIntro();

  @override
  Widget build(BuildContext context) {
    return FrostedCard(
      accent: DesignTokens.mint,
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: DesignTokens.greenGradient,
              border: Border.all(color: DesignTokens.warmGold, width: 2),
              boxShadow: [
                BoxShadow(color: DesignTokens.mint.withValues(alpha: 0.35), blurRadius: 14),
              ],
            ),
            child: const Text('🧝', style: TextStyle(fontSize: 30)),
          )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.05, end: 0.05, duration: 1400.ms, curve: Curves.easeInOut),
          const SizedBox(width: 12),
          const Expanded(
            child: Text.rich(
              TextSpan(
                style: TextStyle(fontSize: 13, height: 1.4),
                children: [
                  TextSpan(
                    text: 'Psst! I wrapped everyone in the same paper. ',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text: 'Skip the gifts you\'re not sure about and Choose when one feels right. '
                        'Your pick stays our secret.',
                    style: TextStyle(color: DesignTokens.mutedText),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1);
  }
}

/// A mystery gift card: wrapped present with a foil shimmer. The person's
/// identity stays hidden until the ribbon is untied.
class OrnamentCard extends StatelessWidget {
  final int number;
  final double dragPercent;

  const OrnamentCard({
    super.key,
    required this.number,
    this.dragPercent = 0,
  });

  @override
  Widget build(BuildContext context) {
    const gradient = DesignTokens.redGradient;
    final skip = (-dragPercent / 100).clamp(0.0, 1.0);
    final choose = (dragPercent / 100).clamp(0.0, 1.0);

    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: DesignTokens.warmGold, width: 2),
        boxShadow: [
          BoxShadow(color: gradient.colors[1].withValues(alpha: 0.55), blurRadius: 30, offset: const Offset(0, 14)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _WrappingPaperPainter()),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 8),
                const SizedBox(width: 150, height: 150, child: CustomPaint(painter: GiftBoxPainter()))
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .moveY(begin: -4, end: 4, duration: 1800.ms, curve: Curves.easeInOut),
                const SizedBox(height: 20),
                Text('Mystery Gift', style: DesignTokens.display(36, color: Colors.white)),
                Text(
                  '#$number',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.warmGold,
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
            // Holographic foil sweep.
            IgnorePointer(
              child: Container(color: Colors.transparent)
                  .animate(onPlay: (c) => c.repeat())
                  .shimmer(
                    duration: 2600.ms,
                    delay: 800.ms,
                    color: Colors.white.withValues(alpha: 0.22),
                    angle: 0.9,
                  ),
            ),
            if (skip > 0.05) _Stamp(text: 'SKIP', color: Colors.white, opacity: skip, angle: 0.25, left: false),
            if (choose > 0.05)
              _Stamp(text: 'CHOOSE', color: DesignTokens.mint, opacity: choose, angle: -0.25, left: true),
          ],
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  final String text;
  final Color color;
  final double opacity;
  final double angle;
  final bool left;
  const _Stamp({
    required this.text,
    required this.color,
    required this.opacity,
    required this.angle,
    required this.left,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 36,
      left: left ? 24 : null,
      right: left ? null : 24,
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: angle,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: color, width: 3),
              borderRadius: BorderRadius.circular(12),
              color: Colors.black26,
            ),
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: 3),
            ),
          ),
        ),
      ),
    );
  }
}

class _WrappingPaperPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rng = Random(7);
    final star = Paint()..color = Colors.white.withValues(alpha: 0.09);
    for (int i = 0; i < 26; i++) {
      final c = Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height);
      final r = 4 + rng.nextDouble() * 7;
      final path = Path();
      for (int k = 0; k < 10; k++) {
        final rad = k.isEven ? r : r * 0.45;
        final a = k * pi / 5 - pi / 2;
        final p = c + Offset(cos(a) * rad, sin(a) * rad);
        k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path..close(), star);
    }
    // Ribbon bands across the whole card.
    final ribbon = Paint()..color = DesignTokens.warmGold.withValues(alpha: 0.22);
    canvas.drawRect(Rect.fromLTWH(size.width / 2 - 14, 0, 28, size.height), ribbon);
    canvas.drawRect(Rect.fromLTWH(0, size.height * 0.36 - 14, size.width, 28), ribbon);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A wrapped present with a bow. [lidLift] (0–1) opens the box.
class GiftBoxPainter extends CustomPainter {
  final double lidLift;
  final Color boxColor;
  const GiftBoxPainter({this.lidLift = 0, this.boxColor = const Color(0xFFFFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.14, h * 0.42, w * 0.72, h * 0.52), const Radius.circular(10));
    final gold = Paint()..color = DesignTokens.warmGold;
    final boxPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [boxColor.withValues(alpha: 0.95), boxColor.withValues(alpha: 0.7)],
      ).createShader(body.outerRect);

    // Glow from inside when the lid lifts.
    if (lidLift > 0) {
      canvas.drawCircle(
        Offset(w / 2, h * 0.42),
        w * 0.55 * lidLift,
        Paint()
          ..color = DesignTokens.warmGold.withValues(alpha: 0.55 * lidLift)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
      );
    }

    canvas.drawRRect(body, boxPaint);
    canvas.drawRect(Rect.fromLTWH(w * 0.45, h * 0.42, w * 0.1, h * 0.52), gold);

    canvas.save();
    canvas.translate(0, -h * 0.35 * lidLift);
    canvas.rotate(-0.25 * lidLift);
    final lid = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.08, h * 0.3, w * 0.84, h * 0.15), const Radius.circular(8));
    canvas.drawRRect(lid, boxPaint);
    canvas.drawRect(Rect.fromLTWH(w * 0.45, h * 0.3, w * 0.1, h * 0.15), gold);
    // Bow loops.
    final bow = Paint()
      ..color = DesignTokens.warmGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.05
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.38, h * 0.22), width: w * 0.24, height: h * 0.14), bow);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.62, h * 0.22), width: w * 0.24, height: h * 0.14), bow);
    canvas.drawCircle(Offset(w / 2, h * 0.27), w * 0.05, gold);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GiftBoxPainter old) => old.lidLift != lidLift || old.boxColor != boxColor;
}

/// "Hold the ribbon" confirmation: the pick only goes through after a
/// deliberate 1.5s press, so nobody picks by accident.
class RibbonHoldDialog extends StatefulWidget {
  final String targetName;
  const RibbonHoldDialog({super.key, required this.targetName});

  @override
  State<RibbonHoldDialog> createState() => _RibbonHoldDialogState();
}

class _RibbonHoldDialogState extends State<RibbonHoldDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _hold;
  int _lastTick = 0;

  @override
  void initState() {
    super.initState();
    _hold = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))
      ..addListener(() {
        // Little haptic ticks while the ribbon loosens.
        final tick = (_hold.value * 5).floor();
        if (tick > _lastTick) HapticFeedback.selectionClick();
        _lastTick = tick;
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          HapticFeedback.heavyImpact();
          Navigator.of(context).pop(true);
        }
      });
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Choose ${widget.targetName}?', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('This is final. You cannot change it.', textAlign: TextAlign.center),
          const SizedBox(height: 22),
          GestureDetector(
            onTapDown: (_) => _hold.forward(),
            onTapUp: (_) {
              if (_hold.status != AnimationStatus.completed) _hold.reverse();
            },
            onTapCancel: () => _hold.reverse(),
            child: AnimatedBuilder(
              animation: _hold,
              builder: (context, _) {
                final v = _hold.value;
                return Column(
                  children: [
                    SizedBox(
                      width: 128,
                      height: 128,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 128,
                            height: 128,
                            child: CircularProgressIndicator(
                              value: v,
                              strokeWidth: 7,
                              backgroundColor: Colors.white12,
                              color: Color.lerp(DesignTokens.christmasRed, DesignTokens.warmGold, v),
                              strokeCap: StrokeCap.round,
                            ),
                          ),
                          Transform.scale(
                            scale: 1 + v * 0.15,
                            child: Transform.rotate(
                              angle: sin(v * pi * 8) * 0.08 * v,
                              child: SizedBox(
                                width: 84,
                                height: 84,
                                child: CustomPaint(painter: GiftBoxPainter(lidLift: v * 0.35)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      v > 0 ? 'Untying… keep holding!' : 'Press & hold the ribbon',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: DesignTokens.warmGold),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
