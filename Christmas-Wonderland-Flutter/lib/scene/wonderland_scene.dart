import 'package:flutter/widgets.dart';
import 'wonderland_scene_stub.dart'
    if (dart.library.io) 'wonderland_scene_io.dart'
    if (dart.library.js_interop) 'wonderland_scene_web.dart' as impl;

/// Callbacks from the three.js page.
class SceneCallbacks {
  final VoidCallback onReady;
  final VoidCallback onError;
  const SceneCallbacks({required this.onReady, required this.onError});
}

/// Imperative handle used by the backdrop to drive the 3D scene.
abstract class SceneHandle {
  void command(String type, Object? value);
}

/// Whether a real three.js scene can run on this platform
/// (Android/iOS WebView, or the browser). Elsewhere — desktop, tests — the
/// backdrop keeps its painted fallback.
bool get sceneSupported => impl.sceneSupported;

/// Builds the platform view hosting the three.js page.
Widget buildSceneView({
  required SceneCallbacks callbacks,
  required void Function(SceneHandle handle) onCreated,
  required bool lowQuality,
}) =>
    impl.buildSceneView(
      callbacks: callbacks,
      onCreated: onCreated,
      lowQuality: lowQuality,
    );
