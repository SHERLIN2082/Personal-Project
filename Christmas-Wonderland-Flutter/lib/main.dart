import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/auth_provider.dart';
import 'scene/wonderland_backdrop.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/festive.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  runApp(const ProviderScope(child: SecretSantaApp()));
}

final _navigatorKey = GlobalKey<NavigatorState>();

class SecretSantaApp extends ConsumerWidget {
  const SecretSantaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    // Signing out (or an expired session) from a pushed page: return to root.
    ref.listen<AuthState>(authProvider, (prev, next) {
      if (prev?.status == AuthStatus.authenticated && next.status != AuthStatus.authenticated) {
        _navigatorKey.currentState?.popUntil((r) => r.isFirst);
      }
    });

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Christmas Wonderland',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      // One persistent 3D scene behind every route.
      builder: (context, child) => WonderlandBackdrop(child: child ?? const SizedBox()),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 600),
        child: switch (authState.status) {
          AuthStatus.authenticated => const MainShellScreen(key: ValueKey('shell')),
          AuthStatus.restoring => const _Splash(key: ValueKey('splash')),
          _ => const LoginScreen(key: ValueKey('login')),
        },
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: Colors.transparent,
        body: OrnamentLoader(label: 'Warming up the North Pole…'),
      );
}
