import 'package:flutter/services.dart';

/// Bridge to MainActivity.kt: lock screen launches, unlocking, keep-screen-on.
class LaunchChannel {
  LaunchChannel() {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'quickRecord') onQuickRecord?.call();
    });
  }

  static const _ch = MethodChannel('day_notes/launch');

  /// Called when the "Quick Note" shortcut is used while the app is running.
  VoidCallback? onQuickRecord;

  Future<T?> _invoke<T>(String method, [Object? args]) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null; // Tests / non-Android platforms.
    }
  }

  /// True once if the app was cold-started from the "Quick Note" shortcut.
  Future<bool> consumeQuickRecord() async => await _invoke<bool>('consumeQuickRecord') ?? false;

  Future<bool> isLocked() async => await _invoke<bool>('isLocked') ?? false;

  /// Shows the PIN / fingerprint prompt. True if the phone got unlocked.
  Future<bool> requestUnlock() async => await _invoke<bool>('requestUnlock') ?? false;

  /// Stop showing over the lock screen and go back to it.
  Future<void> lockAgain() => _invoke<void>('lockAgain');

  Future<void> setKeepScreenOn(bool on) => _invoke<void>('setKeepScreenOn', on);

  /// Asks Android to add the "Quick Note" Quick Settings tile.
  /// Returns "added", "already", "declined", "unsupported" or "error".
  Future<String> addQuickTile() async => await _invoke<String>('addQuickTile') ?? 'unsupported';
}
