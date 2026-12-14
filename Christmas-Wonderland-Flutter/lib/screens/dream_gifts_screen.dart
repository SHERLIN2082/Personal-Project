import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/wish_item.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../services/api_client.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';
import '../widgets/wish_product_card.dart';

/// Your Dream Gifts: a list of specific products, each with its own spec
/// sheet (size, colour, model…), so your Secret Santa knows exactly what to buy.
class DreamGiftsScreen extends ConsumerStatefulWidget {
  const DreamGiftsScreen({super.key});

  @override
  ConsumerState<DreamGiftsScreen> createState() => _DreamGiftsScreenState();
}

class _DreamGiftsScreenState extends ConsumerState<DreamGiftsScreen> {
  static const maxItems = 25;

  final List<WishItem> _items = [];
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;
  bool _canEdit = true;
  String? _cutoffAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(apiClientProvider).getMyWishlist();
      if (!mounted) return;
      _canEdit = res['canEdit'] != false;
      _cutoffAt = res['cutoffAt'] as String?;
      final w = res['wishlist'] as Map<String, dynamic>?;
      _items
        ..clear()
        ..addAll(((w?['items'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(WishItem.fromJson)
            .where((i) => i.title.isNotEmpty));
      setState(() => _loading = false);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final pts = await ref.read(apiClientProvider).updateMyWishlist({
        'items': [for (final i in _items) i.toJson()],
      });
      if (!mounted) return;
      _dirty = false;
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
    final result = await showModalBottomSheet<WishItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF0E1C2E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _ProductEditor(initial: index == null ? null : _items[index]),
    );
    if (result == null) return;
    setState(() {
      _dirty = true;
      if (index == null) {
        _items.add(result);
      } else {
        _items[index] = result;
      }
    });
  }

  void _remove(int i) {
    final removed = _items[i];
    setState(() {
      _items.removeAt(i);
      _dirty = true;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Removed “${removed.title}”'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => setState(() => _items.insert(i.clamp(0, _items.length), removed)),
        ),
      ));
  }

  String _cutoffLabel() {
    final t = _cutoffAt == null ? null : DateTime.tryParse(_cutoffAt!)?.toLocal();
    if (t == null) return '';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${t.day} ${months[t.month - 1]}, ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = _canEdit && _items.length < maxItems;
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
                      Text(_canEdit ? '🛍️' : '🔒', style: const TextStyle(fontSize: 26)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _canEdit
                              ? 'List the exact products you\'d love, with specs like size, colour or model. '
                                  '${_cutoffAt != null ? 'Edits close ${_cutoffLabel()}.' : ''}'
                              : 'The wishlist cutoff has passed. Your Santa is already shopping!',
                          style: const TextStyle(height: 1.4, fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                ).animate().fadeIn(),
                SectionTitle(
                  'My gift list',
                  emoji: '🎁',
                  trailing: Tag('${_items.length} product${_items.length == 1 ? '' : 's'}',
                      icon: Icons.inventory_2_rounded),
                ),
                if (_items.isEmpty)
                  const FrostedCard(
                    blur: false,
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('No products yet', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        SizedBox(height: 6),
                        Text(
                          'Add each thing you\'d like as its own product. For example:\n'
                          '• Wireless earbuds · Brand: Sony · Colour: Black\n'
                          '• Hoodie · Size: L · Colour: Forest green\n'
                          '• Paperback · Title: The Hobbit · Author: Tolkien',
                          style: TextStyle(color: DesignTokens.mutedText, height: 1.5, fontSize: 13),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 80.ms),
                for (var i = 0; i < _items.length; i++)
                  WishProductCard(
                    key: ObjectKey(_items[i]),
                    item: _items[i],
                    index: i,
                    onTap: _canEdit ? () => _editItem(i) : null,
                    onDelete: _canEdit ? () => _remove(i) : null,
                  ).animate().fadeIn(delay: (50 * i).ms).slideY(begin: 0.05),
                if (_canEdit) ...[
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    onPressed: canAdd ? () => _editItem() : null,
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(canAdd ? 'Add a product' : 'List is full ($maxItems products)'),
                  ),
                  const SizedBox(height: 16),
                  GlowButton(
                    label: _dirty ? 'Save Dream Gifts' : 'Saved',
                    icon: _dirty ? Icons.favorite_rounded : Icons.check_rounded,
                    gradient: DesignTokens.greenGradient,
                    loading: _saving,
                    onPressed: _dirty ? _save : null,
                  ),
                ],
              ],
            ),
    );
  }
}

/// Bottom sheet for adding or editing one product.
class _ProductEditor extends StatefulWidget {
  final WishItem? initial;
  const _ProductEditor({this.initial});

  @override
  State<_ProductEditor> createState() => _ProductEditorState();
}

class _SpecRow {
  final TextEditingController label;
  final TextEditingController value;
  _SpecRow(String l, String v)
      : label = TextEditingController(text: l),
        value = TextEditingController(text: v);
  void dispose() {
    label.dispose();
    value.dispose();
  }
}

