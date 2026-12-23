import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/models.dart';
import '../utils/formatters.dart';

/// Ruijie Cloud answered with a non-zero business code.
class RuijieException implements Exception {
  final int code;
  final String message;

  const RuijieException(this.code, this.message);

  bool get isAuthError =>
      code == 1 ||
      code == 3 ||
      code == 4 ||
      code == 5 ||
      code == 401 ||
      code == 403 ||
      code == 1009;

  @override
  String toString() =>
      message.isNotEmpty ? message : 'Ruijie Cloud error ($code)';
}

/// The request never reached Ruijie Cloud (offline, DNS, timeout…).
class NetworkException implements Exception {
  final String message;
  const NetworkException(this.message);

  @override
  String toString() => message;
}

/// Clean a user-entered cloud address down to `scheme://host[:port]`.
String normalizeBaseUrl(String input) {
  var s = input.trim();
  if (s.isEmpty) return RuijieApi.defaultBase;
  if (!s.startsWith('http://') && !s.startsWith('https://')) {
    s = 'https://$s';
  }
  final uri = Uri.tryParse(s);
  if (uri == null || uri.host.isEmpty) return RuijieApi.defaultBase;
  final isDefaultPort =
      (uri.scheme == 'https' && uri.port == 443) ||
      (uri.scheme == 'http' && uri.port == 80);
  final port = uri.hasPort && !isDefaultPort ? ':${uri.port}' : '';
  return '${uri.scheme}://${uri.host}$port';
}

/// Extracts the first non-empty list found under any of [keys], recursively.
List<dynamic> extractList(dynamic source, List<String> keys, {int depth = 0}) {
  if (depth > 5 || source == null) return const [];
  if (source is List) return source;
  if (source is Map) {
    final map = asMap(source);
    for (final k in keys) {
      if (!map.containsKey(k)) continue;
      final v = map[k];
      if (v is List) return v;
      if (v is Map) {
        final nested = extractList(v, keys, depth: depth + 1);
        if (nested.isNotEmpty) return nested;
      }
    }
  }
  return const [];
}

/// Thin, tested-shape REST client for the Ruijie Cloud OpenAPI.
///
/// Authentication: POST `oauth20/client/access_token` with appid + secret
/// (or a pre-issued access token). Every business call carries `access_token`
/// as a query parameter. On code 3 / 4 the token is renewed once automatically
/// when App ID + Secret are available.
class RuijieApi {
  RuijieApi({String baseUrl = defaultBase, http.Client? client})
    : _baseUrl = normalizeBaseUrl(baseUrl),
      _client = client ?? http.Client();

  static const String defaultBase = 'https://cloud-as.ruijienetworks.com';
  static const String fixedLoginToken = 'd63dss0a81e4415a889ac5b78fsc904a';
  static const String modeAppId = 'appid';
  static const String modeToken = 'token';

  static const Duration _timeout = Duration(seconds: 30);

  final http.Client _client;
  String _baseUrl;
  String _authMode = modeAppId;
  String _appId = '';
  String _appSecret = '';
  String? _accessToken;

  String get baseUrl => _baseUrl;
  String get authMode => _authMode;
  String? get accessToken => _accessToken;
  bool get canAutoReauth =>
      _authMode == modeAppId && _appId.isNotEmpty && _appSecret.isNotEmpty;

  /// Configure credentials. [token] may hold a cached token for App ID mode or
  /// the user-supplied token for token mode.
  void configure({
    required String mode,
    String appId = '',
    String secret = '',
    String token = '',
    String? baseUrl,
  }) {
    if (baseUrl != null && baseUrl.trim().isNotEmpty) {
      _baseUrl = normalizeBaseUrl(baseUrl);
    }
    _authMode = mode;
    _appId = appId.trim();
    _appSecret = secret.trim();
    _accessToken = token.trim().isEmpty ? null : token.trim();
  }

  void updateBaseUrl(String baseUrl) {
    _baseUrl = normalizeBaseUrl(baseUrl);
  }

