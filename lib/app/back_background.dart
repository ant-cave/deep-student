import 'package:flutter/services.dart';

/// §7.2: chat-v2 back = native moveTaskToBack semantics (app goes to
/// background, process kept alive) — mirrors upstream androidBackCoordinator
/// fallback, NOT app exit.
class BackToBackground {
  static const _channel = MethodChannel('com.deepstudent.app/background');

  static Future<void> moveTaskToBack() async {
    try {
      await _channel.invokeMethod('moveTaskToBack');
    } on PlatformException {
      // Fallback (e.g. plain Flutter activity without the handler): do nothing;
      // default PopScope then lets the system minimize instead of force-exit.
    } on MissingPluginException {
      // Not running on Android or channel not registered: ignore.
    }
  }
}
