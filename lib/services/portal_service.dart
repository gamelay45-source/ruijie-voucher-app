import 'dart:convert';

import 'package:flutter/services.dart';

export 'portal_envelopes.dart';

import 'portal_envelopes.dart';

/// Dart side of the native bridge that opens the Ruijie sign-in page and
/// performs cookie-authenticated portal POSTs.
class PortalService {
  static const MethodChannel _channel = MethodChannel(
    'com.spacerj.voucher/native',
  );

  /// Opens the official Ruijie Cloud sign-in page. Resolves to
  /// `{cookies, url}` after a successful login, or `null` if cancelled.
  static Future<Map<String, dynamic>?> login(String baseUrl) async {
    try {
      final res = await _channel.invokeMethod<dynamic>('portalLogin', {
        'baseUrl': baseUrl,
      });
      if (res is Map) return Map<String, dynamic>.from(res);
      return null;
    } on MissingPluginException {
      throw const PortalException(
        'Portal sign-in is only available in the Android app.',
      );
    } on PlatformException catch (e) {
      throw PortalException(e.message ?? 'Portal sign-in failed.');
    }
  }

  static Future<PortalPostResult> post({
    required String baseUrl,
    required String apiPath,
    required Map<String, dynamic> envelope,
    required String cookies,
  }) async {
    try {
      final res = await _channel.invokeMethod<dynamic>('portalPost', {
        'baseUrl': baseUrl,
        'apiPath': apiPath,
        'envelope': jsonEncode(envelope),
        'cookies': cookies,
      });
      final map = res is Map
          ? Map<String, dynamic>.from(res)
          : <String, dynamic>{};
      return PortalPostResult(
        http: (map['http'] as num?)?.toInt() ?? 0,
        body: (map['body'] ?? '').toString(),
        error: (map['error'] ?? '').toString(),
      );
    } on MissingPluginException {
      return const PortalPostResult(
        http: 0,
        body: '',
        error: 'Not running in the Android app',
      );
    } on PlatformException catch (e) {
      return PortalPostResult(
        http: 0,
        body: '',
        error: e.message ?? 'Native error',
      );
    }
  }

  static Future<void> clearCookies() async {
    try {
      await _channel.invokeMethod<dynamic>('portalClearCookies');
    } catch (_) {}
  }

  static Future<bool> openExternalUrl(String url) async {
    try {
      final r = await _channel.invokeMethod<dynamic>('openUrl', {'url': url});
      return r == true;
    } catch (_) {
      return false;
    }
  }
}
