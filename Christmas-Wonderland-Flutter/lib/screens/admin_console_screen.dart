import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../services/api_client.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';
import 'admin_activities_screen.dart';
import 'admin_tasks_screen.dart';

class AdminConsoleScreen extends ConsumerStatefulWidget {
  const AdminConsoleScreen({super.key});

  @override
  ConsumerState<AdminConsoleScreen> createState() => _AdminConsoleScreenState();
}

class _AdminConsoleScreenState extends ConsumerState<AdminConsoleScreen> {
  bool _busy = false;
  Map<String, dynamic>? _stats;
  List<Map<String, dynamic>>? _mapping;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final s = await ref.read(apiClientProvider).adminGetStats();
      if (mounted) setState(() => _stats = s);
    } catch (_) {
      if (mounted) showFestiveSnack(context, 'Couldn\'t load event stats.', error: true);
    }
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _autoComplete() async {
    final unpicked = _stats?['unpickedCount'] ?? 'all remaining';
    if (!await _confirm(
      'Auto-complete the draw?',
      'This randomly assigns a child to $unpicked participants who haven\'t drawn yet. It can\'t be undone.',
      'Assign',
    )) {
      return;
    }
    setState(() => _busy = true);
    try {
      final count = await ref.read(apiClientProvider).adminAutoComplete();
      if (!mounted) return;
      ref.read(sceneProvider.notifier).burst(4);
      showFestiveSnack(context, 'Auto-completed $count picks.');
      await _loadStats();
    } catch (_) {
      if (mounted) showFestiveSnack(context, 'Auto-complete failed.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleReveal(bool value) async {
    if (!await _confirm(
      value ? 'Open the Grand Reveal now?' : 'Close the Grand Reveal?',
      value
          ? 'Everyone will immediately see who their Secret Santa is, and everyone gets an email saying the reveal is open (sent only once).'
          : 'Santas will be hidden again until the scheduled reveal time.',
      value ? 'Reveal' : 'Hide',
    )) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(apiClientProvider).adminSetRevealed(value);
      if (value) ref.read(sceneProvider.notifier).burst(8);
      await _loadStats();
    } catch (_) {
      if (mounted) showFestiveSnack(context, 'Couldn\'t update the reveal.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _afterEmailJob(Future<Map<String, dynamic>> job) async {
    setState(() => _busy = true);
    try {
      final res = await job;
      if (!mounted) return;
      final n = res['recipients'] ?? 0;
      final enabled = res['emailEnabled'] != false;
      showFestiveSnack(
        context,
        n == 0
            ? 'Nobody to email.'
            : enabled
                ? 'Sending to $n ${n == 1 ? 'person' : 'people'}. The elves are on it! ✉️'
                : 'Email isn\'t configured on the server, so $n emails were only logged.',
        error: !enabled,
      );
    } on NetworkException catch (e) {
      if (mounted) showFestiveSnack(context, e.message, error: true);
    } catch (_) {
      if (mounted) showFestiveSnack(context, 'Couldn\'t send emails.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendDrawReminder() async {
    final pending = _stats?['unpickedCount'];
    if (!await _confirm(
      'Send a draw reminder?',
      'Emails ${pending ?? 'everyone'} participant${pending == 1 ? '' : 's'} who haven\'t drawn their Secret Santa child yet.',
      'Send',
    )) {
      return;
    }
    await _afterEmailJob(ref.read(apiClientProvider).adminSendDrawReminder());
  }

  Future<void> _broadcast() async {
    final draft = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _BroadcastDialog(recipients: _stats?['participantCount'] as int?),
    );
    if (draft == null || !mounted) return;
    await _afterEmailJob(ref.read(apiClientProvider).adminBroadcast(draft.$1, draft.$2));
  }

  Future<void> _loadMapping() async {
    if (!await _confirm(
      'View the full mapping?',
      'This shows who picked whom. Every view is recorded in the audit log.',
      'Show',
    )) {
      return;
    }
    setState(() => _busy = true);
    try {
      final list = await ref.read(apiClientProvider).adminGetMapping();
      if (mounted) setState(() => _mapping = list);
    } catch (_) {
      if (mounted) showFestiveSnack(context, 'Failed to load mapping.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    final filtered = (_mapping ?? [])
        .where((r) =>
            _search.isEmpty ||
            '${r['pickerName']} ${r['receiverName']}'.toLowerCase().contains(_search.toLowerCase()))
        .toList();

    return FestiveScaffold(
      title: 'Admin Console',
      mode: SceneMode.calm,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
        children: [
          if (s == null)
            const Padding(padding: EdgeInsets.all(24), child: OrnamentLoader(label: 'Counting elves…'))
          else ...[
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.7,
              children: [
                _StatTile('👥', 'Participants', '${s['participantCount']}'),
                _StatTile('🎁', 'Drawn', '${s['pickedCount']}'),
                _StatTile('⏳', 'Still to draw', '${s['unpickedCount']}'),
                _StatTile('💝', 'Wishlists', '${s['wishlistCount']}'),
                _StatTile('✉️', 'Letters sent', '${s['mailCount']}'),
                _StatTile('⭐', 'Points awarded', '${s['totalPoints']}'),
              ].animate(interval: 60.ms).fadeIn().scaleXY(begin: 0.9, end: 1),
            ),
            const SizedBox(height: 12),
            FrostedCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Draw progress ${s['percentage']}%', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  CandyCaneProgress(value: ((s['percentage'] as num?) ?? 0) / 100),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FrostedCard(
              padding: const EdgeInsets.fromLTRB(18, 6, 8, 6),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: s['isRevealed'] == true,
                onChanged: _busy ? null : _toggleReveal,
                title: const Text('Grand Reveal open', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text(
                  'Opens automatically at the scheduled time',
                  style: TextStyle(color: DesignTokens.mutedText, fontSize: 12.5),
                ),
              ),
            ),
          ],
          const SectionTitle('Activities', emoji: '🎄'),
          FrostedCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AdminActivitiesScreen()),
            ),
            child: const Row(
              children: [
                Text('🎄', style: TextStyle(fontSize: 30)),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Missions, news & trivia', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      SizedBox(height: 2),
                      Text(
                        'Add, edit or switch off daily missions, Village announcements and trivia questions.',
                        style: TextStyle(color: DesignTokens.mutedText, fontSize: 12.5, height: 1.35),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: Colors.white54),
              ],
            ),
          ),
          const SectionTitle('Tasks', emoji: '📋'),
          FrostedCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AdminTasksScreen()),
            ),
            child: const Row(
              children: [
                Text('📋', style: TextStyle(fontSize: 30)),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Assign & track tasks', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      SizedBox(height: 2),
                      Text(
                        'Give tasks to everyone, a group or specific people, and see who has finished.',
                        style: TextStyle(color: DesignTokens.mutedText, fontSize: 12.5, height: 1.35),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: Colors.white54),
              ],
            ),
          ),
          const SectionTitle('Email participants', emoji: '✉️'),
          FrostedCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Letters in North Pole Mail and the Grand Reveal are emailed automatically. '
                  'Use these for reminders and announcements.',
                  style: TextStyle(color: DesignTokens.mutedText, fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 12),
                GlowButton(
                  label: 'Remind people to draw',
                  icon: Icons.notifications_active_rounded,
                  gradient: DesignTokens.goldGradient,
                  foreground: const Color(0xFF2A1A00),
                  shine: false,
                  onPressed: _busy ? null : _sendDrawReminder,
                ),
                const SizedBox(height: 10),
                GlowButton(
                  label: 'Email everyone',
                  icon: Icons.campaign_rounded,
                  gradient: DesignTokens.iceGradient,
                  foreground: const Color(0xFF06223A),
                  shine: false,
                  onPressed: _busy ? null : _broadcast,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlowButton(
            label: 'Auto-complete unmatched picks',
            icon: Icons.auto_fix_high_rounded,
            loading: _busy,
            onPressed: _autoComplete,
          ),
          const SizedBox(height: 12),
          GlowButton(
            label: 'View full mapping (audited)',
            icon: Icons.visibility_rounded,
            gradient: DesignTokens.greenGradient,
            shine: false,
            onPressed: _busy ? null : _loadMapping,
          ),
          if (_mapping != null) ...[
            const SectionTitle('Mapping', emoji: '🗺️'),
            TextField(
              decoration: const InputDecoration(hintText: 'Filter by name…', prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (v) => setState(() => _search = v),
            ),
            const SizedBox(height: 10),
            for (final row in filtered)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FrostedCard(
                  blur: false,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('${row['pickerName']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('🎁 →', style: TextStyle(color: DesignTokens.warmGold)),
                      ),
                      Expanded(
                        child: Text(
                          '${row['receiverName']}',
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String emoji;
  final String label;
  final String value;
  const _StatTile(this.emoji, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return FrostedCard(
      blur: false,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 26)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: DesignTokens.display(26, color: DesignTokens.warmGold, glow: false)),
                Text(label, style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BroadcastDialog extends StatefulWidget {
  final int? recipients;
  const _BroadcastDialog({this.recipients});

  @override
  State<_BroadcastDialog> createState() => _BroadcastDialogState();
}

class _BroadcastDialogState extends State<_BroadcastDialog> {
  final _subject = TextEditingController();
  final _message = TextEditingController();

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  bool get _valid => _subject.text.trim().isNotEmpty && _message.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final n = widget.recipients;
    return AlertDialog(
      title: const Text('Email everyone'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              n == null ? 'Sent to every participant.' : 'Sent to all $n participants, one email each.',
              style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _subject,
              maxLength: 150,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Subject, e.g. Gift exchange on Friday!'),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _message,
              minLines: 4,
              maxLines: 8,
              maxLength: 5000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Your message…'),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _valid ? () => Navigator.pop(context, (_subject.text.trim(), _message.text.trim())) : null,
          child: const Text('Send'),
        ),
      ],
    );
  }
}
