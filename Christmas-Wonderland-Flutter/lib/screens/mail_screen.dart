import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';

class MailScreen extends ConsumerStatefulWidget {
  const MailScreen({super.key});

  @override
  ConsumerState<MailScreen> createState() => _MailScreenState();
}

class _MailScreenState extends ConsumerState<MailScreen> {
  final _msgCtrl = TextEditingController();
  final _scroll = ScrollController();
  Timer? _pollTimer;
  bool _loading = true;
  bool _sending = false;
  String _activeThread = 'CHILD';
  Map<String, dynamic> _threads = {};
  String _lastSignature = '';

  static const _reactions = ['❤️', '😂', '🎄', '🎁', '😮', '👏'];
  static const _quickNotes = [
    'Merry Christmas! 🎄',
    'Any hints for me? 🤔',
    'Your gift is on its way 🛷',
    'Thank you so much! 🎁',
  ];

  @override
  void initState() {
    super.initState();
    _load();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = _threads.isEmpty);
    try {
      final res = await ref.read(apiClientProvider).getMailThreads();
      if (!mounted) return;
      // Only rebuild (and scroll) when something actually changed.
      final signature = jsonEncode(res);
      if (signature == _lastSignature && !_loading) return;
      _lastSignature = signature;
      setState(() {
        _threads = res;
        _loading = false;
      });
      _scrollToBottom();
    } catch (_) {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _msgCtrl.text).trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref.read(apiClientProvider).sendMail(_activeThread, text);
      _msgCtrl.clear();
      HapticFeedback.lightImpact();
      await _load(silent: true);
    } catch (e) {
      if (mounted) showFestiveSnack(context, 'Your letter got lost in the snow. Try again.', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _react(Map<String, dynamic> message) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: FrostedCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('React to this letter', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var i = 0; i < _reactions.length; i++)
                    GestureDetector(
                      onTap: () => Navigator.pop(ctx, _reactions[i]),
                      child: Text(_reactions[i], style: const TextStyle(fontSize: 34))
                          .animate()
                          .scaleXY(begin: 0, end: 1, delay: (40 * i).ms, curve: Curves.elasticOut, duration: 600.ms),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null) return;
    try {
      await ref.read(apiClientProvider).reactToMail(message['id'] as int, chosen);
      HapticFeedback.selectionClick();
      await _load(silent: true);
    } catch (_) {
      if (mounted) showFestiveSnack(context, 'Couldn\'t add your reaction.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SceneModeScope(
      mode: SceneMode.mail,
      child: SafeArea(bottom: false, child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const OrnamentLoader(label: 'Sorting the North Pole post…');

    final messages = ((_activeThread == 'CHILD' ? _threads['childThread'] : _threads['santaThread'])
                as List<dynamic>? ??
            [])
        .cast<Map<String, dynamic>>();
    final hasThread = _activeThread == 'CHILD'
        ? _threads['hasChildThread'] == true
        : _threads['hasSantaThread'] == true;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Text('North Pole Mail', style: DesignTokens.display(34)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: _ThreadToggle(
            value: _activeThread,
            onChanged: (v) {
              setState(() => _activeThread = v);
              _scrollToBottom();
            },
          ),
        ),
        Expanded(
          child: !hasThread
              ? EmptyState(
                  emoji: _activeThread == 'CHILD' ? '🎁' : '🦌',
                  title: _activeThread == 'CHILD' ? 'No child yet' : 'Santa is still on the way',
                  message: _activeThread == 'CHILD'
                      ? 'Draw your Secret Santa child to start writing to them anonymously.'
                      : 'Your Secret Santa hasn\'t drawn you yet. Their letters will land here.',
                )
              : messages.isEmpty
                  ? EmptyState(
                      emoji: '✉️',
                      title: 'An empty mailbox',
                      message: _activeThread == 'CHILD'
                          ? 'Send the first note! Your name stays secret.'
                          : 'Write to your Santa! They won\'t know it\'s you either way.',
                    )
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                      itemCount: messages.length,
                      itemBuilder: (context, i) => _Bubble(
                        message: messages[i],
                        onLongPress: messages[i]['isMine'] == true ? null : () => _react(messages[i]),
                      ),
                    ),
        ),
        if (hasThread) ...[
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: _quickNotes.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ActionChip(
                label: Text(_quickNotes[i]),
                onPressed: _sending ? null : () => _send(_quickNotes[i]),
              ),
            ),
          ),
          Padding(
            // The floating nav bar hides behind the keyboard, so drop its gap then.
            padding: EdgeInsets.fromLTRB(12, 8, 12, View.of(context).viewInsets.bottom > 0 ? 10 : 96),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 1000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Write an anonymous letter…',
                      counterText: '',
                      prefixIcon: Icon(Icons.edit_note_rounded),
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                Pressable(
                  onTap: _send,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: DesignTokens.goldGradient,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: DesignTokens.warmGold.withValues(alpha: 0.5), blurRadius: 14)],
                    ),
                    alignment: Alignment.center,
                    child: _sending
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4, color: Color(0xFF4A2800)),
                          )
                        : const Icon(Icons.send_rounded, color: Color(0xFF4A2800)),
                  ),
                ),
              ],
            ),
          ),
        ] else
          const SizedBox(height: 96),
      ],
    );
  }
}

