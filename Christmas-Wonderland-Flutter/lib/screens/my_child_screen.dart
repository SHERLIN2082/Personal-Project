import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';
import 'main_shell_screen.dart';
import 'swipe_screen.dart';

class MyChildScreen extends ConsumerStatefulWidget {
  const MyChildScreen({super.key});

  @override
  ConsumerState<MyChildScreen> createState() => _MyChildScreenState();
}

class _MyChildScreenState extends ConsumerState<MyChildScreen> {
  bool _loading = true;
  bool _noPick = false;
  Map<String, dynamic>? _data;
  String _giftStatus = 'Not Started';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _data == null;
      _noPick = false;
    });
    final api = ref.read(apiClientProvider);
    try {
      final results = await Future.wait([
        api.getChildProfile(),
        api.getGiftStatus().catchError((_) => 'Not Started'),
      ]);
      if (!mounted) return;
      setState(() {
        _data = results[0] as Map<String, dynamic>;
        _giftStatus = results[1] as String;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _noPick = true;
        _loading = false;
      });
    }
  }

  Future<void> _setStatus(String status) async {
    final previous = _giftStatus;
    setState(() => _giftStatus = status);
    try {
      await ref.read(apiClientProvider).updateGiftStatus(status);
      if (!mounted) return;
      if (status == _GiftTracker.stages.last.$1) {
        ref.read(sceneProvider.notifier).burst(6);
        showFestiveSnack(context, 'Delivered! You\'re a legendary Santa 🎅');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _giftStatus = previous);
      showFestiveSnack(context, 'Couldn\'t update your gift progress.',
          error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SceneModeScope(
      mode: SceneMode.calm,
      child: SafeArea(bottom: false, child: _body()),
    );
  }

  Widget _body() {
    if (_loading) {
      return const OrnamentLoader(label: 'Peeking at the Nice list…');
    }
    if (_noPick || _data == null) {
      return EmptyState(
        emoji: '🎁',
        title: 'No child yet',
        message:
            'Draw a mystery ornament to discover who you\'ll be spoiling this Christmas.',
        actionLabel: 'Open the Ornament Deck',
        onAction: () async {
          await Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const SwipeScreen()));
          if (mounted) _load();
        },
      );
    }

    final child = _data!['child'] as Map<String, dynamic>;
    final wishlist = _data!['wishlist'] as Map<String, dynamic>?;
    final clues =
        (_data!['clues'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    final name = child['name'] as String? ?? '';
    final category = child['category'] as String? ?? '';

    var i = 0;
    Widget enter(Widget w) => w
        .animate()
        .fadeIn(delay: (80 * i++).ms, duration: 450.ms)
        .slideY(begin: 0.07);

    return RefreshIndicator(
      onRefresh: _load,
      color: DesignTokens.warmGold,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          enter(FrostedCard(
            accent: categoryColor(category),
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
            child: Column(
              children: [
                OrnamentAvatar(
                        name: name,
                        size: 92,
                        gradient: categoryGradient(category))
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .rotate(
                        begin: -0.03,
                        end: 0.03,
                        duration: 2.seconds,
                        curve: Curves.easeInOut),
                const SizedBox(height: 10),
                const Text(
                  'YOUR SECRET SANTA CHILD',
                  style: TextStyle(
                      letterSpacing: 2.4,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: DesignTokens.warmGold),
                ),
                const SizedBox(height: 4),
                Text(name,
                    textAlign: TextAlign.center,
                    style: DesignTokens.display(40)),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Tag(category, color: categoryColor(category)),
                    const SizedBox(width: 8),
                    const Tag('Top secret',
                        color: Colors.white70, icon: Icons.lock_rounded),
                  ],
                ),
              ],
            ),
          )),
          const SectionTitle('Gift Progress', emoji: '🛷'),
          enter(_GiftTracker(status: _giftStatus, onChanged: _setStatus)),
          const SectionTitle('Dream Gifts', emoji: '💝'),
          enter(wishlist == null
              ? const _NoWishlist()
              : _WishlistView(wishlist: wishlist)),
          if (clues.isNotEmpty) ...[
            const SectionTitle('Quiz Clues', emoji: '🔎'),
            for (final c in clues)
              enter(Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FrostedCard(
                  blur: false,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Text('💡', style: TextStyle(fontSize: 24)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c['question'] as String? ?? '',
                              style: const TextStyle(
                                  color: DesignTokens.mutedText,
                                  fontSize: 12.5),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              c['answer'] as String? ?? '',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 16),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              )),
          ],
          const SizedBox(height: 14),
          enter(GlowButton(
            label: 'Send them anonymous mail',
            icon: Icons.send_rounded,
            gradient: DesignTokens.iceGradient,
            onPressed: () =>
                ref.read(shellTabProvider.notifier).state = ShellTabs.mail,
          )),
        ],
      ),
    );
  }
}

