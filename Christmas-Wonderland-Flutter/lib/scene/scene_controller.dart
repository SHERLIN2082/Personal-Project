import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Camera rigs / moods available in the three.js wonderland
/// (see three_scene/src/main.js → MODES).
enum SceneMode { login, village, deck, calm, mail, games, celebrate, reveal }

/// A one-off effect the scene should play (e.g. a firework burst).
class SceneEffect {
  final String type;
  final int value;
  final int serial;
  const SceneEffect(this.type, this.value, this.serial);
}

class SceneState {
  final SceneMode mode;
  final SceneEffect? effect;
  final bool ready;

  const SceneState({required this.mode, this.effect, this.ready = false});

  SceneState copyWith({SceneMode? mode, SceneEffect? effect, bool? ready}) =>
      SceneState(
        mode: mode ?? this.mode,
        effect: effect ?? this.effect,
        ready: ready ?? this.ready,
      );
}

/// Screens push a mode while visible and pop it when they go away, so the
/// backdrop always reflects the top-most screen.
class SceneController extends StateNotifier<SceneState> {
  SceneController() : super(const SceneState(mode: SceneMode.login));

  final List<(Object, SceneMode)> _stack = [];
  int _serial = 0;

  void push(Object owner, SceneMode mode) {
    if (!mounted) return;
    _stack.removeWhere((e) => identical(e.$1, owner));
    _stack.add((owner, mode));
    _sync();
  }

  void pop(Object owner) {
    // May run in a post-frame callback after the ProviderScope is gone.
    if (!mounted) return;
    _stack.removeWhere((e) => identical(e.$1, owner));
    _sync();
  }

  void burst([int count = 4]) {
    if (!mounted) return;
    state = state.copyWith(effect: SceneEffect('burst', count, ++_serial));
  }

  void markReady() {
    if (mounted) state = state.copyWith(ready: true);
  }

  void _sync() {
    final mode = _stack.isEmpty ? SceneMode.login : _stack.last.$2;
    if (mode != state.mode) state = state.copyWith(mode: mode);
  }
}

final sceneProvider =
    StateNotifierProvider<SceneController, SceneState>((ref) => SceneController());

/// Declares which scene mood a subtree wants while it is mounted.
class SceneModeScope extends ConsumerStatefulWidget {
  final SceneMode mode;
  final Widget child;

  const SceneModeScope({super.key, required this.mode, required this.child});

  @override
  ConsumerState<SceneModeScope> createState() => _SceneModeScopeState();
}

class _SceneModeScopeState extends ConsumerState<SceneModeScope> {
  late final SceneController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(sceneProvider.notifier);
    // Defer: providers must not change while the tree is building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.push(this, widget.mode);
    });
  }

  @override
  void didUpdateWidget(covariant SceneModeScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.push(this, widget.mode);
      });
    }
  }

  @override
  void dispose() {
    final controller = _controller;
    final owner = this;
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.pop(owner));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
