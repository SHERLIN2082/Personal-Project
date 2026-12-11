import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';

class HallOfFameScreen extends ConsumerStatefulWidget {
  const HallOfFameScreen({super.key});

  @override
  ConsumerState<HallOfFameScreen> createState() => _HallOfFameScreenState();
}

class _HallOfFameScreenState extends ConsumerState<HallOfFameScreen> {
  bool _loading = true;
  String? _error;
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
      final res = await ref.read(apiClientProvider).getHallOfFame();
      if (!mounted) return;
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Couldn\'t load the Hall of Fame.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FestiveScaffold(
      title: 'Hall of Fame',
      mode: SceneMode.games,
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) return const OrnamentLoader(label: 'Polishing the trophies…');
    if (_error != null) return ErrorRetry(message: _error!, onRetry: _load);

    final leaders = (_data['leaderboard'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final badges =
        (_data['badges'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    final me = _data['me'] as Map<String, dynamic>?;
    final podium = leaders.take(3).toList();
    final rest = leaders.skip(3).toList();

    return RefreshIndicator(
      onRefresh: _load,
      color: DesignTokens.warmGold,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
        children: [
          if (me != null)
            _MyRank(me: me).animate().fadeIn().slideY(begin: -0.1),
          const SizedBox(height: 10),
          if (podium.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No points yet. Be the first on the board!',
                textAlign: TextAlign.center,
                style: TextStyle(color: DesignTokens.mutedText),
              ),
            )
          else
            _Podium(entries: podium),
          for (var i = 0; i < rest.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _RankRow(entry: rest[i]),
            ).animate().fadeIn(delay: (50 * i + 500).ms).slideX(begin: 0.06),
          if (badges.isNotEmpty) ...[
            const SectionTitle('Badges', emoji: '🎖️'),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.82,
              children: [
                for (var i = 0; i < badges.length; i++)
                  _BadgeTile(badge: badges[i])
                      .animate()
                      .fadeIn(delay: (60 * i).ms)
                      .scaleXY(begin: 0.8, end: 1, curve: Curves.easeOutBack),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MyRank extends StatelessWidget {
  final Map<String, dynamic> me;
  const _MyRank({required this.me});

  @override
  Widget build(BuildContext context) {
    final rank = me['rank'];
    final next = me['nextBadge'] as Map<String, dynamic>?;
    final points = (me['points'] as num?)?.toInt() ?? 0;
    return FrostedCard(
      accent: DesignTokens.warmGold,
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
                gradient: DesignTokens.goldGradient, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(
              rank == null ? '—' : '#$rank',
              style: const TextStyle(
                  color: Color(0xFF4A2800),
                  fontWeight: FontWeight.w700,
                  fontSize: 18),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Your standing',
                    style: TextStyle(
                        color: DesignTokens.mutedText, fontSize: 12.5)),
                Text('$points points',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 19)),
                if (next != null) ...[
                  const SizedBox(height: 6),
                  CandyCaneProgress(
                    value: points /
                        ((next['pointsThreshold'] as num?)?.toDouble() ?? 1),
                    height: 9,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Next: ${next['name']} at ${next['pointsThreshold']} pts',
                    style: const TextStyle(
                        color: DesignTokens.mutedText, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  final List<Map<String, dynamic>> entries;
  const _Podium({required this.entries});

  @override
  Widget build(BuildContext context) {
    // Visual order: 2nd, 1st, 3rd.
    final order = [1, 0, 2].where((i) => i < entries.length).toList();
    const heights = [150.0, 110.0, 86.0];
    const medals = ['🥇', '🥈', '🥉'];
    const gradients = [
      DesignTokens.goldGradient,
      LinearGradient(colors: [Color(0xFFECEFF1), Color(0xFF90A4AE)]),
      LinearGradient(colors: [Color(0xFFFFCC80), Color(0xFFA1662F)]),
    ];

    return SizedBox(
      height: 290,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final i in order)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(medals[i], style: TextStyle(fontSize: i == 0 ? 38 : 30))
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .moveY(begin: 0, end: -5, duration: (900 + i * 200).ms),
                  OrnamentAvatar(
                    name: entries[i]['name'] as String? ?? '',
                    size: i == 0 ? 62 : 50,
                    gradient: gradients[i],
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      entries[i]['isMe'] == true
                          ? 'You!'
                          : (entries[i]['name'] as String? ?? ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: entries[i]['isMe'] == true
                            ? DesignTokens.warmGold
                            : DesignTokens.creamText,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Flexible: the bar gives up height rather than overflow with large text.
                  Flexible(
                    child: Container(
                      height: heights[i],
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            gradients[i].colors.first.withValues(alpha: 0.85),
                            gradients[i].colors.last.withValues(alpha: 0.35),
                          ],
                        ),
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(16)),
                      ),
                      alignment: Alignment.topCenter,
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        '${entries[i]['points']}\npts',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Color(0xFF2A1A00),
                            fontWeight: FontWeight.w700,
                            height: 1.1),
                      ),
                    ).animate().scaleY(
                          begin: 0,
                          end: 1,
                          alignment: Alignment.bottomCenter,
                          delay: (150 * (2 - i)).ms,
                          duration: 700.ms,
                          curve: Curves.easeOutBack,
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

class _RankRow extends StatelessWidget {
  final Map<String, dynamic> entry;
  const _RankRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final isMe = entry['isMe'] == true;
    return FrostedCard(
      blur: false,
      accent: isMe ? DesignTokens.warmGold : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '#${entry['rank']}',
              style: const TextStyle(
                  fontWeight: FontWeight.w700, color: DesignTokens.mutedText),
            ),
          ),
          OrnamentAvatar(
            name: entry['name'] as String? ?? '',
            size: 34,
            gradient: categoryGradient(entry['category'] as String? ?? ''),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isMe ? '${entry['name']} (you)' : entry['name'] as String? ?? '',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: isMe ? DesignTokens.warmGold : null),
            ),
          ),
          Text(
            '${entry['points']} pts',
            style: const TextStyle(
                color: DesignTokens.warmGold, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  final Map<String, dynamic> badge;
  const _BadgeTile({required this.badge});

  @override
  Widget build(BuildContext context) {
    final unlocked = badge['unlocked'] == true;
    final tile = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1428).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: unlocked
              ? DesignTokens.warmGold.withValues(alpha: 0.7)
              : Colors.white12,
        ),
        boxShadow: unlocked
            ? [
                BoxShadow(
                    color: DesignTokens.warmGold.withValues(alpha: 0.25),
                    blurRadius: 14)
              ]
            : null,
      ),
      // Scale down (never clip) when large system fonts make it too tall.
      child: LayoutBuilder(
        builder: (context, c) => FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: c.maxWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  unlocked ? (badge['emoji'] as String? ?? '🏅') : '🔒',
                  style: const TextStyle(fontSize: 32),
                ),
                const SizedBox(height: 6),
                Text(
                  badge['name'] as String? ?? '',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: unlocked ? DesignTokens.creamText : Colors.white38,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${badge['pointsThreshold']} pts',
                  style: TextStyle(
                      fontSize: 11,
                      color: unlocked ? DesignTokens.warmGold : Colors.white30),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Tooltip(
      message: badge['description'] as String? ?? '',
      triggerMode: TooltipTriggerMode.tap,
      child: tile,
    );
  }
}