class _ProductEditorState extends State<_ProductEditor> {
  static const _presets = ['Size', 'Colour', 'Model', 'Variant', 'Material', 'Storage'];
  static const _maxSpecs = 12;

  late final _title = TextEditingController(text: widget.initial?.title);
  late final _brand = TextEditingController(text: widget.initial?.brand);
  late final _budget = TextEditingController(text: widget.initial?.budget);
  late final _link = TextEditingController(text: widget.initial?.link);
  late final _notes = TextEditingController(text: widget.initial?.notes);
  late final List<_SpecRow> _specs = [
    for (final s in widget.initial?.specs ?? const <WishSpec>[]) _SpecRow(s.label, s.value),
  ];
  late int _quantity = widget.initial?.quantity ?? 1;
  late WishPriority? _priority = widget.initial?.priority;

  @override
  void dispose() {
    for (final c in [_title, _brand, _budget, _link, _notes]) {
      c.dispose();
    }
    for (final s in _specs) {
      s.dispose();
    }
    super.dispose();
  }

  void _addSpec([String label = '']) {
    if (_specs.length >= _maxSpecs) return;
    setState(() => _specs.add(_SpecRow(label, '')));
  }

  void _submit() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    Navigator.pop(
      context,
      WishItem(
        title: title,
        brand: _brand.text.trim(),
        specs: [
          for (final s in _specs)
            if (s.value.text.trim().isNotEmpty) WishSpec(s.label.text.trim(), s.value.text.trim()),
        ],
        quantity: _quantity,
        budget: _budget.text.trim(),
        priority: _priority,
        link: _link.text.trim(),
        notes: _notes.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final usedLabels = _specs.map((s) => s.label.text.trim().toLowerCase()).toSet();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        builder: (context, scroll) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(widget.initial == null ? 'Add a product' : 'Edit product',
                        style: DesignTokens.display(28)),
                  ),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  TextField(
                    controller: _title,
                    autofocus: widget.initial == null,
                    maxLength: 120,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Product name *',
                      hintText: 'e.g. Noise-cancelling earbuds',
                    ),
                  ),
                  TextField(
                    controller: _brand,
                    maxLength: 60,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Brand (optional)', hintText: 'e.g. Sony'),
                  ),
                  const SizedBox(height: 6),
                  const _Label('Specifications'),
                  for (var i = 0; i < _specs.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 110,
                            child: TextField(
                              controller: _specs[i].label,
                              maxLength: 40,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: 'Label',
                                isDense: true,
                                counterText: '',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _specs[i].value,
                              maxLength: 120,
                              decoration: const InputDecoration(
                                hintText: 'Value, e.g. M / Navy / 128 GB',
                                isDense: true,
                                counterText: '',
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove spec',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => _specs.removeAt(i).dispose()),
                            icon: const Icon(Icons.remove_circle_outline_rounded, color: Colors.white54),
                          ),
                        ],
                      ),
                    ),
                  if (_specs.length < _maxSpecs)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final p in _presets)
                          if (!usedLabels.contains(p.toLowerCase()))
                            ActionChip(
                              avatar: const Icon(Icons.add_rounded, size: 16),
                              label: Text(p),
                              onPressed: () => _addSpec(p),
                            ),
                        ActionChip(
                          avatar: const Icon(Icons.tune_rounded, size: 16),
                          label: const Text('Custom'),
                          onPressed: _addSpec,
                        ),
                      ],
                    ),
                  const SizedBox(height: 18),
                  const _Label('How much do you want it?'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in WishPriority.values)
                        ChoiceChip(
                          label: Text('${p.emoji} ${p.label}'),
                          selected: _priority == p,
                          onSelected: (sel) => setState(() => _priority = sel ? p : null),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _Label('Quantity'),
                          Row(
                            children: [
                              IconButton.filledTonal(
                                onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                                icon: const Icon(Icons.remove_rounded),
                              ),
                              SizedBox(
                                width: 36,
                                child: Text('$_quantity',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                              ),
                              IconButton.filledTonal(
                                onPressed: _quantity < 20 ? () => setState(() => _quantity++) : null,
                                icon: const Icon(Icons.add_rounded),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: TextField(
                            controller: _budget,
                            maxLength: 40,
                            decoration: const InputDecoration(
                              labelText: 'Approx. price',
                              hintText: 'e.g. ₹1,500',
                              counterText: '',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _link,
                    maxLength: 500,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Product link (optional)',
                      prefixIcon: Icon(Icons.link_rounded),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _notes,
                    maxLength: 300,
                    maxLines: 3,
                    minLines: 1,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Anything else? (optional)',
                      hintText: 'e.g. any colour except pink is fine',
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: GlowButton(
                  label: widget.initial == null ? 'Add to my list' : 'Update product',
                  icon: Icons.check_rounded,
                  gradient: DesignTokens.greenGradient,
                  onPressed: _title.text.trim().isEmpty ? null : _submit,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: DesignTokens.warmGold)),
      );
}
