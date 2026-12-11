import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../widgets/painted_village.dart';
import 'scene_controller.dart';
import 'wonderland_scene.dart';

/// Lives above the Navigator (MaterialApp.builder), so a single three.js
/// scene persists across every route. Screens change its mood through
/// [SceneModeScope]; it cross-fades from the painted fallback once WebGL is up.
class WonderlandBackdrop extends ConsumerStatefulWidget {
  final Widget child;
  const WonderlandBackdrop({super.key, required this.child});

  @override
  ConsumerState<WonderlandBackdrop> createState() => _WonderlandBackdropState();
}

class _WonderlandBackdropState extends ConsumerState<WonderlandBackdrop> {
  SceneHandle? _handle;
  bool _ready = false;
  bool _failed = false;
  bool _fallbackGone = false;
  Timer? _bootTimeout;
  late final AppLifecycleListener _lifecycle;
  DateTime _lastPointer = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    if (sceneSupported) {
      // If WebGL never reports in, stay on the painted village.
      _bootTimeout = Timer(const Duration(seconds: 15), () {
        if (!_ready && mounted) setState(() => _failed = true);
      });
    }
    _lifecycle = AppLifecycleListener(
      onStateChange: (s) => _handle?.command('paused', s != AppLifecycleState.resumed),
    );
  }

  @override
  void dispose() {
    _bootTimeout?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _onReady() {
    if (!mounted || _ready) return;
    _bootTimeout?.cancel();
    _handle?.command('mode', ref.read(sceneProvider).mode.name);
    ref.read(sceneProvider.notifier).markReady();
    setState(() => _ready = true);
    // Drop the painted fallback after the cross-fade to free its ticker.
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _fallbackGone = true);
    });
  }

  void _onError() {
    if (!mounted) return;
    setState(() {
      _failed = true;
      _fallbackGone = false;
    });
  }

  void _forwardPointer(PointerEvent e) {
    final now = DateTime.now();
    if (now.difference(_lastPointer).inMilliseconds < 50) return;
    _lastPointer = now;
    final size = MediaQuery.sizeOf(context);
    _handle?.command('pointer', [
      (e.position.dx / size.width) * 2 - 1,
      (e.position.dy / size.height) * 2 - 1,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<SceneState>(sceneProvider, (prev, next) {
      if (prev?.mode != next.mode) _handle?.command('mode', next.mode.name);
      final effect = next.effect;
      if (effect != null && effect.serial != prev?.effect?.serial) {
        _handle?.command(effect.type, effect.value);
      }
    });

    final mode = ref.watch(sceneProvider).mode;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final showScene = sceneSupported && !_failed;
    final showFallback = !_fallbackGone || _failed || !sceneSupported;

    Widget stack = Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF050B18)),
        if (showScene)
          buildSceneView(
            callbacks: SceneCallbacks(onReady: _onReady, onError: _onError),
            onCreated: (h) => _handle = h,
            lowQuality: reduceMotion,
          ),
        if (showFallback)
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: _ready && !_failed ? 0 : 1,
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOut,
              child: const PaintedVillageBackdrop(),
            ),
          ),
        // Readability scrim: lighter for cinematic moments, darker for reading.
        IgnorePointer(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeInOut,
            decoration: BoxDecoration(gradient: _scrimFor(mode)),
          ),
        ),
        widget.child,
      ],
    );

    if (kIsWeb && showScene) {
      stack = Listener(
        behavior: HitTestBehavior.translucent,
        onPointerHover: _forwardPointer,
        onPointerMove: _forwardPointer,
        child: stack,
      );
    }
    return stack;
  }

  static LinearGradient _scrimFor(SceneMode mode) {
    final (top, bottom) = switch (mode) {
      SceneMode.login => (0.05, 0.55),
      SceneMode.celebrate || SceneMode.reveal => (0.0, 0.35),
      SceneMode.deck => (0.25, 0.55),
      SceneMode.calm || SceneMode.mail => (0.45, 0.72),
      _ => (0.3, 0.62),
    };
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        const Color(0xFF050B18).withValues(alpha: top),
        const Color(0xFF050B18).withValues(alpha: (top + bottom) / 2),
        const Color(0xFF050B18).withValues(alpha: bottom),
      ],
    );
  }
}
