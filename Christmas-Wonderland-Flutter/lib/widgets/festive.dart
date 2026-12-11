import 'dart:math';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';

// ─────────────────────────────────────────────────────────── page scaffold

/// Transparent page that sets the 3D scene mood, with a festive app bar and
/// a twinkling garland under it.
class FestiveScaffold extends StatelessWidget {
  final String? title;
  final SceneMode mode;
  final Widget body;
  final List<Widget>? actions;
  final bool garland;
  final Widget? bottomBar;

  const FestiveScaffold({
    super.key,
    this.title,
    required this.mode,
    required this.body,
    this.actions,
    this.garland = true,
    this.bottomBar,
  });

  @override
  Widget build(BuildContext context) {
    return SceneModeScope(
      mode: mode,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: title == null
            ? null
            : AppBar(title: Text(title!), actions: actions),
        bottomNavigationBar: bottomBar,
        body: SafeArea(
          bottom: bottomBar == null,
          child: Column(
            children: [
              if (garland) const FairyLightGarland(),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────── glass card

/// Frosted-glass card. Blur is on by default; switch it off for long lists.
class FrostedCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final bool blur;
  final double radius;

  const FrostedCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.accent,
    this.gradient,
    this.onTap,
    this.blur = true,
    this.radius = 24,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = (accent ?? DesignTokens.warmGold).withValues(alpha: 0.38);
    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: gradient ??
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.16),
                Colors.white.withValues(alpha: 0.05),
              ],
            ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: 1.1),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );

    if (onTap != null) {
      content = _Pressable(onTap: onTap!, child: content);
    }

    final shadowed = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          if (accent != null)
            BoxShadow(color: accent!.withValues(alpha: 0.18), blurRadius: 26),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: blur
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: ColoredBox(
                  color: const Color(0xFF0A1428).withValues(alpha: 0.35),
                  child: content,
                ),
              )
            : ColoredBox(
                color: const Color(0xFF0A1428).withValues(alpha: 0.55),
                child: content,
              ),
      ),
    );
    return shadowed;
  }
}

/// Springy press-scale feedback for any tappable surface.
class _Pressable extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;
  const _Pressable({required this.onTap, required this.child});

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.965 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class Pressable extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;
  const Pressable({super.key, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) => _Pressable(onTap: onTap, child: child);
}

// ─────────────────────────────────────────────────────────── buttons

/// Big candy-gradient button with a glow and a periodic shine sweep.
class GlowButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Gradient gradient;
  final double height;
  final bool loading;
  final Color foreground;
  final bool shine;

  const GlowButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.gradient = DesignTokens.redGradient,
    this.height = 56,
    this.loading = false,
    this.foreground = Colors.white,
    this.shine = true,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final glowColor = gradient.colors[gradient.colors.length ~/ 2];
    Widget face = Container(
      height: height,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(height / 2.4),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1),
        boxShadow: enabled
            ? [
                BoxShadow(color: glowColor.withValues(alpha: 0.55), blurRadius: 22, offset: const Offset(0, 8)),
              ]
            : null,
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: loading
          ? SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.6, color: foreground),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: foreground, size: 22),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foreground,
                      fontWeight: FontWeight.w700,
                      fontSize: 16.5,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
    );

    if (enabled && shine) {
      face = face
          .animate(onPlay: (c) => c.repeat())
          .shimmer(
            delay: 2400.ms,
            duration: 1300.ms,
            color: Colors.white.withValues(alpha: 0.45),
            angle: 0.6,
          );
    }

    return Opacity(
      opacity: enabled || loading ? 1 : 0.5,
      child: enabled ? _Pressable(onTap: onPressed!, child: face) : face,
    );
  }
}

// ─────────────────────────────────────────────────────────── small pieces

