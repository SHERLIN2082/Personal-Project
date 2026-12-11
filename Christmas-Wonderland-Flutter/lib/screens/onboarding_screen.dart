import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';

/// North Pole Quiz: one playful question per page. Answers become clues
/// for whoever drew you.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pc = PageController();
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  int _page = 0;
  List<Map<String, dynamic>> _questions = [];
  final Map<int, String> _selected = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final qs = await ref.read(apiClientProvider).getOnboardingQuestions();
      if (!mounted) return;
      for (final q in qs) {
        final ans = q['myAnswer'] as String?;
        if (ans != null && ans.isNotEmpty) _selected[q['id'] as int] = ans;
      }
      setState(() {
        _questions = qs;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load quiz questions.';
        _loading = false;
      });
    }
  }

  void _choose(int qId, String option) {
    HapticFeedback.selectionClick();
    setState(() => _selected[qId] = option);
    if (_page < _questions.length - 1) {
      Future.delayed(const Duration(milliseconds: 380), () {
        if (mounted) _pc.nextPage(duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
      });
    }
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final payload = _selected.entries.map((e) => {'questionId': e.key, 'answerText': e.value}).toList();
      final pts = await ref.read(apiClientProvider).submitOnboardingAnswers(payload);
      if (!mounted) return;
      if (pts > 0) {
        celebratePoints(context, ref, pts, label: 'Quiz complete!');
      } else {
        showFestiveSnack(context, 'Answers updated!');
      }
      await Future.delayed(const Duration(milliseconds: 900));
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) showFestiveSnack(context, 'Could not save answers. Please try again.', error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FestiveScaffold(
      title: 'North Pole Quiz',
      mode: SceneMode.games,
      body: _loading
          ? const OrnamentLoader()
          : _error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : _questions.isEmpty
                  ? const EmptyState(emoji: '❓', title: 'No questions yet', message: 'The elves are still writing them!')
                  : _quiz(),
    );
  }

  Widget _quiz() {
    final allAnswered = _questions.every((q) => _selected.containsKey(q['id']));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Row(
            children: [
              Text(
                'Question ${_page + 1} of ${_questions.length}',
                style: const TextStyle(fontWeight: FontWeight.w700, color: DesignTokens.warmGold),
              ),
              const SizedBox(width: 12),
              Expanded(child: CandyCaneProgress(value: (_page + 1) / _questions.length, height: 10)),
            ],
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pc,
            itemCount: _questions.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) {
              final q = _questions[i];
              final qId = q['id'] as int;
              final options = ((q['options'] as List<dynamic>?) ?? []).cast<String>();
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Tag('+${q['pointsReward'] ?? 0} pts', icon: Icons.star_rounded),
                    const SizedBox(height: 12),
                    Text(q['questionText'] as String, style: DesignTokens.display(34)),
                    const SizedBox(height: 22),
                    for (var o = 0; o < options.length; o++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _OptionCard(
                          text: options[o],
                          letter: String.fromCharCode(65 + o),
                          selected: _selected[qId] == options[o],
                          onTap: () => _choose(qId, options[o]),
                        ).animate().fadeIn(delay: (80 * o).ms).slideX(begin: 0.08),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: GlowButton(
            label: allAnswered ? 'Save my answers' : 'Answer all ${_questions.length} to finish',
            icon: Icons.check_rounded,
            gradient: DesignTokens.greenGradient,
            loading: _submitting,
            onPressed: allAnswered ? _submit : null,
          ),
        ),
      ],
    );
  }
}

class _OptionCard extends StatelessWidget {
  final String text;
  final String letter;
  final bool selected;
  final VoidCallback onTap;

  const _OptionCard({
    required this.text,
    required this.letter,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          gradient: selected ? DesignTokens.goldGradient : null,
          color: selected ? null : const Color(0xFF0A1428).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? Colors.white : Colors.white24),
          boxShadow: selected ? [BoxShadow(color: DesignTokens.warmGold.withValues(alpha: 0.5), blurRadius: 18)] : null,
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? const Color(0xFF4A2800) : Colors.white12,
              ),
              alignment: Alignment.center,
              child: Text(
                letter,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected ? DesignTokens.warmGold : Colors.white70,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: selected ? const Color(0xFF3A2000) : DesignTokens.creamText,
                ),
              ),
            ),
            if (selected) const Icon(Icons.check_circle_rounded, color: Color(0xFF4A2800)),
          ],
        ),
      ),
    );
  }
}