  void clear() {
    _appId = '';
    _appSecret = '';
    _accessToken = null;
  }

  void dispose() {
    _client.close();
  }

  // ── Authentication ────────────────────────────────────────────────

  /// Exchange App ID + App Secret for a fresh access token.
  Future<String> authenticate() async {
    if (_appId.isEmpty || _appSecret.isEmpty) {
      throw const RuijieException(1009, 'App ID and App Secret are required.');
    }
    final uri = _buildUri('/service/api/oauth20/client/access_token', {
      'token': fixedLoginToken,
    });
    final json = await _sendJson('POST', uri, {
      'appid': _appId,
      'secret': _appSecret,
    });
    final code = asInt(json['code'], -1);
    final token = firstString(json, ['accessToken', 'access_token', 'token']);
    if (code != 0 || token.isEmpty) {
      throw RuijieException(
        code == 0 ? 1009 : code,
        _errorMessage(
          code,
          firstString(json, ['msg', 'message', 'error']),
          json,
        ),
      );
    }
    _accessToken = token;
    return token;
  }

  Future<void> ensureToken({bool force = false}) async {
    if (!force && _accessToken != null && _accessToken!.isNotEmpty) return;
    if (canAutoReauth) {
      await authenticate();
      return;
    }
    throw const RuijieException(4, 'Access token expired. Please reconnect.');
  }

  // ── Account & sites ───────────────────────────────────────────────

  /// Lightweight authenticated call used to verify a token.
  Future<Map<String, dynamic>> getAccountInfo() async {
    final json = await _authed('GET', 'org/account/info');
    final data = json['data'];
    if (data is Map) {
      final map = asMap(data);
      if (map.isNotEmpty) return {...json, ...map};
    }
    return json;
  }

  /// All network groups / sites, flattened in tree order.
  Future<List<SiteGroup>> getGroupTree() async {
    var json = await _authed(
      'GET',
      'group/single/tree',
      query: {'depth': 'BUILDING'},
    );
    var groups = parseGroupTree(json);
    if (groups.isEmpty) {
      json = await _authed('GET', 'group/single/tree');
      groups = parseGroupTree(json);
    }
    return groups;
  }

  // ── Voucher packages & vouchers ───────────────────────────────────

  Future<List<VoucherPackage>> getUserGroups(int groupId) async {
    final json = await _authed(
      'GET',
      'intl/usergroup/list/$groupId',
      query: {'pageIndex': '1', 'pageSize': '100'},
    );
    final list = extractList(json, [
      'data',
      'list',
      'userGroups',
      'records',
      'rows',
    ]);
    final out = <VoucherPackage>[];
    for (final item in list) {
      final map = asMap(item);
      if (map.isEmpty) continue;
      final pkg = VoucherPackage.fromJson(map);
      if (pkg.id != 0 || pkg.authProfileId.isNotEmpty) out.add(pkg);
    }
    return out;
  }

  /// Creates [quantity] vouchers in one call. Callers must chunk at 500.
  /// Returns the raw voucher objects from `voucherData.list`.
  Future<List<Map<String, dynamic>>> createVouchers(
    int groupId,
    Map<String, dynamic> body,
  ) async {
    final json = await _authed(
      'POST',
      'open/auth/voucher/create/$groupId',
      body: body,
    );
    final inner = json['voucherData'];
    dynamic source = inner;
    if (inner is Map) {
      final innerMap = asMap(inner);
      final innerCode = innerMap['code'];
      if (innerCode != null && asInt(innerCode) != 0) {
        throw RuijieException(
          asInt(innerCode),
          _errorMessage(
            asInt(innerCode),
            firstString(innerMap, ['msg', 'message', 'error']),
            innerMap,
          ),
        );
      }
    } else {
      source = json['data'] ?? json;
    }
    var list = extractList(source, ['list', 'vouchers', 'records', 'rows']);
    if (list.isEmpty &&
        source is Map &&
        (source.containsKey('voucherCode') || source.containsKey('codeNo'))) {
      list = [source];
    }
    return list.map(asMap).where((m) => m.isNotEmpty).toList();
  }