class PointsPill extends StatelessWidget {
  final int points;
  final VoidCallback? onTap;
  const PointsPill({super.key, required this.points, this.onTap});

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        gradient: DesignTokens.goldGradient,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(color: DesignTokens.warmGold.withValues(alpha: 0.5), blurRadius: 16),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, color: Color(0xFF6D3B00), size: 20),
          const SizedBox(width: 4),
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: 0, end: points),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text(
              '$v',
              style: const TextStyle(
                color: Color(0xFF4A2800),
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
    return onTap == null ? pill : _Pressable(onTap: onTap!, child: pill);
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final String? emoji;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.emoji, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
      child: Row(
        children: [
          if (emoji != null) ...[
            Text(emoji!, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
          ],
          Expanded(child: Text(text, style: DesignTokens.display(24, glow: false))),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Tag(this.text, {super.key, this.color = DesignTokens.warmGold, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

/// Category colours used on cards, avatars and tags.
Gradient categoryGradient(String category) {
  switch (category) {
    case 'Consultant':
      return DesignTokens.greenGradient;
    case 'Intern':
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFB388FF), Color(0xFF7C4DFF), Color(0xFF311B92)],
      );
    default:
      return DesignTokens.redGradient;
  }
}

Color categoryColor(String category) {
  switch (category) {
    case 'Consultant':
      return DesignTokens.mint;
    case 'Intern':
      return const Color(0xFFB388FF);
    default:
      return const Color(0xFFFF8A80);
  }
}

/// Initials inside a glossy Christmas bauble.
class OrnamentAvatar extends StatelessWidget {
  final String name;
  final double size;
  final Gradient? gradient;
  const OrnamentAvatar({super.key, required this.name, this.size = 72, this.gradient});

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 1.16,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            top: 0,
            child: Container(
              width: size * 0.26,
              height: size * 0.2,
              decoration: BoxDecoration(
                gradient: DesignTokens.goldGradient,
                borderRadius: BorderRadius.circular(size * 0.05),
              ),
            ),
          ),
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: gradient ?? DesignTokens.redGradient,
              boxShadow: [
                BoxShadow(
                  color: (gradient ?? DesignTokens.redGradient).colors[1].withValues(alpha: 0.6),
                  blurRadius: size * 0.35,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Specular highlight.
                Positioned(
                  top: size * 0.12,
                  left: size * 0.2,
                  child: Container(
                    width: size * 0.28,
                    height: size * 0.16,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(size),
                    ),
                  ),
                ),
                Text(
                  _initials,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: size * 0.34,
                    shadows: const [Shadow(color: Colors.black38, blurRadius: 4)],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────── progress

/// Animated candy-cane progress bar.
class CandyCaneProgress extends StatefulWidget {
  final double value;
  final double height;
  const CandyCaneProgress({super.key, required this.value, this.height = 16});

  @override
  State<CandyCaneProgress> createState() => _CandyCaneProgressState();
}

class _CandyCaneProgressState extends State<CandyCaneProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: widget.value.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 1400),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: _CandyPainter(v, _c.value),
        ),
      ),
    );
  }
}

class _CandyPainter extends CustomPainter {
  final double value;
  final double shift;
  _CandyPainter(this.value, this.shift);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    final track = RRect.fromRectAndRadius(Offset.zero & size, r);
    canvas.drawRRect(track, Paint()..color = Colors.white.withValues(alpha: 0.1));
    if (value <= 0) return;
    final fillRect = Rect.fromLTWH(0, 0, max(size.height, size.width * value), size.height);
    final fill = RRect.fromRectAndRadius(fillRect, r);
    canvas.save();
    canvas.clipRRect(fill);
    canvas.drawRect(fillRect, Paint()..color = Colors.white);
    final stripe = Paint()..color = DesignTokens.christmasRed;
    final w = size.height * 1.1;
    for (double x = -w * 2 + shift * w * 2; x < fillRect.width + w; x += w * 2) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + w, size.height)
        ..lineTo(x + w * 2, 0)
        ..lineTo(x + w, 0)
        ..close();
      canvas.drawPath(path, stripe);
    }
    // Glossy highlight.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, fillRect.width, size.height * 0.42),
      Paint()..color = Colors.white.withValues(alpha: 0.28),
    );
    canvas.restore();
    canvas.drawRRect(
      fill,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.6),
    );
  }

  @override
  bool shouldRepaint(covariant _CandyPainter old) => old.value != value || old.shift != shift;
}

/// Days / hours / minutes / seconds tiles that flip as they change.
class CountdownTiles extends StatelessWidget {
  final int seconds;
  final double tileSize;
  const CountdownTiles({super.key, required this.seconds, this.tileSize = 62});

