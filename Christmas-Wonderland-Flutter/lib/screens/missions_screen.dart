import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';

class MissionsScreen extends ConsumerStatefulWidget {
  const MissionsScreen({super.key});

  @override
  ConsumerState<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends ConsumerState<MissionsScreen> {
  bool _loading = true;
  String? _error;
  int? _completing;
  List<Map<String, dynamic>> _missions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _missions.isEmpty;
      _error = null;
    });
    try {
      final list = await ref.read(apiClientProvider).getTodayMissions();
      if (!mounted) return;
      setState(() {
        _missions = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Couldn\'t load today\'s missions.';
        });
      }
    }
  }

  Future<void> _complete(Map<String, dynamic> m) async {
    setState(() => _completing = m['id'] as int);
    try {
      final pts = await ref.read(apiClientProvider).completeMission(m['id'] as int);
      if (!mounted) return;
      celebratePoints(context, ref, pts, label: 'Mission complete!');
      await _load();
    } catch (_) {
      if (mounted) showFestiveSnack(context, 'Couldn\'t complete that mission.', error: true);
    } finally {
      if (mounted) setState(() => _completing = null);
    }
  }

  bool _isToday(Map<String, dynamic> m) => m['isToday'] == true;
  bool _isDone(Map<String, dynamic> m) => m['status'] == 'Rewarded';

  @override
  Widget build(BuildContext context) {
    return SceneModeScope(
      mode: SceneMode.games,
      child: SafeArea(bottom: false, child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const OrnamentLoader(label: 'Elves are writing missions…');
    if (_error != null) return ErrorRetry(message: _error!, onRetry: _load);
    if (_missions.isEmpty) {
      return const EmptyState(
        emoji: '🚀',
        title: 'All quiet at the Pole',
        message: 'No missions right now. Check back tomorrow for a new one!',
      );
    }

    final today = _missions.where(_isToday).toList();
    final past = _missions.where((m) => !_isToday(m)).toList();
    final done = _missions.where(_isDone).length;
    final earned = _missions.where(_isDone).fold<int>(0, (sum, m) => sum + ((m['pointsReward'] as num?)?.toInt() ?? 0));

    return RefreshIndicator(
      onRefresh: _load,
      color: DesignTokens.warmGold,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
        children: [
          Text('Daily Missions', style: DesignTokens.display(38)),
          const SizedBox(height: 4),
          const Text(
            'A new act of Christmas cheer every day.',
            style: TextStyle(color: DesignTokens.mutedText, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
          FrostedCard(
            child: Row(
              children: [
                _Stat(value: '$done', label: 'completed', emoji: '✅'),
                Container(width: 1, height: 40, color: Colors.white12),
                _Stat(value: '$earned', label: 'points earned', emoji: '⭐'),
                Container(width: 1, height: 40, color: Colors.white12),
                _Stat(value: '${_missions.length}', label: 'missions', emoji: '🗺️'),
              ],
            ),
          ).animate().fadeIn().slideY(begin: 0.08),
          if (today.isNotEmpty) ...[
            const SectionTitle('Today', emoji: '🌟'),
            for (final m in today)
              _TodayMission(
                mission: m,
                done: _isDone(m),
                busy: _completing == m['id'],
                onComplete: () => _complete(m),
              ).animate().fadeIn(delay: 120.ms).scaleXY(begin: 0.95, end: 1, curve: Curves.easeOutBack),
          ],
          if (past.isNotEmpty) ...[
            const SectionTitle('Earlier', emoji: '📜'),
            for (var i = 0; i < past.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FrostedCard(
                  blur: false,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Text(_categoryEmoji(past[i]['category'] as String?), style: const TextStyle(fontSize: 26)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(past[i]['title'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(
                              past[i]['assignedDate'] as String? ?? '',
                              style: const TextStyle(color: Colors.white54, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      if (_isDone(past[i]))
                        const Icon(Icons.check_circle_rounded, color: DesignTokens.mint)
                      else
                        TextButton(
                          onPressed: _completing == null ? () => _complete(past[i]) : null,
                          child: Text('+${past[i]['pointsReward']}'),
                        ),
                    ],
                  ),
                ),
              ).animate().fadeIn(delay: (60 * i + 200).ms).slideX(begin: 0.05),
          ],
        ],
      ),
    );
  }
}

String _categoryEmoji(String? category) {
  final c = (category ?? '').toLowerCase();
  if (c.contains('kind')) return '💖';
  if (c.contains('social') || c.contains('team')) return '🤝';
  if (c.contains('creative') || c.contains('craft')) return '🎨';
  if (c.contains('fun') || c.contains('game')) return '🎲';
  if (c.contains('well') || c.contains('health')) return '🧘';
  return '🎯';
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final String emoji;
  const _Stat({required this.value, required this.label, required this.emoji});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text('$emoji $value', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12)),
        ],
      ),
    );
  }
}

class _TodayMission extends StatelessWidget {
  final Map<String, dynamic> mission;
  final bool done;
  final bool busy;
  final VoidCallback onComplete;

  const _TodayMission({
    required this.mission,
    required this.done,
    required this.busy,
    required this.onComplete,
  });

  @override
  Widget build(BuildContext context) {
    return FrostedCard(
      accent: done ? DesignTokens.mint : DesignTokens.warmGold,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(_categoryEmoji(mission['category'] as String?), style: const TextStyle(fontSize: 40))
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .moveY(begin: 0, end: -4, duration: 1.seconds),
              const Spacer(),
              Tag(mission['category'] as String? ?? 'Mission', color: DesignTokens.ice),
              const SizedBox(width: 6),
              Tag('+${mission['pointsReward']} pts', icon: Icons.star_rounded),
            ],
          ),
          const SizedBox(height: 12),
          Text(mission['title'] as String? ?? '', style: DesignTokens.display(28, glow: false)),
          const SizedBox(height: 6),
          Text(
            mission['description'] as String? ?? '',
            style: const TextStyle(color: DesignTokens.creamText, height: 1.45, fontSize: 14.5),
          ),
          const SizedBox(height: 16),
          if (done)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: DesignTokens.mint.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: DesignTokens.mint.withValues(alpha: 0.5)),
              ),
              alignment: Alignment.center,
              child: const Text(
                '✅  Mission accomplished!',
                style: TextStyle(color: DesignTokens.mint, fontWeight: FontWeight.w700),
              ),
            )
          else
            GlowButton(
              label: 'I did it!',
              icon: Icons.task_alt_rounded,
              gradient: DesignTokens.greenGradient,
              loading: busy,
              onPressed: onComplete,
            ),
        ],
      ),
    );
  }
}
