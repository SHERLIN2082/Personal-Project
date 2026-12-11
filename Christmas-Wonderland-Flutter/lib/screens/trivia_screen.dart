import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';

/// Festive trivia: one shot per question, points for correct answers.
class TriviaScreen extends ConsumerStatefulWidget {
  const TriviaScreen({super.key});

  @override
  ConsumerState<TriviaScreen> createState() => _TriviaScreenState();
}

class _TriviaScreenState extends ConsumerState<TriviaScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _questions = [];
  int _index = 0;
  String? _picked;
  bool? _correct;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await ref.read(apiClientProvider).getTrivia();
      if (!mounted) return;
      setState(() {
        _questions = all.where((q) => q['alreadyAnswered'] != true).toList();
        _index = 0;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Couldn\'t load trivia.';
        });
      }
    }
  }

  Future<void> _answer(String option) async {
    if (_picked != null || _submitting) return;
    final q = _questions[_index];
    setState(() {
      _picked = option;
      _submitting = true;
    });
    try {
      final res = await ref.read(apiClientProvider).answerTrivia(q['id'] as int, option);
      if (!mounted) return;
      final correct = res['correct'] == true;
      setState(() => _correct = correct);
      if (correct) {
        celebratePoints(context, ref, (res['pointsAwarded'] as num?)?.toInt() ?? 0, label: 'Correct!');
      } else {
        HapticFeedback.heavyImpact();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _picked = null);
        showFestiveSnack(context, 'Couldn\'t submit your answer.', error: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _next() {
    setState(() {
      _index++;
      _picked = null;
      _correct = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FestiveScaffold(
      title: 'Christmas Trivia',
      mode: SceneMode.games,
      body: _loading
          ? const OrnamentLoader(label: 'Shuffling the questions…')
          : _error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : _index >= _questions.length
                  ? EmptyState(
                      emoji: '🧠',
                      title: _questions.isEmpty ? 'All caught up!' : 'Round complete!',
                      message: 'You\'ve answered every trivia question. The elves add new ones now and then.',
                      actionLabel: 'Done',
                      onAction: () => Navigator.of(context).pop(),
                    )
                  : _question(),
    );
  }

  Widget _question() {
    final q = _questions[_index];
    final options = ((q['options'] as List<dynamic>?) ?? []).cast<String>();
    return ListView(
      key: ValueKey(_index),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
      children: [
        Row(
          children: [
            Tag('${_index + 1} / ${_questions.length}', color: DesignTokens.ice),
            const Spacer(),
            Tag('+${q['pointsReward']} pts', icon: Icons.star_rounded),
          ],
        ),
        const SizedBox(height: 18),
        Text(q['questionText'] as String? ?? '', style: DesignTokens.display(34))
            .animate()
            .fadeIn(duration: 400.ms)
            .slideY(begin: 0.1),
        const SizedBox(height: 24),
        for (var i = 0; i < options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _option(options[i], i),
          ),
        if (_correct != null) ...[
          const SizedBox(height: 10),
          Text(
            _correct! ? '🎉 Spot on!' : '❄️ Not quite. Better luck on the next one!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 17,
              color: _correct! ? DesignTokens.mint : const Color(0xFFFF8A80),
            ),
          ).animate().fadeIn().scaleXY(begin: 0.8, end: 1),
          const SizedBox(height: 16),
          GlowButton(
            label: _index == _questions.length - 1 ? 'Finish' : 'Next question',
            icon: Icons.arrow_forward_rounded,
            gradient: DesignTokens.greenGradient,
            onPressed: _next,
          ),
        ],
      ],
    );
  }

  Widget _option(String text, int i) {
    final isPicked = _picked == text;
    Color border = Colors.white24;
    Gradient? gradient;
    if (isPicked && _correct == true) {
      gradient = DesignTokens.greenGradient;
      border = DesignTokens.mint;
    } else if (isPicked && _correct == false) {
      gradient = DesignTokens.redGradient;
      border = const Color(0xFFFF8A80);
    } else if (isPicked) {
      gradient = DesignTokens.goldGradient;
    }

    Widget card = Pressable(
      onTap: () => _answer(text),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: gradient,
          color: gradient == null ? const Color(0xFF0A1428).withValues(alpha: 0.6) : null,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Text(
              String.fromCharCode(65 + i),
              style: const TextStyle(fontWeight: FontWeight.w700, color: DesignTokens.warmGold, fontSize: 16),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            if (isPicked && _submitting)
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ),
      ),
    ).animate().fadeIn(delay: (70 * i).ms).slideX(begin: 0.06);

    if (isPicked && _correct == false) {
      card = card.animate().shakeX(hz: 5, amount: 6, duration: 450.ms);
    }
    return card;
  }
}
