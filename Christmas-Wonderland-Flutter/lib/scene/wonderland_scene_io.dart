import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'wonderland_scene.dart';

bool get sceneSupported => Platform.isAndroid || Platform.isIOS;

Widget buildSceneView({
  required SceneCallbacks callbacks,
  required void Function(SceneHandle handle) onCreated,
  required bool lowQuality,
}) =>
    _WebViewScene(callbacks: callbacks, onCreated: onCreated, lowQuality: lowQuality);

class _WebViewScene extends StatefulWidget {
  final SceneCallbacks callbacks;
  final void Function(SceneHandle handle) onCreated;
  final bool lowQuality;

  const _WebViewScene({
    required this.callbacks,
    required this.onCreated,
    required this.lowQuality,
  });

  @override
  State<_WebViewScene> createState() => _WebViewSceneState();
}

class _WebViewSceneState extends State<_WebViewScene> implements SceneHandle {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF050B18))
      ..addJavaScriptChannel(
        'WonderlandBridge',
        onMessageReceived: (msg) {
          try {
            final data = jsonDecode(msg.message) as Map<String, dynamic>;
            switch (data['type']) {
              case 'ready':
                if (widget.lowQuality) command('quality', 'low');
                widget.callbacks.onReady();
              case 'error':
                widget.callbacks.onError();
            }
          } catch (_) {}
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onWebResourceError: (e) {
            if (e.isForMainFrame ?? true) widget.callbacks.onError();
          },
        ),
      )
      ..loadFlutterAsset('assets/three/index.html');
    widget.onCreated(this);
  }

  @override
  void command(String type, Object? value) {
    final payload = jsonEncode({'type': type, 'value': value});
    _controller
        .runJavaScript('window.wonderland && window.wonderland.command($payload);')
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    // The scene is purely decorative: never let it take touches from the UI.
    return IgnorePointer(child: WebViewWidget(controller: _controller));
  }
}