class _ThreadToggle extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _ThreadToggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isChild = value == 'CHILD';
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1428).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white12),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutBack,
            alignment: isChild ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              child: Container(
                decoration: BoxDecoration(
                  gradient: isChild ? DesignTokens.redGradient : DesignTokens.greenGradient,
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (key, label) in [('CHILD', '🎁  To my child'), ('SANTA', '🎅  From my Santa')])
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onChanged(key);
                    },
                    child: Center(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: value == key ? Colors.white : Colors.white60,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final Map<String, dynamic> message;
  final VoidCallback? onLongPress;
  const _Bubble({required this.message, this.onLongPress});

  String _time(String? iso) {
    final t = iso == null ? null : DateTime.tryParse(iso)?.toLocal();
    if (t == null) return '';
    final now = DateTime.now();
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    if (t.year == now.year && t.month == now.month && t.day == now.day) return '$hh:$mm';
    return '${t.day}/${t.month} $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final isMine = message['isMine'] == true;
    final reaction = message['reaction'] as String?;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                margin: EdgeInsets.only(bottom: reaction != null ? 20 : 10),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                decoration: BoxDecoration(
                  gradient: isMine
                      ? const LinearGradient(colors: [Color(0xFF1F7A55), Color(0xFF145C40)])
                      : null,
                  color: isMine ? null : const Color(0xFFFFF8E7),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(20),
                    topRight: const Radius.circular(20),
                    bottomLeft: Radius.circular(isMine ? 20 : 4),
                    bottomRight: Radius.circular(isMine ? 4 : 20),
                  ),
                  boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMine ? 'You' : '✉️  ${message['senderLabel'] ?? ''}',
                      style: TextStyle(
                        color: isMine ? DesignTokens.warmGold : DesignTokens.berry,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      message['body'] as String? ?? '',
                      style: TextStyle(
                        color: isMine ? Colors.white : const Color(0xFF2A1A12),
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Text(
                        _time(message['createdAt'] as String?),
                        style: TextStyle(
                          fontSize: 10.5,
                          color: isMine ? Colors.white54 : Colors.black38,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (reaction != null)
                Positioned(
                  bottom: 2,
                  right: isMine ? null : 10,
                  left: isMine ? 10 : null,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF13203A),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(reaction, style: const TextStyle(fontSize: 16)),
                  ).animate().scaleXY(begin: 0, end: 1, curve: Curves.elasticOut, duration: 600.ms),
                ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.15, curve: Curves.easeOutCubic);
  }
}
