import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../providers/auth_provider.dart';
import '../scene/scene_controller.dart';
import '../theme/design_tokens.dart';
import '../widgets/festive.dart';
import '../widgets/web_sign_in_button.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final isLoading = authState.status == AuthStatus.loading;

    return SceneModeScope(
      mode: SceneMode.login,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      const SizedBox(height: 28),
                      const _Title(),
                      // Leave the middle of the screen to the 3D tree.
                      SizedBox(height: constraints.maxHeight * 0.26),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: FrostedCard(
                          padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Your company Secret Santa',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: DesignTokens.creamText,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Draw a mystery ornament, spoil your child anonymously, '
                                'and unmask your Santa at the Grand Reveal.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: DesignTokens.mutedText, height: 1.4),
                              ),
                              const SizedBox(height: 20),
                              if (authState.errorMessage != null)
                                _ErrorBanner(message: authState.errorMessage!),
                              if (kIsWeb && AppConfig.googleWebClientId.isEmpty)
                                const _ErrorBanner(
                                  message: 'Google sign-in isn\'t set up for this build '
                                      '(no GOOGLE_WEB_CLIENT_ID).',
                                )
                              else if (kIsWeb)
                                Center(child: buildWebSignInButton())
                              else
                                _GoogleButton(
                                  loading: isLoading,
                                  onPressed: () =>
                                      ref.read(authProvider.notifier).signInWithGoogle(),
                                ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: () => _showTour(context),
                                icon: const Icon(Icons.explore_rounded, size: 20),
                                label: const Text('How does it work?'),
                              ),
                              const Text(
                                'Use your office Google account to continue.',
                                style: TextStyle(color: Colors.white54, fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                      ).animate().fadeIn(delay: 500.ms, duration: 700.ms).slideY(begin: 0.15),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showTour(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const _TourSheet(),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text('🎅', style: TextStyle(fontSize: 44))
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .rotate(begin: -0.05, end: 0.05, duration: 1400.ms, curve: Curves.easeInOut),
        const SizedBox(height: 4),
        ShaderMask(
          shaderCallback: (r) => DesignTokens.goldGradient.createShader(r),
          child: Text(
            'Christmas\nWonderland',
            textAlign: TextAlign.center,
            style: DesignTokens.display(58, color: Colors.white),
          ),
        )
            .animate()
            .fadeIn(duration: 900.ms)
            .scaleXY(begin: 0.85, end: 1, curve: Curves.easeOutBack, duration: 900.ms)
            .then()
            .shimmer(duration: 2200.ms, color: Colors.white),
        const SizedBox(height: 8),
        Text(
          'SECRET SANTA  ✦  ${DateTime.now().year}',
          style: TextStyle(
            letterSpacing: 4,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
            color: DesignTokens.creamText.withValues(alpha: 0.8),
          ),
        ).animate().fadeIn(delay: 600.ms),
      ],
    );
  }
}

class _GoogleButton extends StatelessWidget {
  final bool loading;
  final VoidCallback onPressed;
  const _GoogleButton({required this.loading, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: loading ? () {} : onPressed,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: Colors.white.withValues(alpha: 0.25), blurRadius: 20),
          ],
        ),
        alignment: Alignment.center,
        child: loading
            ? const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: DesignTokens.berry),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Checking the Nice list…',
                    style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ],
              )
            : const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _GoogleG(),
                  SizedBox(width: 12),
                  Text(
                    'Sign in with Google',
                    style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ],
              ),
      ),
    );
  }
}

class _GoogleG extends StatelessWidget {
  const _GoogleG();

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => const SweepGradient(
        colors: [
          Color(0xFF4285F4),
          Color(0xFF34A853),
          Color(0xFFFBBC05),
          Color(0xFFEA4335),
          Color(0xFF4285F4),
        ],
      ).createShader(r),
      child: const Text(
        'G',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF8E1A1A).withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.redAccent.shade100.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          const Text('❄️', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ).animate().shakeX(hz: 4, amount: 4, duration: 500.ms);
  }
}

class _TourSheet extends StatefulWidget {
  const _TourSheet();

  @override
  State<_TourSheet> createState() => _TourSheetState();
}

class _TourSheetState extends State<_TourSheet> {
  final _pc = PageController();
  int _page = 0;

  static const _steps = [
    ('🎄', 'The Village', 'Count down to the Grand Reveal, watch Santa\'s workshop fill up, '
        'and collect points from the quiz, trivia and the advent calendar.'),
    ('🎁', 'The Ornament Deck', 'Shuffle a deck of mystery gifts. Swipe to skip, then hold the '
        'ribbon to untie your Secret Santa child. The draw is final and anonymous.'),
    ('✉️', 'North Pole Mail', 'Read your child\'s Dream Gifts and clues, then send anonymous '
        'notes. Your own Santa can write to you too.'),
    ('🕵️', 'Guess & Reveal', 'Use clues to guess who your Santa is for bonus points, '
        'then unwrap the truth at the Grand Reveal.'),
  ];

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: FrostedCard(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: SizedBox(
          height: 330,
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pc,
                  itemCount: _steps.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) {
                    final (emoji, title, body) = _steps[i];
                    return Column(
                      children: [
                        Text(emoji, style: const TextStyle(fontSize: 64))
                            .animate(key: ValueKey(i))
                            .scaleXY(begin: 0.5, end: 1, curve: Curves.elasticOut, duration: 800.ms),
                        const SizedBox(height: 10),
                        Text(title, style: DesignTokens.display(32)),
                        const SizedBox(height: 10),
                        Text(
                          body,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: DesignTokens.mutedText, height: 1.5, fontSize: 15),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _steps.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _page ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? DesignTokens.warmGold : Colors.white24,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              GlowButton(
                label: _page == _steps.length - 1 ? 'Let\'s go!' : 'Next',
                height: 48,
                gradient: DesignTokens.greenGradient,
                onPressed: () {
                  if (_page == _steps.length - 1) {
                    Navigator.of(context).pop();
                  } else {
                    _pc.nextPage(duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
