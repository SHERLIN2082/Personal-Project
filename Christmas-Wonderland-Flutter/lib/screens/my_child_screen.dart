import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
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
          SectionTitle('Tasks for ${name.split(' ').first}', emoji: '📋'),
          enter(_ChildTasks(childName: name)),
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

const _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _day(String iso) {
  final d = DateTime.parse(iso).toLocal();
  return '${d.day} ${_monthNames[d.month - 1]}';
}

/// Tasks this Santa has set for their child. The child sees them on their
/// Missions tab as "From your Secret Santa", without the Santa's name.
class _ChildTasks extends ConsumerStatefulWidget {
  final String childName;
  const _ChildTasks({required this.childName});

  @override
  ConsumerState<_ChildTasks> createState() => _ChildTasksState();
}

class _ChildTasksState extends ConsumerState<_ChildTasks> {
  Map<String, dynamic>? _data;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await ref.read(apiClientProvider).getTasksForChild();
      if (mounted) setState(() => (_data = d, _failed = false));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _add() async {
    final points = (_data?['pointsPerTask'] as num?)?.toInt() ?? 10;
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _NewChildTaskDialog(childName: widget.childName, points: points),
    );
    if (created == true && mounted) {
      ref.read(sceneProvider.notifier).burst(3);
      showFestiveSnack(context, 'Task sent! They\'ll see it as from their Secret Santa 🎅');
      _load();
    }
  }

  Future<void> _withdraw(Map<String, dynamic> t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this task?'),
        content: Text('“${t['title']}” will disappear from ${widget.childName.split(' ').first}\'s tasks.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(apiClientProvider).withdrawTaskForChild(t['id'] as int);
      if (mounted) _load();
    } on NetworkException catch (e) {
      if (mounted) showFestiveSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return FrostedCard(
        blur: false,
        child: Row(
          children: [
            const Expanded(child: Text('Couldn\'t load your tasks.', style: TextStyle(color: DesignTokens.mutedText))),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }
    final d = _data;
    if (d == null) {
      return const Padding(
        padding: EdgeInsets.all(18),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    final tasks = ((d['tasks'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final points = (d['pointsPerTask'] as num?)?.toInt() ?? 10;
    final maxOpen = (d['maxOpen'] as num?)?.toInt() ?? 5;
    final canAdd = d['canAddMore'] == true;
    final first = widget.childName.split(' ').first;

    return FrostedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Set little challenges for $first. Each one is worth $points points when they finish it, '
            'and they won\'t know it\'s from you.',
            style: const TextStyle(color: DesignTokens.mutedText, fontSize: 13, height: 1.4),
          ),
          if (tasks.isNotEmpty) const SizedBox(height: 8),
          for (final t in tasks)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(
                t['done'] == true ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: t['done'] == true ? DesignTokens.mint : Colors.white54,
              ),
              title: Text(
                t['title'] as String? ?? '',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  decoration: t['done'] == true ? TextDecoration.lineThrough : null,
                ),
              ),
              subtitle: Text(
                t['done'] == true && t['completedAt'] != null
                    ? 'Done ${_day(t['completedAt'] as String)} 🎉'
                    : (t['dueAt'] != null ? 'Due ${_day(t['dueAt'] as String)}' : 'Not done yet'),
                style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12),
              ),
              trailing: t['done'] == true
                  ? null
                  : IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => _withdraw(t),
                    ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: canAdd ? _add : null,
            icon: const Icon(Icons.add_task_rounded),
            label: Text(canAdd ? 'Set a task for $first' : '$maxOpen tasks waiting: wait for one to be done'),
          ),
        ],
      ),
    );
  }
}

class _NewChildTaskDialog extends ConsumerStatefulWidget {
  final String childName;
  final int points;
  const _NewChildTaskDialog({required this.childName, required this.points});

  @override
  ConsumerState<_NewChildTaskDialog> createState() => _NewChildTaskDialogState();
}

class _NewChildTaskDialogState extends ConsumerState<_NewChildTaskDialog> {
  final _title = TextEditingController();
  final _details = TextEditingController();
  DateTime? _due;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _due ?? now.add(const Duration(days: 2)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 60)),
    );
    if (d != null) setState(() => _due = DateTime(d.year, d.month, d.day, 23, 59));
  }

  Future<void> _save() async {
    setState(() => (_saving = true, _error = null));
    try {
      await ref.read(apiClientProvider).createTaskForChild(
            title: _title.text.trim(),
            description: _details.text.trim(),
            dueAt: _due,
          );
      if (mounted) Navigator.pop(context, true);
    } on NetworkException catch (e) {
      if (mounted) setState(() => (_saving = false, _error = e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('A task for ${widget.childName.split(' ').first}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _title,
              autofocus: true,
              maxLength: 150,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'e.g. Wear something sparkly tomorrow'),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _details,
              maxLines: 3,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Details (optional)'),
            ),
            Row(
              children: [
                TextButton.icon(
                  onPressed: _pickDue,
                  icon: const Icon(Icons.event_rounded),
                  label: Text(_due == null ? 'Add a due date' : 'Due ${_day(_due!.toIso8601String())}'),
                ),
                const Spacer(),
                Tag('+${widget.points} pts', icon: Icons.star_rounded),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: const TextStyle(color: DesignTokens.christmasRed)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _saving || _title.text.trim().isEmpty ? null : _save,
          child: Text(_saving ? 'Sending…' : 'Send'),
        ),
      ],
    );
  }
}
