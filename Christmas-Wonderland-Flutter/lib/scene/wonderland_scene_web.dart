import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;
import 'wonderland_scene.dart';

bool get sceneSupported => true;

const _viewType = 'wonderland-three-scene';
web.HTMLIFrameElement? _iframe;
bool _registered = false;

Widget buildSceneView({
  required SceneCallbacks callbacks,
  required void Function(SceneHandle handle) onCreated,
  required bool lowQuality,
}) =>
    _IframeScene(callbacks: callbacks, onCreated: onCreated, lowQuality: lowQuality);

class _IframeScene extends StatefulWidget {
  final SceneCallbacks callbacks;
  final void Function(SceneHandle handle) onCreated;
  final bool lowQuality;

  const _IframeScene({
    required this.callbacks,
    required this.onCreated,
    required this.lowQuality,
  });

  @override
  State<_IframeScene> createState() => _IframeSceneState();
}

class _IframeSceneState extends State<_IframeScene> implements SceneHandle {
  StreamSubscription<web.MessageEvent>? _sub;

  @override
  void initState() {
    super.initState();
    if (!_registered) {
      _registered = true;
      final quality = widget.lowQuality ? '&quality=low' : '';
      ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
        final frame = web.HTMLIFrameElement()
          // Flutter web serves bundled assets under /assets/<asset path>.
          ..src = 'assets/assets/three/index.html?mode=login$quality'
          ..style.border = 'none'
          ..style.width = '100%'
          ..style.height = '100%'
          ..style.pointerEvents = 'none';
        _iframe = frame;
        return frame;
      });
    }
    _sub = web.window.onMessage.listen((event) {
      final data = event.data.dartify();
      if (data is! Map || data['source'] != 'wonderland') return;
      switch (data['type']) {
        case 'ready':
          widget.callbacks.onReady();
        case 'error':
          widget.callbacks.onError();
      }
    });
    widget.onCreated(this);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  void command(String type, Object? value) {
    final target = _iframe?.contentWindow;
    if (target == null) return;
    target.postMessage(
      {'target': 'wonderland', 'type': type, 'value': value}.jsify(),
      '*'.toJS,
    );
  }

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(child: HtmlElementView(viewType: _viewType));
  }
}
