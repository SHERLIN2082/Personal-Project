import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/participant.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';
import 'advent_calendar_screen.dart';
import 'dream_gifts_screen.dart';
import 'guess_santa_screen.dart';
import 'hall_of_fame_screen.dart';
import 'main_shell_screen.dart';
import 'onboarding_screen.dart';
import 'swipe_screen.dart';
import 'trivia_screen.dart';

class VillageScreen extends ConsumerStatefulWidget {
  const VillageScreen({super.key});

  @override
  ConsumerState<VillageScreen> createState() => _VillageScreenState();
}

class _VillageScreenState extends ConsumerState<VillageScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;
  int _secondsLeft = 0;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  /// The role is cached at sign-in; refresh it from the server so a newly
  /// added (or removed) admin sees the right menu without signing out.
  void _syncRole(dynamic serverUser) {
    if (serverUser is! Map) return;
    final cached = ref.read(authProvider).user;
    final role = serverUser['role'] as String?;
    if (cached == null || role == null || role == cached.role) return;
    ref.read(authProvider.notifier).refreshUser(
          Participant(id: cached.id, name: cached.name, category: cached.category, role: role),
        );
  }

  Future<void> _load() async {
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    try {
      final data = await ref.read(apiClientProvider).getVillage();
      if (!mounted) return;
      _countdownTimer?.cancel();
      _secondsLeft = (data['event']?['secondsToReveal'] as int?) ?? 0;
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _secondsLeft > 0) setState(() => _secondsLeft--);
      });
      setState(() {
        _data = data;
        _loading = false;
      });
      _syncRole(data['user']);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'We couldn\'t reach the Christmas Village. Check your connection and try again.';
        _loading = false;
      });
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return SceneModeScope(
      mode: SceneMode.village,
      child: SafeArea(bottom: false, child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const OrnamentLoader(label: 'Lighting up the village…');
    if (_error != null || _data == null) {
      return ErrorRetry(message: _error ?? 'Something went wrong', onRetry: _load);
    }

    final event = _data!['event'] as Map<String, dynamic>?;
    final user = _data!['user'] as Map<String, dynamic>;
    final progress = _data!['workshopProgress'] as Map<String, dynamic>;
    final announcements = (_data!['announcements'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    final activity = (_data!['activity'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    final elfTips = (_data!['elfTips'] as Map<String, dynamic>? ?? {});
    final games = (_data!['games'] as Map<String, dynamic>? ?? {});
    final hasPicked = user['hasPicked'] == true;
    final onboardingDone = user['onboardingCompleted'] == true;
    final points = (user['points'] as num?)?.toInt() ?? 0;
    final rank = (user['rank'] as num?)?.toInt();
    final nextBadge = user['nextBadge'] as Map<String, dynamic>?;
    final name = (user['name'] as String? ?? 'Friend').split(' ').first;

    var i = 0;
    Widget enter(Widget w) =>
        w.animate().fadeIn(delay: (70 * i++).ms, duration: 450.ms).slideY(begin: 0.08, curve: Curves.easeOutCubic);

    return RefreshIndicator(
      onRefresh: _load,
      color: DesignTokens.warmGold,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          enter(Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ho ho ho,',
                      style: TextStyle(color: DesignTokens.mutedText, fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    Text('$name!', style: DesignTokens.display(40)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  PointsPill(points: points, onTap: () => _open(const HallOfFameScreen())),
                  if (rank != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Rank #$rank',
                      style: const TextStyle(color: DesignTokens.warmGold, fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                  ],
                ],
              ),
            ],
          )),
          if (nextBadge != null) ...[
            const SizedBox(height: 6),
            enter(_NextBadge(points: points, badge: nextBadge)),
          ],
          const SizedBox(height: 14),
          if (event != null) enter(_CountdownCard(event: event, seconds: _secondsLeft)),
          const SizedBox(height: 14),
          enter(hasPicked
              ? _PickedCard(onOpenChild: () => ref.read(shellTabProvider.notifier).state = ShellTabs.myChild)
              : GlowButton(
                  label: 'Draw my Secret Santa child',
                  icon: Icons.card_giftcard_rounded,
                  height: 62,
                  onPressed: () => _open(const SwipeScreen()),
                )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scaleXY(begin: 1, end: 1.025, duration: 1100.ms, curve: Curves.easeInOut)),
          const SectionTitle('North Pole Fun', emoji: '🎮'),
          enter(_QuickActions(
            actions: [
              _QuickAction('📅', 'Advent', DesignTokens.greenGradient,
                  badge: games['adventOpenedToday'] == false ? 'NEW' : null,
                  onTap: () => _open(const AdventCalendarScreen())),
              _QuickAction('🧠', 'Trivia', DesignTokens.iceGradient,
                  badge: ((games['triviaRemaining'] as num?) ?? 0) > 0 ? '${games['triviaRemaining']}' : null,
                  onTap: () => _open(const TriviaScreen())),
              _QuickAction('❓', 'Quiz', DesignTokens.redGradient,
                  badge: onboardingDone ? null : '+pts', onTap: () => _open(const OnboardingScreen())),
              _QuickAction('🕵️', 'Guess', DesignTokens.auroraGradient,
                  onTap: () => _open(const GuessSantaScreen())),
              _QuickAction('💝', 'Wishlist', DesignTokens.redGradient,
                  onTap: () => _open(const DreamGiftsScreen())),
              _QuickAction('🏆', 'Fame', DesignTokens.goldGradient,
                  onTap: () => _open(const HallOfFameScreen())),
            ],
          )),
          const SectionTitle('Santa\'s Workshop', emoji: '🛠️'),
          enter(_WorkshopCard(progress: progress)),
          if (activity.isNotEmpty) ...[
            const SectionTitle('Village Gossip', emoji: '📣'),
            enter(_ActivityFeed(items: activity)),
          ],
          if (announcements.isNotEmpty) ...[
            const SectionTitle('Notice Board', emoji: '📜'),
            enter(_Announcements(items: announcements)),
          ],
          if (event != null && (event['instructionsText'] as String?)?.isNotEmpty == true) ...[
            const SectionTitle('How it works', emoji: '📖'),
            enter(FrostedCard(
              child: Text(
                event['instructionsText'] as String,
                style: const TextStyle(color: DesignTokens.creamText, height: 1.55, fontSize: 14.5),
              ),
            )),
          ],
          if (elfTips['village'] != null) ...[
            const SizedBox(height: 16),
            enter(_ElfTip(text: elfTips['village'] as String)),
          ],
        ],
      ),
    );
  }
}

class _NextBadge extends StatelessWidget {
  final int points;
  final Map<String, dynamic> badge;
  const _NextBadge({required this.points, required this.badge});

  @override
  Widget build(BuildContext context) {
    final threshold = (badge['pointsThreshold'] as num?)?.toInt() ?? 1;
    final remaining = (threshold - points).clamp(0, threshold);
    return Row(
      children: [
        const Icon(Icons.military_tech_rounded, size: 18, color: DesignTokens.warmGold),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '$remaining pts to unlock “${badge['name']}”',
            style: const TextStyle(color: DesignTokens.mutedText, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _CountdownCard extends StatelessWidget {
  final Map<String, dynamic> event;
  final int seconds;
  const _CountdownCard({required this.event, required this.seconds});

  @override
  Widget build(BuildContext context) {
    final revealed = event['isRevealed'] == true || seconds <= 0;
    return FrostedCard(
      accent: DesignTokens.warmGold,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      child: Column(
        children: [
          Text(
            revealed ? 'The Grand Reveal is open!' : 'Grand Reveal in',
            style: const TextStyle(
              letterSpacing: 2,
              fontWeight: FontWeight.w700,
              color: DesignTokens.warmGold,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          if (revealed)
            const Text('🎉', style: TextStyle(fontSize: 52))
          else
            FittedBox(child: CountdownTiles(seconds: seconds)),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Tag(event['eventName'] as String? ?? 'Christmas Wonderland', icon: Icons.celebration_rounded),
              Tag('Budget ${event['giftBudget'] ?? '—'}', color: DesignTokens.mint, icon: Icons.payments_rounded),
            ],
          ),
        ],
      ),
    );
  }
}

class _PickedCard extends StatelessWidget {
  final VoidCallback onOpenChild;
  const _PickedCard({required this.onOpenChild});

  @override
  Widget build(BuildContext context) {
    return FrostedCard(
      accent: DesignTokens.mint,
      gradient: LinearGradient(
        colors: [
          DesignTokens.evergreen.withValues(alpha: 0.55),
          DesignTokens.pine.withValues(alpha: 0.3),
        ],
      ),
      onTap: onOpenChild,
      child: Row(
        children: [
          const Text('🎁', style: TextStyle(fontSize: 40))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.04, end: 0.04, duration: 900.ms),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('You\'re a Secret Santa!', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                SizedBox(height: 2),
                Text(
                  'See their Dream Gifts, track your gift and send anonymous mail.',
                  style: TextStyle(color: DesignTokens.mutedText, fontSize: 13),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: DesignTokens.mint),
        ],
      ),
    );
  }
}

class _QuickAction {
  final String emoji;
  final String label;
  final LinearGradient gradient;
  final String? badge;
  final VoidCallback onTap;
  const _QuickAction(this.emoji, this.label, this.gradient, {this.badge, required this.onTap});
}

class _QuickActions extends StatelessWidget {
  final List<_QuickAction> actions;
  const _QuickActions({required this.actions});

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.05,
      children: [
        for (final a in actions)
          Pressable(
            onTap: a.onTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1428).withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: a.gradient.colors[1].withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: a.gradient,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: a.gradient.colors[1].withValues(alpha: 0.55), blurRadius: 14),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Text(a.emoji, style: const TextStyle(fontSize: 24)),
                      ),
                      const SizedBox(height: 8),
                      Text(a.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    ],
                  ),
                ),
                if (a.badge != null)
                  Positioned(
                    top: -4,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        gradient: DesignTokens.redGradient,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white70),
                      ),
                      child: Text(
                        a.badge!,
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                      ),
                    )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .scaleXY(begin: 0.92, end: 1.08, duration: 700.ms),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _WorkshopCard extends StatelessWidget {
  final Map<String, dynamic> progress;
  const _WorkshopCard({required this.progress});

  @override
  Widget build(BuildContext context) {
    final pct = (progress['percentage'] as num?)?.toInt() ?? 0;
    final picked = progress['pickedCount'] ?? 0;
    final total = progress['totalCount'] ?? 0;
    return FrostedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$picked of $total elves have drawn',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              Text('$pct%', style: DesignTokens.display(30, color: DesignTokens.warmGold, glow: false)),
            ],
          ),
          const SizedBox(height: 12),
          CandyCaneProgress(value: pct / 100),
          const SizedBox(height: 8),
          Text(
            pct >= 100
                ? 'Every ornament has been claimed. The sleigh is loaded!'
                : 'Every draw adds a present to the sleigh.',
            style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class _ActivityFeed extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  const _ActivityFeed({required this.items});

  String _ago(String? iso) {
    final t = iso == null ? null : DateTime.tryParse(iso);
    if (t == null) return '';
    final d = DateTime.now().difference(t.toLocal());
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    return FrostedCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Text(items[i]['emoji'] as String? ?? '✨', style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      items[i]['text'] as String? ?? '',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    _ago(items[i]['at'] as String?),
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: (120 * i).ms).slideX(begin: 0.06),
            if (i != items.length - 1) Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
          ],
        ],
      ),
    );
  }
}