  Future<VoucherPage> getVoucherPage(
    int groupId, {
    int start = 0,
    int pageSize = 200,
  }) async {
    final json = await _authed(
      'GET',
      'open/auth/voucher/getList/$groupId',
      query: {'start': '$start', 'pageSize': '$pageSize'},
    );
    final dynamic vdRaw = json['voucherData'] ?? json['data'] ?? json;
    final vd = asMap(vdRaw);
    final innerCode = vd['code'];
    if (innerCode != null && asInt(innerCode) != 0) {
      throw RuijieException(
        asInt(innerCode),
        _errorMessage(
          asInt(innerCode),
          firstString(vd, ['msg', 'message', 'error']),
          vd,
        ),
      );
    }
    final list = extractList(vd, ['list', 'vouchers', 'records', 'rows']);
    final count = asInt(
      vd['count'] ?? vd['total'] ?? json['count'] ?? json['total'],
      list.length,
    );
    final vouchers = <Voucher>[];
    for (final item in list) {
      final v = Voucher.fromCloudJson(asMap(item));
      if (v.code.isNotEmpty) vouchers.add(v);
    }
    return VoucherPage(count, vouchers);
  }

  /// Fetches every voucher page (200 per request, max [maxPages]).
  Future<VoucherPage> getAllVouchers(
    int groupId, {
    int pageSize = 200,
    int maxPages = 10,
    void Function(int loaded, int total)? onProgress,
  }) async {
    final all = <Voucher>[];
    var total = 0;
    for (var page = 0; page < maxPages; page++) {
      final result = await getVoucherPage(
        groupId,
        start: all.length,
        pageSize: pageSize,
      );
      total = result.count > total ? result.count : total;
      if (result.list.isEmpty) break;
      all.addAll(result.list);
      onProgress?.call(all.length, total);
      if (all.length >= total) break;
    }
    return VoucherPage(total == 0 ? all.length : total, all);
  }

  // ── Online users ──────────────────────────────────────────────────

  /// Currently connected clients (wireless + wired).
  ///
  /// Primary: OpenAPI `open/v1/dev/user/current-user`.
  /// Fallback: logbiz `sta/sta_users` with `staType: currentUser` for tenants
  /// where the first endpoint is not enabled.
  Future<List<OnlineClient>> getOnlineUsers(int groupId) async {
    try {
      final users = <OnlineClient>[];
      var total = 0;
      for (var page = 1; page <= 5; page++) {
        final json = await _authed(
          'GET',
          'open/v1/dev/user/current-user',
          query: {
            'group_id': '$groupId',
            'page_index': '$page',
            'page_size': '100',
          },
        );
        final list = extractList(json, [
          'list',
          'data',
          'users',
          'records',
          'rows',
          'clientList',
        ]);
        total = asInt(
          json['totalCount'] ?? json['total'] ?? json['count'],
          list.length,
        );
        for (final item in list) {
          final c = OnlineClient.fromJson(asMap(item));
          if (c.mac.isNotEmpty || c.ip.isNotEmpty) users.add(c);
        }
        if (list.length < 100 || (total > 0 && users.length >= total)) break;
      }
      return users;
    } on RuijieException catch (primary) {
      try {
        final json = await _authed(
          'POST',
          '/logbizagent/logbiz/api/sta/sta_users',
          body: {
            'groupId': groupId,
            'pageIndex': 0,
            'pageSize': 200,
            'staType': 'currentUser',
          },
        );
        final list = extractList(json, [
          'list',
          'data',
          'users',
          'records',
          'rows',
        ]);
        final out = <OnlineClient>[];
        for (final item in list) {
          final c = OnlineClient.fromJson(asMap(item));
          if (c.mac.isNotEmpty || c.ip.isNotEmpty) out.add(c);
        }
        return out;
      } catch (_) {
        throw primary;
      }
    }
  }

  // ── Internals ─────────────────────────────────────────────────────

