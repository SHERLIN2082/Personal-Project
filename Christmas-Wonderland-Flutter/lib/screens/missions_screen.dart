import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../services/api_client.dart';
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
  int? _completingTask;
  List<Map<String, dynamic>> _missions = [];
  List<Map<String, dynamic>> _tasks = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _missions.isEmpty && _tasks.isEmpty;
      _error = null;
    });
    final api = ref.read(apiClientProvider);
    try {
      // Tasks are optional: a failure there shouldn't hide the missions.
      final results = await Future.wait([
        api.getTodayMissions(),
        api.getMyTasks().catchError((_) => <Map<String, dynamic>>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _missions = results[0];
        _tasks = results[1];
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

  Future<void> _completeTask(Map<String, dynamic> t) async {
    setState(() => _completingTask = t['id'] as int);
    try {
      final pts = await ref.read(apiClientProvider).completeTask(t['id'] as int);
      if (!mounted) return;
      if (pts > 0) {
        celebratePoints(context, ref, pts, label: 'Task complete!');
      } else {
        showFestiveSnack(context, 'Task marked as done. ✅');
      }
      await _load();
    } on NetworkException catch (e) {
      if (mounted) showFestiveSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _completingTask = null);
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
    if (_missions.isEmpty && _tasks.isEmpty) {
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
    final tasksDone = _tasks.where((t) => t['done'] == true).length;

    return RefreshIndicator(
      onRefresh: _load,
      color: DesignTokens.warmGold,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
        children: [
          Text('Missions & Tasks', style: DesignTokens.display(38)),
          const SizedBox(height: 4),
          const Text(
            'Tasks from your admins, plus a new act of Christmas cheer every day.',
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
          if (_tasks.isNotEmpty) ...[
            SectionTitle(
              'Your tasks',
              emoji: '📋',
              trailing: Text(
                '$tasksDone/${_tasks.length} done',
                style: const TextStyle(color: DesignTokens.mutedText, fontWeight: FontWeight.w700),
              ),
            ),
            for (var i = 0; i < _tasks.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _TaskCard(
                  task: _tasks[i],
                  busy: _completingTask == _tasks[i]['id'],
                  onComplete: _completingTask == null ? () => _completeTask(_tasks[i]) : null,
                ),
              ).animate().fadeIn(delay: (60 * i).ms).slideY(begin: 0.06),
          ],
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

/// A task assigned by an admin.
class _TaskCard extends StatelessWidget {
  final Map<String, dynamic> task;
  final bool busy;
  final VoidCallback? onComplete;

  const _TaskCard({required this.task, required this.busy, required this.onComplete});

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static String _date(String iso) {
    final d = DateTime.parse(iso).toLocal();
    return '${d.day} ${_months[d.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final done = task['done'] == true;
    final overdue = task['overdue'] == true;
    final due = task['dueAt'] as String?;
    final points = (task['pointsReward'] as num?)?.toInt() ?? 0;
    final description = (task['description'] as String?) ?? '';

    return FrostedCard(
      accent: done ? DesignTokens.mint : (overdue ? DesignTokens.christmasRed : DesignTokens.ice),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  task['title'] as String? ?? '',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16.5,
                    decoration: done ? TextDecoration.lineThrough : null,
                    color: done ? DesignTokens.mutedText : DesignTokens.creamText,
                  ),
                ),
              ),
              if (points > 0) Tag('+$points pts', icon: Icons.star_rounded),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            task['fromSanta'] == true ? '🎅 From your Secret Santa' : '📣 From the organisers',
            style: TextStyle(
              color: task['fromSanta'] == true ? DesignTokens.warmGold : DesignTokens.ice,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(description, style: const TextStyle(color: DesignTokens.mutedText, height: 1.4)),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: due == null
                    ? const SizedBox.shrink()
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Tag(
                            overdue ? 'Overdue · ${_date(due)}' : 'Due ${_date(due)}',
                            color: overdue ? DesignTokens.christmasRed : DesignTokens.ice,
                            icon: Icons.event_rounded,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              if (done)
                const Row(
                  children: [
                    Icon(Icons.check_circle_rounded, color: DesignTokens.mint, size: 20),
                    SizedBox(width: 6),
                    Text('Done', style: TextStyle(color: DesignTokens.mint, fontWeight: FontWeight.w700)),
                  ],
                )
              else
                SizedBox(
                  height: 40,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      minimumSize: const Size(0, 40),
                      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    onPressed: busy ? null : onComplete,
                    icon: busy
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.task_alt_rounded, size: 18),
                    label: const Text('Mark done'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
