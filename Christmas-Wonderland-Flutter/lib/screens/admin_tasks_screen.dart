import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../services/api_client.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _shortDate(String iso) {
  final d = DateTime.parse(iso).toLocal();
  return '${d.day} ${_months[d.month - 1]}';
}

const _audienceLabels = {
  'ALL': 'Everyone',
  'Employee': 'Employees',
  'Intern': 'Interns',
  'Consultant': 'Consultants',
  'PEOPLE': 'Specific people',
};

/// Admin only: every task with its progress, and a button to assign a new one.
class AdminTasksScreen extends ConsumerStatefulWidget {
  const AdminTasksScreen({super.key});

  @override
  ConsumerState<AdminTasksScreen> createState() => _AdminTasksScreenState();
}

class _AdminTasksScreenState extends ConsumerState<AdminTasksScreen> {
  List<Map<String, dynamic>>? _tasks;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final list = await ref.read(apiClientProvider).adminGetTasks();
      if (mounted) setState(() => _tasks = list);
    } catch (_) {
      if (mounted) setState(() => _error = 'Couldn\'t load tasks.');
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = _tasks;
    return FestiveScaffold(
      title: 'Tasks',
      mode: SceneMode.calm,
      bottomBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: GlowButton(
          label: 'Assign a new task',
          icon: Icons.add_task_rounded,
          onPressed: () => _open(const CreateTaskScreen()),
        ),
      ),
      body: _error != null
          ? ErrorRetry(message: _error!, onRetry: _load)
          : tasks == null
              ? const OrnamentLoader(label: 'Gathering tasks…')
              : tasks.isEmpty
                  ? const EmptyState(
                      emoji: '📋',
                      title: 'No tasks yet',
                      message: 'Assign a task to everyone, a group, or specific people. '
                          'They\'ll see it on their Missions tab and earn points when it\'s done.',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      color: DesignTokens.warmGold,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                        itemCount: tasks.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => _TaskRow(
                          task: tasks[i],
                          onTap: () => _open(TaskDetailScreen(taskId: tasks[i]['id'] as int)),
                        ).animate().fadeIn(delay: (50 * i).ms).slideY(begin: 0.05),
                      ),
                    ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  final Map<String, dynamic> task;
  final VoidCallback onTap;
  const _TaskRow({required this.task, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final total = (task['assignees'] as num?)?.toInt() ?? 0;
    final done = (task['completed'] as num?)?.toInt() ?? 0;
    final due = task['dueAt'] as String?;
    return FrostedCard(
      blur: false,
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(task['title'] as String? ?? '',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white54),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Tag(_audienceLabels[task['audience']] ?? '', color: DesignTokens.ice, icon: Icons.group_rounded),
              Tag('+${task['pointsReward']} pts', icon: Icons.star_rounded),
              if (due != null) Tag('Due ${_shortDate(due)}', color: DesignTokens.aurora, icon: Icons.event_rounded),
            ],
          ),
          const SizedBox(height: 12),
          CandyCaneProgress(value: total == 0 ? 0 : done / total, height: 10),
          const SizedBox(height: 6),
          Text('$done of $total done',
              style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Form for assigning a new task.
class CreateTaskScreen extends ConsumerStatefulWidget {
  const CreateTaskScreen({super.key});

  @override
  ConsumerState<CreateTaskScreen> createState() => _CreateTaskScreenState();
}

class _CreateTaskScreenState extends ConsumerState<CreateTaskScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  int _points = 20;
  DateTime? _due;
  String _audience = 'ALL';
  final Set<int> _people = {};
  List<Map<String, dynamic>>? _everyone;
  bool _notify = true;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  bool get _valid =>
      _title.text.trim().isNotEmpty && (_audience != 'PEOPLE' || _people.isNotEmpty);

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? now.add(const Duration(days: 3)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    // Due at the end of the chosen day.
    if (picked != null) setState(() => _due = DateTime(picked.year, picked.month, picked.day, 23, 59));
  }

  Future<void> _pickPeople() async {
    try {
      _everyone ??= await ref.read(apiClientProvider).adminGetParticipants();
    } catch (_) {
      if (mounted) showFestiveSnack(context, 'Couldn\'t load participants.', error: true);
      return;
    }
    if (!mounted) return;
    final chosen = await showDialog<Set<int>>(
      context: context,
      builder: (_) => _PeoplePicker(everyone: _everyone!, initial: _people),
    );
    if (chosen != null) {
      setState(() => _people
        ..clear()
        ..addAll(chosen));
    }
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      final res = await ref.read(apiClientProvider).adminCreateTask(
            title: _title.text.trim(),
            description: _description.text.trim(),
            pointsReward: _points,
            dueAt: _due,
            audience: _audience,
            participantIds: _audience == 'PEOPLE' ? _people.toList() : null,
            notify: _notify,
          );
      if (!mounted) return;
      final n = res['assignees'] ?? 0;
      final emailed = (res['emailed'] as num?)?.toInt() ?? 0;
      ref.read(sceneProvider.notifier).burst(4);
      showFestiveSnack(
        context,
        'Task assigned to $n ${n == 1 ? 'person' : 'people'}'
        '${_notify ? (emailed > 0 ? ', emailing $emailed' : ' (no emails sent)') : ''}. 📋',
      );
      Navigator.of(context).pop();
    } on NetworkException catch (e) {
      if (mounted) showFestiveSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FestiveScaffold(
      title: 'New task',
      mode: SceneMode.calm,
      bottomBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: GlowButton(
          label: 'Assign task',
          icon: Icons.send_rounded,
          loading: _saving,
          onPressed: _valid && !_saving ? _submit : null,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          FrostedCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _title,
                  maxLength: 150,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Task title, e.g. Decorate your desk'),
                  onChanged: (_) => setState(() {}),
                ),
                TextField(
                  controller: _description,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Details (optional)'),
                ),
              ],
            ),
          ),
          const SectionTitle('Points', emoji: '⭐'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in const [0, 10, 20, 30, 50, 100])
                ChoiceChip(
                  label: Text(p == 0 ? 'No points' : '$p'),
                  selected: _points == p,
                  onSelected: (_) => setState(() => _points = p),
                ),
            ],
          ),
          const SectionTitle('Due date', emoji: '📅'),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _pickDue,
                icon: const Icon(Icons.event_rounded),
                label: Text(_due == null ? 'No due date' : 'Due ${_shortDate(_due!.toIso8601String())}'),
              ),
              if (_due != null)
                IconButton(
                  tooltip: 'Remove due date',
                  onPressed: () => setState(() => _due = null),
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
          const SectionTitle('Assign to', emoji: '👥'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in _audienceLabels.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _audience == e.key,
                  onSelected: (_) {
                    setState(() => _audience = e.key);
                    if (e.key == 'PEOPLE' && _people.isEmpty) _pickPeople();
                  },
                ),
            ],
          ),
          if (_audience == 'PEOPLE') ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _pickPeople,
              icon: const Icon(Icons.person_search_rounded),
              label: Text(_people.isEmpty ? 'Choose people' : '${_people.length} chosen · change'),
            ),
          ],
          const SizedBox(height: 12),
          FrostedCard(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _notify,
              onChanged: (v) => setState(() => _notify = v),
              title: const Text('Email them about it', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text(
                'People without an email address still see it in the app.',
                style: TextStyle(color: DesignTokens.mutedText, fontSize: 12.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PeoplePicker extends StatefulWidget {
  final List<Map<String, dynamic>> everyone;
  final Set<int> initial;
  const _PeoplePicker({required this.everyone, required this.initial});

  @override
  State<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<_PeoplePicker> {
  late final Set<int> _chosen = {...widget.initial};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final list = widget.everyone
        .where((p) => q.isEmpty || (p['name'] as String).toLowerCase().contains(q))
        .toList();
    return AlertDialog(
      title: Text('Choose people (${_chosen.length})'),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      content: SizedBox(
        width: 420,
        height: 460,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Search by name…', prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final p = list[i];
                  final id = p['id'] as int;
                  return CheckboxListTile(
                    dense: true,
                    value: _chosen.contains(id),
                    onChanged: (v) => setState(() => v == true ? _chosen.add(id) : _chosen.remove(id)),
                    title: Text(p['name'] as String),
                    subtitle: Text(
                      '${p['category']}${p['hasEmail'] == true ? '' : ' · no email'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(onPressed: () => Navigator.pop(context, _chosen), child: const Text('Done')),
      ],
    );
  }
}

/// Who has and hasn't done a task; lets the admin withdraw it.
class TaskDetailScreen extends ConsumerStatefulWidget {
  final int taskId;
  const TaskDetailScreen({super.key, required this.taskId});

  @override
  ConsumerState<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends ConsumerState<TaskDetailScreen> {
  Map<String, dynamic>? _task;
  String? _error;
  bool _showDone = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final t = await ref.read(apiClientProvider).adminGetTask(widget.taskId);
      if (mounted) setState(() => _task = t);
    } catch (_) {
      if (mounted) setState(() => _error = 'Couldn\'t load this task.');
    }
  }

  Future<void> _withdraw() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Withdraw this task?'),
        content: const Text('It disappears for everyone. Points already earned are kept.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Withdraw')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(apiClientProvider).adminWithdrawTask(widget.taskId);
      if (!mounted) return;
      showFestiveSnack(context, 'Task withdrawn.');
      Navigator.of(context).pop();
    } on NetworkException catch (e) {
      if (mounted) showFestiveSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _task;
    final people = ((t?['people'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final done = people.where((p) => p['done'] == true).toList();
    final pending = people.where((p) => p['done'] != true).toList();
    final shown = _showDone ? done : pending;

    return FestiveScaffold(
      title: 'Task progress',
      mode: SceneMode.calm,
      actions: [
        if (t != null)
          IconButton(
            tooltip: 'Withdraw task',
            onPressed: _withdraw,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
      ],
      body: _error != null
          ? ErrorRetry(message: _error!, onRetry: _load)
          : t == null
              ? const OrnamentLoader(label: 'Checking the list twice…')
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  children: [
                    FrostedCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t['title'] as String? ?? '', style: DesignTokens.display(26, glow: false)),
                          if ((t['description'] as String? ?? '').isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(t['description'] as String,
                                style: const TextStyle(color: DesignTokens.mutedText, height: 1.4)),
                          ],
                          const SizedBox(height: 12),
                          CandyCaneProgress(value: people.isEmpty ? 0 : done.length / people.length),
                          const SizedBox(height: 6),
                          Text('${done.length} of ${people.length} done',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(value: false, label: Text('Not done (${pending.length})')),
                        ButtonSegment(value: true, label: Text('Done (${done.length})')),
                      ],
                      selected: {_showDone},
                      onSelectionChanged: (s) => setState(() => _showDone = s.first),
                    ),
                    const SizedBox(height: 10),
                    if (shown.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _showDone ? 'Nobody has finished yet.' : 'Everyone has finished! 🎉',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: DesignTokens.mutedText),
                        ),
                      )
                    else
                      for (final p in shown)
                        ListTile(
                          leading: OrnamentAvatar(
                            name: p['name'] as String? ?? '',
                            size: 36,
                            gradient: categoryGradient(p['category'] as String? ?? ''),
                          ),
                          title: Text(p['name'] as String? ?? ''),
                          subtitle: Text(
                            p['done'] == true && p['completedAt'] != null
                                ? 'Done ${_shortDate(p['completedAt'] as String)}'
                                : (p['category'] as String? ?? ''),
                            style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12.5),
                          ),
                          trailing: p['done'] == true
                              ? const Icon(Icons.check_circle_rounded, color: DesignTokens.mint)
                              : null,
                        ),
                  ],
                ),
    );
  }
}