  Uri _buildUri(String path, Map<String, String> params) {
    final base = Uri.parse(_baseUrl);
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.hasPort ? base.port : null,
      path: cleanPath,
      queryParameters: params.isEmpty ? null : params,
    );
  }

  Uri _serviceUri(String path, Map<String, String> params) {
    final fullPath = path.startsWith('/') ? path : '/service/api/$path';
    return _buildUri(fullPath, params);
  }

  Future<Map<String, dynamic>> _authed(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool retry = true,
  }) async {
    await ensureToken();
    final params = <String, String>{...?query, 'access_token': _accessToken!};
    final json = await _sendJson(method, _serviceUri(path, params), body);
    final code = asInt(json['code'], -1);
    final msg = firstString(json, ['msg', 'message', 'error']);

    if (_isTokenProblem(code, msg) && retry) {
      if (canAutoReauth) {
        await authenticate();
        return _authed(method, path, query: query, body: body, retry: false);
      }
      _accessToken = null;
      throw RuijieException(
        code == 0 ? 4 : code,
        msg.isNotEmpty ? msg : 'Token expired',
      );
    }
    if (code != 0) {
      throw RuijieException(code, _errorMessage(code, msg, json));
    }
    return json;
  }

  bool _isTokenProblem(int code, String msg) {
    if (code == 3 || code == 4) return true;
    final m = msg.toLowerCase();
    return m.contains('login timeout') ||
        m.contains('token is overdued') ||
        m.contains('token is invalid');
  }

  Future<Map<String, dynamic>> _sendJson(
    String method,
    Uri uri, [
    Map<String, dynamic>? body,
  ]) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8',
    };
    try {
      late http.Response res;
      switch (method) {
        case 'GET':
          res = await _client.get(uri, headers: headers).timeout(_timeout);
          break;
        case 'DELETE':
          res = await _client
              .delete(
                uri,
                headers: headers,
                body: body == null ? null : jsonEncode(body),
              )
              .timeout(_timeout);
          break;
        case 'PUT':
          res = await _client
              .put(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(_timeout);
          break;
        case 'POST':
        default:
          res = await _client
              .post(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(_timeout);
          break;
      }
      final decoded = _tryDecode(res);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        if (decoded != null) return decoded;
        throw RuijieException(res.statusCode, 'HTTP ${res.statusCode}');
      }
      if (decoded == null) {
        throw const RuijieException(-1, 'Invalid response from Ruijie Cloud');
      }
      return decoded;
    } on TimeoutException {
      throw const NetworkException(
        'Request timed out. Please check your connection and try again.',
      );
    } on NetworkException {
      rethrow;
    } on RuijieException {
      rethrow;
    } on http.ClientException catch (e) {
      throw NetworkException(
        e.message.isEmpty ? 'Network error. Check your connection.' : e.message,
      );
    } catch (e) {
      throw NetworkException('Network error: $e');
    }
  }

  Map<String, dynamic>? _tryDecode(http.Response res) {
    try {
      final text = utf8.decode(res.bodyBytes, allowMalformed: true).trim();
      if (text.isEmpty) return null;
      final decoded = jsonDecode(text);
      if (decoded is Map) return asMap(decoded);
      return null;
    } catch (_) {
      return null;
    }
  }

  String _errorMessage(int code, String msg, Map<String, dynamic> json) {
    if (msg.isNotEmpty) return msg;
    final alt = firstString(json, ['message', 'error', 'msg']);
    if (alt.isNotEmpty) return alt;
    switch (code) {
      case 1:
        return 'Appid is invalid';
      case 2:
        return 'Parameter invalid';
      case 3:
        return 'Token is invalid';
      case 4:
        return 'Token is overdued';
      case 5:
        return 'Unauthorized';
      case 7:
        return 'Timeout, please retry';
      case 25:
        return 'Request is still running, please retry';
      case 1009:
        return 'Login failed';
      case -1002:
        return 'Ruijie Cloud internal error';
      default:
        return 'Ruijie Cloud error (code $code)';
    }
  }
}
