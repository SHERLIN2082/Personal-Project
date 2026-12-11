import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/design_tokens.dart';
import 'mail_screen.dart';
import 'missions_screen.dart';
import 'more_screen.dart';
import 'my_child_screen.dart';
import 'village_screen.dart';

/// Selected bottom tab; other screens switch tabs through this.
final shellTabProvider = StateProvider<int>((ref) => 0);

class ShellTabs {
  static const village = 0;
  static const myChild = 1;
  static const mail = 2;
  static const missions = 3;
  static const more = 4;
}

class MainShellScreen extends ConsumerWidget {
  const MainShellScreen({super.key});

  static const _items = [
    (Icons.holiday_village_rounded, 'Village'),
    (Icons.redeem_rounded, 'My Child'),
    (Icons.mark_email_unread_rounded, 'Mail'),
    (Icons.rocket_launch_rounded, 'Missions'),
    (Icons.auto_awesome_rounded, 'More'),
  ];

  Widget _page(int index) => switch (index) {
        ShellTabs.village => const VillageScreen(),
        ShellTabs.myChild => const MyChildScreen(),
        ShellTabs.mail => const MailScreen(),
        ShellTabs.missions => const MissionsScreen(),
        _ => const MoreScreen(),
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(shellTabProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.025), end: Offset.zero).animate(anim),
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey(index), child: _page(index)),
      ),
      bottomNavigationBar: _GlassNavBar(
        index: index,
        items: _items,
        onTap: (i) {
          HapticFeedback.selectionClick();
          ref.read(shellTabProvider.notifier).state = i;
        },
      ),
    );
  }
}

class _GlassNavBar extends StatelessWidget {
  final int index;
  final List<(IconData, String)> items;
  final ValueChanged<int> onTap;

  const _GlassNavBar({required this.index, required this.items, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              height: 70,
              decoration: BoxDecoration(
                color: const Color(0xFF0A1428).withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: DesignTokens.warmGold.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _NavItem(
                        icon: items[i].$1,
                        label: items[i].$2,
                        selected: i == index,
                        onTap: () => onTap(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              padding: EdgeInsets.symmetric(horizontal: selected ? 16 : 8, vertical: 6),
              decoration: BoxDecoration(
                gradient: selected ? DesignTokens.goldGradient : null,
                borderRadius: BorderRadius.circular(20),
                boxShadow: selected
                    ? [BoxShadow(color: DesignTokens.warmGold.withValues(alpha: 0.55), blurRadius: 16)]
                    : null,
              ),
              child: AnimatedScale(
                scale: selected ? 1.1 : 1,
                duration: const Duration(milliseconds: 300),
                child: Icon(
                  icon,
                  size: 23,
                  color: selected ? const Color(0xFF4A2800) : Colors.white70,
                ),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 250),
              style: TextStyle(
                fontFamily: DesignTokens.bodyFont,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? DesignTokens.warmGold : Colors.white60,
              ),
              child: Text(label, maxLines: 1, overflow: TextOverflow.fade, softWrap: false),
            ),
          ],
        ),
      ),
    );
  }
}
