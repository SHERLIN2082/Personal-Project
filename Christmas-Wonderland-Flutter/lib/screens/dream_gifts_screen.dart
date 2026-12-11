import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../services/api_client.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';

class DreamGiftsScreen extends ConsumerStatefulWidget {
  const DreamGiftsScreen({super.key});

  @override
  ConsumerState<DreamGiftsScreen> createState() => _DreamGiftsScreenState();
}

class _DreamGiftsScreenState extends ConsumerState<DreamGiftsScreen> {
  final Map<String, List<String>> _chips = {
    'interests': [],
    'hobbies': [],
    'favoriteColors': [],
    'favoriteBrands': [],
    'doNotWant': [],
  };
  final List<Map<String, String>> _items = [];

  bool _loading = true;
  bool _saving = false;
  bool _canEdit = true;
  String? _cutoffAt;

  static const _sections = [
    ('interests', '✨', 'Interests', 'e.g. board games, baking', DesignTokens.warmGold),
    ('hobbies', '🎨', 'Hobbies', 'e.g. sketching, trekking', DesignTokens.ice),
    ('favoriteColors', '🌈', 'Favourite colours', 'e.g. forest green', Color(0xFFFF80AB)),
    ('favoriteBrands', '🏷️', 'Favourite brands', 'e.g. a coffee roaster you love', DesignTokens.mint),
    ('doNotWant', '🚫', 'Please avoid', 'e.g. scented candles, mugs', Color(0xFFFF8A80)),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<String> _split(String? s) =>
      (s ?? '').split(RegExp(r'[,\n]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(apiClientProvider).getMyWishlist();
      if (!mounted) return;
      _canEdit = res['canEdit'] != false;
      _cutoffAt = res['cutoffAt'] as String?;
      final w = res['wishlist'] as Map<String, dynamic>?;
      if (w != null) {
        for (final key in _chips.keys) {
          _chips[key] = _split(w[key] as String?);
        }
        _items
          ..clear()
          ..addAll(((w['items'] as List<dynamic>?) ?? []).map((e) {
            final m = e as Map<String, dynamic>;
            return {
              'title': (m['title'] ?? '').toString(),
              'link': (m['link'] ?? '').toString(),
              'notes': (m['notes'] ?? '').toString(),
            };
          }));
      }
      setState(() => _loading = false);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final payload = {
        for (final e in _chips.entries) e.key: e.value.join(', '),
        'items': [
          for (final item in _items)
            {
              'title': item['title']!,
              if (item['link']!.isNotEmpty) 'link': item['link'],
              if (item['notes']!.isNotEmpty) 'notes': item['notes'],
            },
        ],
      };
      final pts = await ref.read(apiClientProvider).updateMyWishlist(payload);
      if (!mounted) return;
      if (pts > 0) {
        celebratePoints(context, ref, pts, label: 'Dream Gifts saved!');
      } else {
        showFestiveSnack(context, 'Dream Gifts saved! Your Santa will love this.');
      }
    } on NetworkException catch (e) {
      if (mounted) showFestiveSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editItem([int? index]) async {
    final existing = index == null ? null : _items[index];
    final title = TextEditingController(text: existing?['title']);
    final link = TextEditingController(text: existing?['link']);
    final notes = TextEditingController(text: existing?['notes']);
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(index == null ? 'Add a wish' : 'Edit wish'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: title, decoration: const InputDecoration(labelText: 'What is it?')),
              const SizedBox(height: 10),
              TextField(
                controller: link,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(labelText: 'Link (optional)'),
              ),
              const SizedBox(height: 10),
              TextField(controller: notes, decoration: const InputDecoration(labelText: 'Notes (size, colour…)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (title.text.trim().isEmpty) return;
              Navigator.pop(ctx, {
                'title': title.text.trim(),
                'link': link.text.trim(),
                'notes': notes.text.trim(),
              });
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    title.dispose();
    link.dispose();
    notes.dispose();
    if (result == null) return;
    setState(() {
      if (index == null) {
        _items.add(result);
      } else {
        _items[index] = result;
      }
    });
  }

  String _cutoffLabel() {
    final t = _cutoffAt == null ? null : DateTime.tryParse(_cutoffAt!)?.toLocal();
    if (t == null) return '';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${t.day} ${months[t.month - 1]}, ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return FestiveScaffold(
      title: 'Dream Gifts',
      mode: SceneMode.calm,
      body: _loading
          ? const OrnamentLoader(label: 'Unrolling your wishlist…')
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
              children: [
                FrostedCard(
                  accent: _canEdit ? DesignTokens.mint : DesignTokens.christmasRed,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Text(_canEdit ? '📝' : '🔒', style: const TextStyle(fontSize: 26)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _canEdit
                              ? 'Help your Secret Santa pick the perfect gift. '
                                  '${_cutoffAt != null ? 'Edits close ${_cutoffLabel()}.' : ''}'
                              : 'The wishlist cutoff has passed. Your Santa is already shopping!',
                          style: const TextStyle(height: 1.4, fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                ).animate().fadeIn(),
                for (var i = 0; i < _sections.length; i++)
                  _ChipSection(
                    emoji: _sections[i].$2,
                    title: _sections[i].$3,
                    hint: _sections[i].$4,
                    color: _sections[i].$5,
                    values: _chips[_sections[i].$1]!,
                    enabled: _canEdit,
                    onChanged: (v) => setState(() => _chips[_sections[i].$1] = v),
                  ).animate().fadeIn(delay: (70 * i).ms).slideY(begin: 0.06),
                SectionTitle(
                  'Wish items',
                  emoji: '🎯',
                  trailing: _canEdit
                      ? IconButton.filledTonal(
                          onPressed: () => _editItem(),
                          icon: const Icon(Icons.add_rounded),
                        )
                      : null,
                ),
                if (_items.isEmpty)
                  const Text(
                    'Add specific things you\'d love, with a link if you have one.',
                    style: TextStyle(color: DesignTokens.mutedText),
                  ),
                for (var i = 0; i < _items.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FrostedCard(
                      blur: false,
                      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                      onTap: _canEdit ? () => _editItem(i) : null,
                      child: Row(
                        children: [
                          const Text('🎁', style: TextStyle(fontSize: 22)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_items[i]['title']!, style: const TextStyle(fontWeight: FontWeight.w700)),
                                if (_items[i]['notes']!.isNotEmpty)
                                  Text(_items[i]['notes']!, style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12.5)),
                                if (_items[i]['link']!.isNotEmpty)
                                  Text(
                                    _items[i]['link']!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: DesignTokens.ice, fontSize: 12.5),
                                  ),
                              ],
                            ),
                          ),
                          if (_canEdit)
                            IconButton(
                              onPressed: () => setState(() => _items.removeAt(i)),
                              icon: const Icon(Icons.delete_outline_rounded, color: Colors.white54),
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                if (_canEdit)
                  GlowButton(
                    label: 'Save Dream Gifts',
                    icon: Icons.favorite_rounded,
                    gradient: DesignTokens.greenGradient,
                    loading: _saving,
                    onPressed: _save,
                  ),
              ],
            ),
    );
  }
}

/// Type-and-press-enter chips for a comma-separated wishlist field.
class _ChipSection extends StatefulWidget {
  final String emoji;
  final String title;
  final String hint;
  final Color color;
  final List<String> values;
  final bool enabled;
  final ValueChanged<List<String>> onChanged;

  const _ChipSection({
    required this.emoji,
    required this.title,
    required this.hint,
    required this.color,
    required this.values,
    required this.enabled,
    required this.onChanged,
  });

  @override
  State<_ChipSection> createState() => _ChipSectionState();
}

class _ChipSectionState extends State<_ChipSection> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add() {
    final parts = _ctrl.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty);
    final next = [...widget.values];
    for (final p in parts) {
      if (!next.any((v) => v.toLowerCase() == p.toLowerCase())) next.add(p);
    }
    _ctrl.clear();
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: FrostedCard(
        blur: false,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.emoji}  ${widget.title}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            if (widget.values.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final v in widget.values)
                    InputChip(
                      label: Text(v),
                      labelStyle: TextStyle(color: widget.color, fontWeight: FontWeight.w700),
                      backgroundColor: widget.color.withValues(alpha: 0.14),
                      side: BorderSide(color: widget.color.withValues(alpha: 0.5)),
                      deleteIconColor: widget.color,
                      onDeleted: widget.enabled
                          ? () => widget.onChanged([...widget.values]..remove(v))
                          : null,
                    ),
                ],
              ),
            ],
            if (widget.enabled) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _ctrl,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _add(),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  isDense: true,
                  suffixIcon: IconButton(onPressed: _add, icon: const Icon(Icons.add_circle_rounded)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
