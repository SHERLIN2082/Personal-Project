import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../services/api_client.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';

/// Admin only: add, edit and switch on/off missions, announcements and trivia.
class AdminActivitiesScreen extends ConsumerStatefulWidget {
  const AdminActivitiesScreen({super.key});

  @override
  ConsumerState<AdminActivitiesScreen> createState() => _AdminActivitiesScreenState();
}

class _AdminActivitiesScreenState extends ConsumerState<AdminActivitiesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  Map<String, dynamic>? _data;
  String? _error;

  static const _kinds = ['missions', 'announcements', 'trivia'];

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await ref.read(apiClientProvider).adminGetActivities();
      if (mounted) setState(() => _data = d);
    } catch (_) {
      if (mounted) setState(() => _error = 'Couldn\'t load activities.');
    }
  }

  List<Map<String, dynamic>> _items(String kind) =>
      ((_data?[kind] as List?) ?? const []).cast<Map<String, dynamic>>();

  Future<void> _toggle(String kind, Map<String, dynamic> item, bool on) async {
    setState(() => item['isActive'] = on);
    try {
      await ref.read(apiClientProvider).adminSetActivityActive(kind, item['id'] as int, on);
    } on NetworkException catch (e) {
      if (!mounted) return;
      setState(() => item['isActive'] = !on);
      showFestiveSnack(context, e.message, error: true);
    }
  }

  Future<void> _edit(String kind, [Map<String, dynamic>? item]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ActivityEditor(kind: kind, item: item),
    );
    if (saved == true && mounted) {
      showFestiveSnack(context, item == null ? 'Added! 🎉' : 'Saved.');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kinds[_tabs.index];
    return FestiveScaffold(
      title: 'Activities',
      mode: SceneMode.calm,
      bottomBar: _data == null
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: GlowButton(
                label: switch (kind) {
                  'missions' => 'Add a mission',
                  'announcements' => 'Add an announcement',
                  _ => 'Add a trivia question',
                },
                icon: Icons.add_rounded,
                onPressed: () => _edit(kind),
              ),
            ),
      body: _error != null
          ? ErrorRetry(message: _error!, onRetry: _load)
          : _data == null
              ? const OrnamentLoader(label: 'Opening the workshop…')
              : Column(
                  children: [
                    TabBar(
                      controller: _tabs,
                      indicatorColor: DesignTokens.warmGold,
                      labelColor: DesignTokens.warmGold,
                      unselectedLabelColor: DesignTokens.mutedText,
                      tabs: [
                        Tab(text: 'Missions (${_items('missions').length})'),
                        Tab(text: 'News (${_items('announcements').length})'),
                        Tab(text: 'Trivia (${_items('trivia').length})'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabs,
                        children: [for (final k in _kinds) _list(k)],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _list(String kind) {
    final items = _items(kind);
    final hint = switch (kind) {
      'missions' => 'Everyone gets one new mission a day, in this order, from the ones switched on.',
      'announcements' => 'Switched-on announcements show on everyone\'s Village screen.',
      _ => 'Switched-on questions appear in Trivia. Each person can answer each one once.',
    };
    return RefreshIndicator(
      onRefresh: _load,
      color: DesignTokens.warmGold,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(hint, style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12.5, height: 1.4)),
          const SizedBox(height: 10),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nothing here yet.', textAlign: TextAlign.center),
            ),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FrostedCard(
                blur: false,
                onTap: () => _edit(kind, item),
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Opacity(
                        opacity: item['isActive'] == true ? 1 : 0.5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (kind == 'trivia' ? item['questionText'] : item['title']) as String? ?? '',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              switch (kind) {
                                'missions' => '${item['category']} · ${item['pointsReward']} pts',
                                'announcements' => item['body'] as String? ?? '',
                                _ => 'Answer: ${item['correctOption']} · ${item['pointsReward']} pts',
                              },
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Switch(
                      value: item['isActive'] == true,
                      onChanged: (v) => _toggle(kind, item, v),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Add or edit one mission, announcement or trivia question.
class _ActivityEditor extends ConsumerStatefulWidget {
  final String kind;
  final Map<String, dynamic>? item;
  const _ActivityEditor({required this.kind, this.item});

  @override
  ConsumerState<_ActivityEditor> createState() => _ActivityEditorState();
}

class _ActivityEditorState extends ConsumerState<_ActivityEditor> {
  late final Map<String, dynamic> _src = widget.item ?? const {};
  late final _title = TextEditingController(
      text: (widget.kind == 'trivia' ? _src['questionText'] : _src['title']) as String? ?? '');
  late final _body = TextEditingController(
      text: (widget.kind == 'announcements' ? _src['body'] : _src['description']) as String? ?? '');
  late final _category = TextEditingController(text: _src['category'] as String? ?? 'Kindness');
  late final List<TextEditingController> _options = [
    for (final o in ((_src['options'] as List?)?.cast<String>() ?? const ['', '', '']))
      TextEditingController(text: o),
  ];
  late int _correct = () {
    final opts = (_src['options'] as List?)?.cast<String>() ?? const [];
    final i = opts.indexOf(_src['correctOption'] as String? ?? '');
    return i < 0 ? 0 : i;
  }();
  late int _points = (_src['pointsReward'] as num?)?.toInt() ?? (widget.kind == 'trivia' ? 15 : 20);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_title, _body, _category, ..._options]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _valid {
    if (_title.text.trim().isEmpty) return false;
    switch (widget.kind) {
      case 'missions':
        return _body.text.trim().isNotEmpty && _category.text.trim().isNotEmpty;
      case 'announcements':
        return _body.text.trim().isNotEmpty;
      default:
        final filled = _options.where((c) => c.text.trim().isNotEmpty).length;
        return filled >= 2 && _options[_correct].text.trim().isNotEmpty;
    }
  }

  Future<void> _save() async {
    setState(() => (_saving = true, _error = null));
    final data = switch (widget.kind) {
      'missions' => {
          'title': _title.text.trim(),
          'description': _body.text.trim(),
          'category': _category.text.trim(),
          'pointsReward': _points,
        },
      'announcements' => {'title': _title.text.trim(), 'body': _body.text.trim()},
      _ => {
          'questionText': _title.text.trim(),
          'options': [for (final c in _options) if (c.text.trim().isNotEmpty) c.text.trim()],
          'correctOption': _options[_correct].text.trim(),
          'pointsReward': _points,
        },
    };
    try {
      await ref.read(apiClientProvider).adminSaveActivity(widget.kind, data, id: _src['id'] as int?);
      if (mounted) Navigator.pop(context, true);
    } on NetworkException catch (e) {
      if (mounted) setState(() => (_saving = false, _error = e.message));
    }
  }

  Widget _pointsPicker() => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final p in const [0, 10, 15, 20, 30, 50])
            ChoiceChip(label: Text('$p pts'), selected: _points == p, onSelected: (_) => setState(() => _points = p)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final isNew = widget.item == null;
    final noun = switch (widget.kind) {
      'missions' => 'mission',
      'announcements' => 'announcement',
      _ => 'trivia question',
    };
    void changed(String _) => setState(() {});

    return AlertDialog(
      title: Text(isNew ? 'New $noun' : 'Edit $noun'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _title,
                autofocus: isNew,
                maxLength: widget.kind == 'trivia' ? 500 : 255,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: widget.kind == 'trivia' ? 'Question' : 'Title'),
                onChanged: changed,
              ),
              if (widget.kind != 'trivia')
                TextField(
                  controller: _body,
                  minLines: 2,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: widget.kind == 'missions' ? 'What to do' : 'Message',
                  ),
                  onChanged: changed,
                ),
              if (widget.kind == 'missions') ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _category,
                  maxLength: 64,
                  decoration: const InputDecoration(labelText: 'Category (e.g. Kindness, Fun, Team)'),
                  onChanged: changed,
                ),
                _pointsPicker(),
              ],
              if (widget.kind == 'trivia') ...[
                const Text('Answers: tap the circle next to the correct one',
                    style: TextStyle(color: DesignTokens.mutedText, fontSize: 12.5)),
                for (var i = 0; i < _options.length; i++)
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Mark as the correct answer',
                        onPressed: () => setState(() => _correct = i),
                        icon: Icon(
                          _correct == i ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                          color: _correct == i ? DesignTokens.mint : Colors.white54,
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _options[i],
                          maxLength: 255,
                          decoration: InputDecoration(hintText: 'Answer ${i + 1}', counterText: ''),
                          onChanged: changed,
                        ),
                      ),
                      if (_options.length > 2)
                        IconButton(
                          tooltip: 'Remove answer',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () => setState(() {
                            _options.removeAt(i).dispose();
                            if (_correct >= _options.length) _correct = 0;
                          }),
                        ),
                    ],
                  ),
                if (_options.length < 6)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _options.add(TextEditingController())),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add an answer'),
                    ),
                  ),
                const SizedBox(height: 6),
                _pointsPicker(),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_error!, style: const TextStyle(color: DesignTokens.christmasRed)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _saving || !_valid ? null : _save,
          child: Text(_saving ? 'Saving…' : (isNew ? 'Add' : 'Save')),
        ),
      ],
    );
  }
}
