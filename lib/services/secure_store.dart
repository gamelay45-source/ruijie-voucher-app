import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores secrets (email, password, tokens, portal cookies) encrypted through
/// the Android Keystore bridge in `MainActivity.kt` (AES-256-GCM).
///
/// When the native bridge is missing (unit tests or unsupported platforms) it
/// falls back to SharedPreferences so the rest of the app keeps working. A
/// real native failure is surfaced instead of silently writing plaintext.
class SecureStore {
  static const MethodChannel _channel = MethodChannel(
    'com.spacerj.voucher/native',
  );
  static const String _fallbackPrefix = 'secure_fallback_';

  final SharedPreferences _fallback;

  SecureStore(this._fallback);

  String _fallbackKey(String key) => '$_fallbackPrefix$key';

  Future<String> read(String key) async {
    try {
      final value = await _channel.invokeMethod<String>('secureGet', {
        'key': key,
      });
      return value ?? '';
    } on MissingPluginException {
      return _fallback.getString(_fallbackKey(key)) ?? '';
    }
  }

  Future<void> write(String key, String value) async {
    try {
      await _channel.invokeMethod<dynamic>('secureSet', {
        'key': key,
        'value': value,
      });
      // The native keystore owns the value now; never leave a stale plaintext
      // fallback copy behind (e.g. after a platform upgrade).
      await _fallback.remove(_fallbackKey(key));
    } on MissingPluginException {
      await _writeFallback(key, value);
    }
  }

  Future<void> remove(String key) async {
    try {
      await _channel.invokeMethod<dynamic>('secureRemove', {'key': key});
    } on MissingPluginException {
      // fall through to clearing the fallback copy
    }
    await _fallback.remove(_fallbackKey(key));
  }

  Future<void> _writeFallback(String key, String value) async {
    if (value.isEmpty) {
      await _fallback.remove(_fallbackKey(key));
    } else {
      await _fallback.setString(_fallbackKey(key), value);
    }
  }
}
