import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../services/api_client.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';

/// 24 doors, one per December day. Today's door glows; open it for a
/// surprise handful of points.
class AdventCalendarScreen extends ConsumerStatefulWidget {
  const AdventCalendarScreen({super.key});

  @override
  ConsumerState<AdventCalendarScreen> createState() => _AdventCalendarScreenState();
}

class _AdventCalendarScreenState extends ConsumerState<AdventCalendarScreen> {
  bool _loading = true;
  String? _error;
  bool _opening = false;
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _data.isEmpty;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).getAdvent();
      if (!mounted) return;
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'The calendar is snowed in. Try again.';
        });
      }
    }
  }

  Future<void> _openToday() async {
    if (_opening) return;
    setState(() => _opening = true);
    HapticFeedback.mediumImpact();
    try {
      final res = await ref.read(apiClientProvider).openAdventDoor();
      if (!mounted) return;
      final pts = (res['pointsAwarded'] as num?)?.toInt() ?? 0;
      // Let the flip play before the reward lands.
      await Future.delayed(const Duration(milliseconds: 650));
      if (!mounted) return;
      celebratePoints(context, ref, pts, label: res['message'] as String? ?? 'Ho ho ho!');
      await _load();
    } on NetworkException catch (e) {
      if (mounted) showFestiveSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FestiveScaffold(
      title: 'Advent Calendar',
      mode: SceneMode.games,
      body: _loading
          ? const OrnamentLoader(label: 'Counting down the days…')
          : _error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : _grid(),
    );
  }

  Widget _grid() {
    final days = (_data['days'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    final total = (_data['totalPoints'] as num?)?.toInt() ?? 0;
    final active = _data['isActive'] == true;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      children: [
        FrostedCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Text('🎄', style: TextStyle(fontSize: 30)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  active
                      ? 'One door a day until Christmas Eve. Missed doors stay shut, so come back daily!'
                      : 'The calendar runs from 1 to 24 December. See you then!',
                  style: const TextStyle(height: 1.4, fontSize: 13.5),
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  Text('$total', style: DesignTokens.display(28, color: DesignTokens.warmGold, glow: false)),
                  const Text('pts won', style: TextStyle(color: DesignTokens.mutedText, fontSize: 11)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: days.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.82,
          ),
          itemBuilder: (_, i) {
            final d = days[i];
            return _Door(
              day: (d['day'] as num).toInt(),
              state: d['state'] as String? ?? 'locked',
              points: (d['points'] as num?)?.toInt(),
              busy: _opening && d['state'] == 'today',
              onOpen: d['state'] == 'today' ? _openToday : null,
            ).animate().fadeIn(delay: (25 * i).ms).scaleXY(begin: 0.85, end: 1, curve: Curves.easeOutBack);
          },
        ),
      ],
    );
  }
}

class _Door extends StatelessWidget {
  final int day;
  final String state; // opened | today | missed | locked
  final int? points;
  final bool busy;
  final VoidCallback? onOpen;

  const _Door({
    required this.day,
    required this.state,
    this.points,
    this.busy = false,
    this.onOpen,
  });

  static const _gifts = ['🍪', '🧦', '🎀', '⛄', '🦌', '🔔', '🕯️', '🍫', '🧸', '🎶', '🌟', '🍭'];

  @override
  Widget build(BuildContext context) {
    final gradients = [DesignTokens.redGradient, DesignTokens.greenGradient, DesignTokens.iceGradient];
    final front = Container(
      decoration: BoxDecoration(
        gradient: state == 'locked' || state == 'missed'
            ? const LinearGradient(colors: [Color(0xFF1E2A44), Color(0xFF111A2E)])
            : gradients[day % 3],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: state == 'today' ? Colors.white : DesignTokens.warmGold.withValues(alpha: 0.35),
          width: state == 'today' ? 2 : 1,
        ),
        boxShadow: state == 'today'
            ? [BoxShadow(color: DesignTokens.warmGold.withValues(alpha: 0.7), blurRadius: 20)]
            : null,
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$day',
            style: DesignTokens.display(30, color: state == 'locked' || state == 'missed' ? Colors.white38 : Colors.white),
          ),
          if (state == 'locked') const Text('❄️', style: TextStyle(fontSize: 14)),
          if (state == 'missed') const Text('💤', style: TextStyle(fontSize: 14)),
          if (state == 'today')
            busy
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('OPEN', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, letterSpacing: 1.4)),
        ],
      ),
    );

    final inside = Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DesignTokens.warmGold, width: 1.4),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(_gifts[day % _gifts.length], style: const TextStyle(fontSize: 26)),
          Text(
            '+${points ?? 0}',
            style: const TextStyle(color: DesignTokens.berry, fontWeight: FontWeight.w700, fontSize: 14),
          ),
        ],
      ),
    );

    Widget door;
    if (state == 'opened') {
      door = inside;
    } else if (busy) {
      // Swing the door open around its left hinge.
      door = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
        builder: (_, t, __) => Stack(
          children: [
            Positioned.fill(child: inside),
            Positioned.fill(
              child: Transform(
                alignment: Alignment.centerLeft,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.002)
                  ..rotateY(-t * pi * 0.6),
                child: Opacity(opacity: 1 - t * 0.6, child: front),
              ),
            ),
          ],
        ),
      );
    } else {
      door = front;
    }

    if (state == 'today' && !busy) {
      door = door
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .scaleXY(begin: 1, end: 1.06, duration: 800.ms, curve: Curves.easeInOut)
          .shimmer(duration: 1600.ms, color: Colors.white54);
    }

    return onOpen == null ? door : Pressable(onTap: onOpen!, child: door);
  }
}
