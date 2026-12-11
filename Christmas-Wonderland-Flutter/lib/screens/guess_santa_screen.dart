import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../services/api_client.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';

/// Use your Santa's quiz answers as clues and try to name them in 3 guesses.
class GuessSantaScreen extends ConsumerStatefulWidget {
  const GuessSantaScreen({super.key});

  @override
  ConsumerState<GuessSantaScreen> createState() => _GuessSantaScreenState();
}

class _GuessSantaScreenState extends ConsumerState<GuessSantaScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = {};
  String _search = '';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _data.isEmpty;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).getGuessClues();
      if (!mounted) return;
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Couldn\'t load your clues.';
        });
      }
    }
  }

  Future<void> _guess(Map<String, dynamic> candidate) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Final answer?'),
        content: Text('Is ${candidate['name']} your Secret Santa?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hmm, not sure')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes, guess!')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _submitting = true);
    try {
      final res = await ref.read(apiClientProvider).submitGuess(candidate['id'] as int);
      if (!mounted) return;
      if (res['isCorrect'] == true) {
        celebratePoints(context, ref, (res['pointsAwarded'] as num?)?.toInt() ?? 50, label: 'You found your Santa!');
      } else {
        HapticFeedback.heavyImpact();
        final left = res['attemptsRemaining'];
        showFestiveSnack(
          context,
          left == 0 ? 'Not them! You\'re out of guesses. Wait for the Grand Reveal.' : 'Not them! $left guesses left.',
          error: true,
        );
      }
      await _load();
    } on NetworkException catch (e) {
      if (mounted) showFestiveSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FestiveScaffold(
      title: 'Guess Your Santa',
      mode: SceneMode.games,
      body: _loading
          ? const OrnamentLoader(label: 'Dusting for fingerprints…')
          : _error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : _body(),
    );
  }

  Widget _body() {
    final hasSanta = _data['hasSanta'] == true;
    final clues = (_data['clues'] as List<dynamic>? ?? []).cast<String>();
    final used = (_data['attemptsUsed'] as num?)?.toInt() ?? 0;
    final max = (_data['maxAttempts'] as num?)?.toInt() ?? 3;
    final solved = _data['alreadyGuessedCorrectly'] == true;
    final candidates = (_data['candidates'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>()
        .where((c) => _search.isEmpty || (c['name'] as String).toLowerCase().contains(_search.toLowerCase()))
        .toList();
    final outOfGuesses = used >= max;

    if (!hasSanta) {
      return const EmptyState(
        emoji: '🦌',
        title: 'No Santa yet',
        message: 'Nobody has drawn you yet. Once your Santa picks you, their clues will appear here.',
      );
    }

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          sliver: SliverList.list(
            children: [
              FrostedCard(
                accent: solved ? DesignTokens.mint : DesignTokens.warmGold,
                child: Column(
                  children: [
                    Text(
                      solved ? '🎉 Mystery solved!' : 'Guesses left',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < max; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 400),
                              opacity: i < max - used ? 1 : 0.25,
                              child: const Text('🔮', style: TextStyle(fontSize: 34)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      solved
                          ? 'You named your Santa and earned bonus points.'
                          : 'Name your Santa correctly for +50 points.',
                      style: const TextStyle(color: DesignTokens.mutedText, fontSize: 13),
                    ),
                  ],
                ),
              ).animate().fadeIn().slideY(begin: 0.06),
              const SectionTitle('Clues from your Santa', emoji: '🔎'),
              if (clues.isEmpty)
                const Text(
                  'Your Santa hasn\'t done the North Pole Quiz yet, so no clues so far!',
                  style: TextStyle(color: DesignTokens.mutedText),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < clues.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF8E7),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 4))],
                        ),
                        child: Text(
                          '💡 ${clues[i]}',
                          style: const TextStyle(color: Color(0xFF2A1A12), fontWeight: FontWeight.w700),
                        ),
                      ).animate().fadeIn(delay: (120 * i).ms).rotate(begin: i.isEven ? -0.04 : 0.04, end: 0),
                  ],
                ),
              if (!solved && !outOfGuesses) ...[
                const SectionTitle('Who is it?', emoji: '🕵️'),
                TextField(
                  decoration: const InputDecoration(hintText: 'Search colleagues…', prefixIcon: Icon(Icons.search_rounded)),
                  onChanged: (v) => setState(() => _search = v),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
        if (!solved && !outOfGuesses)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverList.builder(
              itemCount: candidates.length,
              itemBuilder: (_, i) {
                final c = candidates[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FrostedCard(
                    blur: false,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    onTap: _submitting ? null : () => _guess(c),
                    child: Row(
                      children: [
                        OrnamentAvatar(name: c['name'] as String, size: 34),
                        const SizedBox(width: 12),
                        Expanded(child: Text(c['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700))),
                        const Icon(Icons.help_outline_rounded, color: DesignTokens.warmGold),
                      ],
                    ),
                  ),
                );
              },
            ),
          )
        else
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }
}
