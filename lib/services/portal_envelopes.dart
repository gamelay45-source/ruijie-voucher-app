import 'dart:convert';

import '../utils/formatters.dart';

class PortalException implements Exception {
  final String message;
  const PortalException(this.message);

  @override
  String toString() => message;
}

class PortalPostResult {
  final int http;
  final String body;
  final String error;

  const PortalPostResult({
    required this.http,
    required this.body,
    required this.error,
  });

  bool get transportOk => http >= 200 && http < 300;

  String get lowerBody => body.toLowerCase();

  /// Ruijie answers a stale portal session with 401 or 403 `not login.`
  bool get sessionDead =>
      http == 401 ||
      (http == 403 &&
          (lowerBody.contains('not login') || lowerBody.contains('ssojump')));

  Map<String, dynamic>? get json {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) return asMap(decoded);
    } catch (_) {}
    return null;
  }
}

/// Ruijie Cloud portal (webproxy) envelopes captured from the live portal's
/// own Block / Unblock buttons. These are only sent after the user signs in
/// to their Ruijie Cloud account in the in-app browser.
class PortalEnvelopes {
  static const String cloudType = 'smb';

  static String apiPath(int groupId) => '/enet/conf/group/$groupId/mac_filter';

  static Map<String, dynamic> block(int groupId, String mac) {
    final api = apiPath(groupId);
    final colon = formatMacColon(mac).toLowerCase();
    return {
      'api': api,
      'authParams': {'api': api, 'method': 'POST'},
      'method': 'POST',
      'module': 'default',
      'params': {
        'type': 'deny',
        'macList': [
          {'mac': colon},
        ],
      },
      'querys': {'lang': 'en', 'cloudType': cloudType},
    };
  }

  static Map<String, dynamic> unblock(int groupId, String mac) {
    final api = apiPath(groupId);
    final dotted = formatMacDotted(mac);
    return {
      'api': api,
      'authParams': {'api': api, 'method': 'DELETE'},
      'method': 'DELETE',
      'module': 'default',
      'querys': {
        'group_id': '$groupId',
        'mac': dotted,
        'type': 'global',
        'lang': 'en',
        'cloudType': cloudType,
      },
    };
  }
}