class _Announcements extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  const _Announcements({required this.items});

  @override
  State<_Announcements> createState() => _AnnouncementsState();
}

class _AnnouncementsState extends State<_Announcements> {
  final _pc = PageController(viewportFraction: 0.92);
  int _page = 0;
  Timer? _auto;

  @override
  void initState() {
    super.initState();
    if (widget.items.length > 1) {
      _auto = Timer.periodic(const Duration(seconds: 6), (_) {
        if (!_pc.hasClients) return;
        final next = (_page + 1) % widget.items.length;
        _pc.animateToPage(next, duration: const Duration(milliseconds: 600), curve: Curves.easeInOutCubic);
      });
    }
  }

  @override
  void dispose() {
    _auto?.cancel();
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 128,
          child: PageView.builder(
            controller: _pc,
            padEnds: false,
            itemCount: widget.items.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) {
              final a = widget.items[i];
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: FrostedCard(
                  blur: false,
                  accent: DesignTokens.christmasRed,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a['title'] as String? ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: DesignTokens.warmGold,
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Text(
                          a['body'] as String? ?? '',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: DesignTokens.mutedText, fontSize: 13.5, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (widget.items.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.items.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _page ? DesignTokens.warmGold : Colors.white24,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ElfTip extends StatelessWidget {
  final String text;
  const _ElfTip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Text('🧝', style: TextStyle(fontSize: 42))
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .moveY(begin: 0, end: -6, duration: 900.ms, curve: Curves.easeInOut),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomRight: Radius.circular(18),
                bottomLeft: Radius.circular(4),
              ),
            ),
            child: Text(
              text,
              style: const TextStyle(color: Color(0xFF1B2A41), fontWeight: FontWeight.w600, height: 1.35),
            ),
          ),
        ),
      ],
    );
  }
}
