import 'package:flutter/widgets.dart';
import 'wonderland_scene.dart';

bool get sceneSupported => false;

Widget buildSceneView({
  required SceneCallbacks callbacks,
  required void Function(SceneHandle handle) onCreated,
  required bool lowQuality,
}) =>
    const SizedBox.shrink();