  @override
  Widget build(BuildContext context) {
    final s = max(0, seconds);
    final parts = [
      (s ~/ 86400, 'DAYS'),
      ((s % 86400) ~/ 3600, 'HRS'),
      ((s % 3600) ~/ 60, 'MIN'),
      (s % 60, 'SEC'),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final (value, label) in parts)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Column(
              children: [
                Container(
                  width: tileSize,
                  height: tileSize * 1.08,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF2A1A3E), Color(0xFF13203A)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: DesignTokens.warmGold.withValues(alpha: 0.45)),
                    boxShadow: [
                      BoxShadow(color: DesignTokens.warmGold.withValues(alpha: 0.15), blurRadius: 14),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 420),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, -0.35), end: Offset.zero).animate(anim),
                        child: child,
                      ),
                    ),
                    child: Text(
                      value.toString().padLeft(2, '0'),
                      key: ValueKey(value),
                      style: TextStyle(
                        fontSize: tileSize * 0.44,
                        fontWeight: FontWeight.w700,
                        color: DesignTokens.creamText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.warmGold,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────── states

class OrnamentLoader extends StatelessWidget {
  final String? label;
  const OrnamentLoader({super.key, this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🎄', style: TextStyle(fontSize: 46))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scaleXY(begin: 0.9, end: 1.08, duration: 700.ms, curve: Curves.easeInOut)
              .rotate(begin: -0.03, end: 0.03, duration: 700.ms),
          const SizedBox(height: 14),
          Text(
            label ?? 'Elves are fetching…',
            style: const TextStyle(color: DesignTokens.mutedText, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String emoji;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.emoji,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: FrostedCard(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 58))
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .moveY(begin: -4, end: 4, duration: 1600.ms, curve: Curves.easeInOut),
              const SizedBox(height: 12),
              Text(title, textAlign: TextAlign.center, style: DesignTokens.display(28)),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: DesignTokens.mutedText, height: 1.45),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 20),
                GlowButton(label: actionLabel!, onPressed: onAction, height: 50),
              ],
            ],
          ),
        ),
      ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.06),
    );
  }
}

class ErrorRetry extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorRetry({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => EmptyState(
        emoji: '🌨️',
        title: 'Lost in the blizzard',
        message: message,
        actionLabel: 'Try again',
        onAction: onRetry,
      );
}

// ─────────────────────────────────────────────────────────── rewards

/// Floating "+25 ✨" reward that rises and fades, plus fireworks in the 3D scene.
void celebratePoints(BuildContext context, WidgetRef ref, int points, {String? label}) {
  if (points <= 0) return;
  HapticFeedback.mediumImpact();
  ref.read(sceneProvider.notifier).burst(points >= 25 ? 5 : 3);
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('+$points', style: DesignTokens.display(72, color: DesignTokens.warmGold)),
            if (label != null)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xE6101D33),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: DesignTokens.warmGold.withValues(alpha: 0.5)),
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: DesignTokens.creamText,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.none,
                    fontSize: 15,
                  ),
                ),
              ),
          ],
        )
            .animate(onComplete: (_) => entry.remove())
            .scaleXY(begin: 0.4, end: 1.0, duration: 450.ms, curve: Curves.elasticOut)
            .fadeIn(duration: 200.ms)
            .then(delay: 900.ms)
            .moveY(end: -120, duration: 700.ms, curve: Curves.easeIn)
            .fadeOut(duration: 700.ms),
      ),
    ),
  );
  overlay.insert(entry);
}

void showFestiveSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Text(error ? '❄️' : '✨', style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: error ? const Color(0xF0601420) : null,
      ),
    );
}

// ─────────────────────────────────────────────────────────── garland

class FairyLightGarland extends StatefulWidget {
  const FairyLightGarland({super.key});

  @override
  State<FairyLightGarland> createState() => _FairyLightGarlandState();
}

class _FairyLightGarlandState extends State<FairyLightGarland>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 20,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(painter: _GarlandPainter(_c.value)),
      ),
    );
  }
}

class _GarlandPainter extends CustomPainter {
  final double progress;
  _GarlandPainter(this.progress);

  static const _colors = [
    DesignTokens.christmasRed,
    DesignTokens.warmGold,
    Color(0xFF4CAF50),
    Color(0xFF64B5F6),
    Color(0xFFFF80AB),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const bulbs = 16;
    final step = size.width / bulbs;
    final wire = Path()..moveTo(0, 3);
    for (int i = 0; i < bulbs; i++) {
      wire.quadraticBezierTo(i * step + step * 0.5, 13, (i + 1) * step, 3);
    }
    canvas.drawPath(
      wire,
      Paint()
        ..color = Colors.white24
        ..strokeWidth = 1.1
        ..style = PaintingStyle.stroke,
    );
    for (int i = 0; i < bulbs; i++) {
      final c = Offset(i * step + step * 0.5, 10);
      final glow = 0.45 + 0.55 * (0.5 + 0.5 * sin(progress * 2 * pi * 2 + i * 1.7));
      final color = _colors[i % _colors.length];
      canvas.drawCircle(
        c,
        7,
        Paint()
          ..color = color.withValues(alpha: glow * 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(c, 3.4, Paint()..color = color.withValues(alpha: glow));
    }
  }

  @override
  bool shouldRepaint(covariant _GarlandPainter old) => old.progress != progress;
}
