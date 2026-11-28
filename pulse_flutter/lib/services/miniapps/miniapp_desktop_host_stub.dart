import 'dart:async';

/// Stub desktop MiniApp host for Web builds.
class DesktopMiniAppHost {
  DesktopMiniAppHost({
    required this.onBridgeMessage,
    required this.onControlMessage,
  });

  final void Function(String jsonMessage) onBridgeMessage;
  final void Function(String jsonMessage) onControlMessage;

  Future<Uri?> start(String html) async => null;
  void dispatchToApp(String payloadJson) {}
  Future<void> dispose() async {}
}