class _GiftTracker extends StatelessWidget {
  final String status;
  final ValueChanged<String> onChanged;
  const _GiftTracker({required this.status, required this.onChanged});

  static const stages = [
    ('Not Started', '💭', 'Dreaming'),
    ('Planning', '📝', 'Planning'),
    ('Purchased', '🛍️', 'Bought'),
    ('Packed', '🎀', 'Wrapped'),
    ('Delivered', '🎁', 'Delivered'),
  ];

  @override
  Widget build(BuildContext context) {
    final current =
        stages.indexWhere((s) => s.$1 == status).clamp(0, stages.length - 1);
    return FrostedCard(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final step = c.maxWidth / stages.length;
              return SizedBox(
                height: 74,
                child: Stack(
                  children: [
                    // Track
                    Positioned(
                      top: 22,
                      left: step / 2,
                      right: step / 2,
                      child: Container(height: 4, color: Colors.white12),
                    ),
                    Positioned(
                      top: 22,
                      left: step / 2,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.easeOutCubic,
                        height: 4,
                        width: step * current,
                        decoration: const BoxDecoration(
                            gradient: DesignTokens.goldGradient),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < stages.length; i++)
                          SizedBox(
                            width: step,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                onChanged(stages[i].$1);
                              },
                              child: Column(
                                children: [
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 350),
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: i <= current
                                          ? DesignTokens.goldGradient
                                          : null,
                                      color: i <= current
                                          ? null
                                          : const Color(0xFF1A2640),
                                      border: Border.all(
                                        color: i == current
                                            ? Colors.white
                                            : Colors.white24,
                                        width: i == current ? 2 : 1,
                                      ),
                                      boxShadow: i == current
                                          ? [
                                              BoxShadow(
                                                  color: DesignTokens.warmGold
                                                      .withValues(alpha: 0.6),
                                                  blurRadius: 16)
                                            ]
                                          : null,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(stages[i].$2,
                                        style: const TextStyle(fontSize: 22)),
                                  ),
                                  const SizedBox(height: 6),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      stages[i].$3,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: i <= current
                                            ? DesignTokens.warmGold
                                            : Colors.white54,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          const Text(
            'Tap a step to update. Only you can see this.',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _NoWishlist extends StatelessWidget {
  const _NoWishlist();

  @override
  Widget build(BuildContext context) {
    return const FrostedCard(
      child: Row(
        children: [
          Text('📭', style: TextStyle(fontSize: 30)),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'They haven\'t written their Dream Gifts yet. Send a mail to nudge them!',
              style: TextStyle(color: DesignTokens.mutedText, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _WishlistView extends StatelessWidget {
  final Map<String, dynamic> wishlist;
  const _WishlistView({required this.wishlist});

  List<String> _split(String? s) => (s ?? '')
      .split(RegExp(r'[,\n]'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  @override
  Widget build(BuildContext context) {
    final groups = [
      (
        'Interests',
        '✨',
        _split(wishlist['interests'] as String?),
        DesignTokens.warmGold
      ),
      (
        'Hobbies',
        '🎨',
        _split(wishlist['hobbies'] as String?),
        DesignTokens.ice
      ),
      (
        'Favourite colours',
        '🌈',
        _split(wishlist['favoriteColors'] as String?),
        const Color(0xFFFF80AB)
      ),
      (
        'Favourite brands',
        '🏷️',
        _split(wishlist['favoriteBrands'] as String?),
        DesignTokens.mint
      ),
      (
        'Please avoid',
        '🚫',
        _split(wishlist['doNotWant'] as String?),
        const Color(0xFFFF8A80)
      ),
    ].where((g) => g.$3.isNotEmpty).toList();
    final items = (wishlist['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    return FrostedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (groups.isEmpty && items.isEmpty)
            const Text('Their wishlist is empty so far.',
                style: TextStyle(color: DesignTokens.mutedText)),
          for (final (label, emoji, values, color) in groups) ...[
            Text('$emoji  $label',
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 13.5)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final v in values) Tag(v, color: color)],
            ),
            const SizedBox(height: 14),
          ],
          if (items.isNotEmpty) ...[
            const Text('🎯  Wish items',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
            const SizedBox(height: 8),
            for (final item in items)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item['title'] as String? ?? '',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    if ((item['notes'] as String?)?.isNotEmpty == true)
                      Text(item['notes'] as String,
                          style: const TextStyle(
                              color: DesignTokens.mutedText, fontSize: 13)),
                    if ((item['link'] as String?)?.isNotEmpty == true)
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(
                              ClipboardData(text: item['link'] as String));
                          showFestiveSnack(context, 'Link copied to clipboard');
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              const Icon(Icons.link_rounded,
                                  size: 16, color: DesignTokens.ice),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  item['link'] as String,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: DesignTokens.ice, fontSize: 13),
                                ),
                              ),
                              const Icon(Icons.copy_rounded,
                                  size: 14, color: Colors.white54),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
