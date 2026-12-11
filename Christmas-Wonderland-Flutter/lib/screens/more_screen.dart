import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';
import 'admin_console_screen.dart';
import 'advent_calendar_screen.dart';
import 'dream_gifts_screen.dart';
import 'grand_reveal_screen.dart';
import 'guess_santa_screen.dart';
import 'hall_of_fame_screen.dart';
import 'onboarding_screen.dart';
import 'trivia_screen.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final isAdmin = user?.role == 'admin';

    final tiles = <_Tile>[
      const _Tile('💝', 'Dream Gifts', 'Your wishlist', DesignTokens.redGradient, DreamGiftsScreen()),
      const _Tile('📅', 'Advent', 'Open today\'s door', DesignTokens.greenGradient, AdventCalendarScreen()),
      const _Tile('🧠', 'Trivia', 'Festive brain teasers', DesignTokens.iceGradient, TriviaScreen()),
      const _Tile('🕵️', 'Guess Santa', 'Unmask your Santa', DesignTokens.auroraGradient, GuessSantaScreen()),
      const _Tile('🏆', 'Hall of Fame', 'Leaderboard & badges', DesignTokens.goldGradient, HallOfFameScreen()),
      const _Tile('✨', 'Grand Reveal', 'The big moment', DesignTokens.redGradient, GrandRevealScreen()),
      const _Tile('❓', 'North Pole Quiz', 'Help your Santa', DesignTokens.greenGradient, OnboardingScreen()),
      if (isAdmin)
        const _Tile('🛡️', 'Admin Console', 'Run the event', DesignTokens.iceGradient, AdminConsoleScreen()),
    ];

    return SceneModeScope(
      mode: SceneMode.games,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            Row(
              children: [
                OrnamentAvatar(name: user?.name ?? '?', size: 54, gradient: categoryGradient(user?.category ?? '')),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.name ?? 'Friend', style: DesignTokens.display(28)),
                      Row(
                        children: [
                          Tag(user?.category ?? '', color: categoryColor(user?.category ?? '')),
                          if (isAdmin) ...[
                            const SizedBox(width: 6),
                            const Tag('Head Elf', icon: Icons.shield_rounded),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ).animate().fadeIn().slideX(begin: -0.05),
            const SizedBox(height: 18),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: tiles.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.25,
              ),
              itemBuilder: (context, i) {
                final t = tiles[i];
                return FrostedCard(
                  blur: false,
                  padding: const EdgeInsets.all(14),
                  accent: t.gradient.colors[1],
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => t.page),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: t.gradient,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(color: t.gradient.colors[1].withValues(alpha: 0.5), blurRadius: 12),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Text(t.emoji, style: const TextStyle(fontSize: 22)),
                      ),
                      const Spacer(),
                      Text(
                        t.title,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                      ),
                      Text(
                        t.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12.5),
                      ),
                    ],
                  ),
                ).animate().fadeIn(delay: (60 * i).ms, duration: 350.ms).scaleXY(begin: 0.92, end: 1);
              },
            ),
            const SizedBox(height: 18),
            FrostedCard(
              blur: false,
              accent: DesignTokens.christmasRed,
              onTap: () => _confirmLogout(context, ref),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: const Row(
                children: [
                  Icon(Icons.logout_rounded, color: Color(0xFFFF8A80)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text('Sign out', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ),
                  Icon(Icons.chevron_right_rounded, color: Colors.white54),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leaving the North Pole?'),
        content: const Text('You can sign back in any time. Your pick and points stay safe.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Stay')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sign out')),
        ],
      ),
    );
    if (ok == true) await ref.read(authProvider.notifier).logout();
  }
}

class _Tile {
  final String emoji;
  final String title;
  final String subtitle;
  final LinearGradient gradient;
  final Widget page;
  const _Tile(this.emoji, this.title, this.subtitle, this.gradient, this.page);
}
