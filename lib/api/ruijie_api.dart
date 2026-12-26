import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/models.dart';
import '../services/portal_login.dart';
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

/// Ruijie Cloud client.
///
/// Authentication:
///  * Email & Password mode signs in at Ruijie Cloud's web portal SSO
///    (`/sso/login`) and keeps the resulting `/webproxy` `SESSION` cookie.
///    Every business call goes through `/webproxy/common/api` with that cookie
///    using the same envelopes as the official portal.
///  * App ID & Secret mode exchanges them at `oauth20/client/access_token`.
///  * Token mode uses a pasted token.
///
/// OpenAPI modes carry `access_token` as a query parameter and renew it on
/// code 3 / 4. Email mode silently signs in again if the portal session expires.
class RuijieApi {
  RuijieApi({String baseUrl = defaultBase, http.Client? client})
    : _baseUrl = normalizeBaseUrl(baseUrl),
      _client = client ?? http.Client();

  static const String defaultBase = 'https://cloud-as.ruijienetworks.com';
  static const String fixedLoginToken = 'd63dss0a81e4415a889ac5b78fsc904a';
  static const String modeAppId = 'appid';
  static const String modeToken = 'token';
  static const String modeEmail = 'email';

  static const Duration _timeout = Duration(seconds: 30);

  final http.Client _client;
  String _baseUrl;
  String _authMode = modeEmail;
  String _appId = '';
  String _appSecret = '';
  String _email = '';
  String _password = '';
  String? _accessToken;

  // Web portal session (email mode).
  String _portalCookies = '';
  String _portalTenantName = '';
  String _portalTenantId = '';
  String _portalAccount = '';

  String get baseUrl => _baseUrl;
  String get authMode => _authMode;
  String? get accessToken => _accessToken;
  String get portalCookies => _portalCookies;
  bool get hasPortalSession => _portalCookies.isNotEmpty;
  bool get canAutoReauth =>
      (_authMode == modeAppId && _appId.isNotEmpty && _appSecret.isNotEmpty) ||
      (_authMode == modeEmail && _email.isNotEmpty && _password.isNotEmpty);

  /// Configure credentials. [token] may hold a cached token for App ID mode or
  /// the user-supplied token for token mode. [portalCookies] is a previously
  /// saved web portal cookie header for Email & Password mode.
  void configure({
    required String mode,
    String appId = '',
    String secret = '',
    String email = '',
    String password = '',
    String token = '',
    String? baseUrl,
    String portalCookies = '',
  }) {
    if (baseUrl != null && baseUrl.trim().isNotEmpty) {
      _baseUrl = normalizeBaseUrl(baseUrl);
    }
    _authMode = mode;
    _appId = appId.trim();
    _appSecret = secret.trim();
    _email = email.trim();
    _password = password;
    _accessToken = token.trim().isEmpty ? null : token.trim();
    _clearPortalContext();
    _portalCookies = portalCookies.trim();
  }

  void setPortalCookies(String cookies) {
    _clearPortalContext();
    _portalCookies = cookies.trim();
  }

  void _clearPortalContext() {
    _portalTenantName = '';
    _portalTenantId = '';
    _portalAccount = '';
  }

  void updateBaseUrl(String baseUrl) {
    _baseUrl = normalizeBaseUrl(baseUrl);
  }

  void clear() {
    _appId = '';
    _appSecret = '';
    _email = '';
    _password = '';
    _accessToken = null;
    _portalCookies = '';
    _clearPortalContext();
  }

  void dispose() {
    _client.close();
  }

  // ── Authentication ────────────────────────────────────────────────

  /// Gets a fresh access token for the OpenAPI modes, or signs in to the web
  /// portal (returning the `SESSION` cookie header) in Email & Password mode.
  Future<String> authenticate() async {
    if (_authMode == modeEmail) return _authenticateEmail();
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

  /// Signs in to the Ruijie Cloud web portal with [email] / [password] and
  /// stores/reuses the resulting `/webproxy` session cookie. Uses the same
  /// http client as the API so apps and tests share one connection stack.
  Future<String> signInPortal({String? email, String? password}) async {
    final account = (email ?? _email).trim();
    final secret = password ?? _password;
    if (account.isEmpty || secret.isEmpty) {
      throw const RuijieException(1106, 'Email and password are required.');
    }
    final cookies = await PortalSsoClient.signIn(
      baseUrl: _baseUrl,
      email: account,
      password: secret,
      client: _client,
    );
    if (!_hasSessionCookie(cookies)) {
      throw const RuijieException(
        3,
        'Ruijie Cloud did not return a portal session. Please try again.',
      );
    }
    _portalCookies = cookies;
    _clearPortalContext();
    return cookies;
  }

  Future<String> _authenticateEmail() async {
    final cookies = await signInPortal(email: _email, password: _password);
    _accessToken = null;
    return cookies;
  }

  static bool _hasSessionCookie(String header) {
    for (final part in header.split(';')) {
      final p = part.trim();
      if (p.startsWith('SESSION=') && p.length > 'SESSION='.length) {
        return true;
      }
    }
    return false;
  }

  Future<void> ensureToken({bool force = false}) async {
    if (_authMode == modeEmail) {
      if (!force && _portalCookies.isNotEmpty) return;
      if (!canAutoReauth) {
        throw const RuijieException(
          4,
          'Portal session expired. Please reconnect.',
        );
      }
      await authenticate();
      return;
    }
    if (!force && _accessToken != null && _accessToken!.isNotEmpty) return;
    if (canAutoReauth) {
      await authenticate();
      return;
    }
    throw const RuijieException(4, 'Access token expired. Please reconnect.');
  }

  // ── Account & sites ───────────────────────────────────────────────

  /// Lightweight authenticated call used to verify a session.
  Future<Map<String, dynamic>> getAccountInfo() async {
    if (_authMode == modeEmail) return _portalAccountInfo();
    final json = await _authed('GET', 'org/account/info');
    final data = json['data'];
    if (data is Map) {
      final map = asMap(data);
      if (map.isNotEmpty) return {...json, ...map};
    }
    return json;
  }

  Future<Map<String, dynamic>> _portalAccountInfo() async {
    final json = await _portalRequest(api: '/org/account/info', method: 'GET');
    final data = json['data'];
    var info = json;
    if (data is Map) {
      final map = asMap(data);
      if (map.isNotEmpty) info = {...json, ...map};
    }

    var account = firstString(info, [
      'account',
      'userName',
      'username',
      'email',
      'accountName',
    ]);
    if (account.isEmpty && info['account'] is Map) {
      account = firstString(asMap(info['account']), [
        'account',
        'userName',
        'username',
        'email',
        'accountName',
      ]);
    }
    _portalAccount = account.isNotEmpty ? account : _email;

    var tenantName = '';
    var tenantId = '';
    try {
      final tenant = await _portalRequest(
        api: '/org/tenant/info',
        method: 'GET',
      );
      final tenantData = tenant['data'];
      final tenantMap = tenantData is Map
          ? {...tenant, ...asMap(tenantData)}
          : tenant;
      tenantName = firstString(tenantMap, ['tenantName', 'name', 'aliasName']);
      tenantId = firstString(tenantMap, ['tenantId', 'id']);
    } on RuijieException catch (e) {
      // A stale session is fatal; other tenant-info failures fall back to the
      // account response so sites/online users still work.
      if (e.code == 3) rethrow;
    }
    if (tenantName.isEmpty) {
      tenantName = firstString(info, ['tenantName', 'tenant', 'aliasName']);
    }
    if (tenantId.isEmpty) {
      tenantId = firstString(info, ['tenantId', 'tenant_id']);
    }
    if (tenantName.isNotEmpty) _portalTenantName = tenantName;
    if (tenantId.isNotEmpty) _portalTenantId = tenantId;

    if (tenantName.isNotEmpty || tenantId.isNotEmpty) {
      info = {
        ...info,
        if (tenantName.isNotEmpty) 'tenantName': tenantName,
        if (tenantId.isNotEmpty) 'tenantId': tenantId,
      };
    }
    return info;
  }

  Future<void> _ensurePortalContext() async {
    if (_portalTenantName.isNotEmpty &&
        _portalTenantId.isNotEmpty &&
        _portalAccount.isNotEmpty) {
      return;
    }
    await _portalAccountInfo();
  }

  /// All network groups / sites, flattened in tree order.
  Future<List<SiteGroup>> getGroupTree() async {
    if (_authMode == modeEmail) return _portalGroupTree();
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

  Future<List<SiteGroup>> _portalGroupTree() async {
    final json = await _portalRequest(
      api: '/group/all/tree?1=1&group_id=0',
      method: 'GET',
    );
    final groups = parseGroupTree(json);
    final seen = groups.map((g) => g.id).toSet();

    // Projects shared with this account are listed separately by the portal.
    try {
      final shared = await _portalRequest(
        api: '/network/cooperate/share/imported-project/list?pageNum=1&pageSize=100',
        method: 'GET',
      );
      final list = extractList(shared, [
        'sharedGroupList',
        'list',
        'data',
        'records',
      ]);
      for (final item in list) {
        final map = asMap(item);
        if (map.isEmpty) continue;
        final id = asInt(
          map['groupId'] ?? map['group_id'] ?? map['id'] ?? map['gid'],
        );
        final name = firstString(map, [
          'groupName',
          'name',
          'aliasName',
          'group_name',
        ]);
        if (id <= 0 || name.isEmpty || !seen.add(id)) continue;
        groups.add(
          SiteGroup(
            id: id,
            name: name,
            type: 'BUILDING',
            description: 'Shared project',
          ),
        );
      }
    } on RuijieException catch (e) {
      if (groups.isEmpty && e.isAuthError) rethrow;
      // Shared projects are optional for accounts that own their networks.
    }
    return groups;
  }

  // ── Voucher packages & vouchers ───────────────────────────────────

  Future<List<VoucherPackage>> getUserGroups(int groupId) async {
    final json = _authMode == modeEmail
        ? await _portalRequest(
            api: '/intl/usergroup/list/{group_Id}',
            method: 'GET',
            replaces: {'group_Id': '$groupId'},
            querys: {'pageIndex': 1, 'pageSize': 100, 'group_id': groupId},
          )
        : await _authed(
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
    final json = _authMode == modeEmail
        ? await _portalCreateVouchers(groupId, body)
        : await _authed(
            'POST',
            'open/auth/voucher/create/$groupId',
            body: body,
          );
    return _extractCreatedVouchers(json);
  }

  Future<Map<String, dynamic>> _portalCreateVouchers(
    int groupId,
    Map<String, dynamic> body,
  ) async {
    await _ensurePortalContext();
    const allowed = <String>{
      'quantity',
      'profile',
      'userGroupId',
      'createCodeType',
      'codeSize',
      'firstName',
      'lastName',
      'email',
      'phone',
      'comment',
    };
    final params = <String, dynamic>{
      for (final entry in body.entries)
        if (allowed.contains(entry.key)) entry.key: entry.value,
    };
    return _portalRequest(
      api: '/intlSamVoucher/create/{tenantName}/{userName}/{groupId}',
      method: 'POST',
      replaces: {
        'tenantName': Uri.encodeFull(_portalTenantName),
        'userName': Uri.encodeFull(_portalAccount).trim(),
        'groupId': '$groupId',
      },
      params: params,
    );
  }

  List<Map<String, dynamic>> _extractCreatedVouchers(
    Map<String, dynamic> json,
  ) {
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
    var list = extractList(source, [
      'list',
      'vouchers',
      'records',
      'rows',
      'data',
    ]);
    if (list.isEmpty &&
        source is Map &&
        (source.containsKey('voucherCode') || source.containsKey('codeNo'))) {
      list = [source];
    }
    final out = <Map<String, dynamic>>[];
    for (final item in list) {
      if (item is String) {
        if (item.trim().isNotEmpty) out.add({'voucherCode': item.trim()});
        continue;
      }
      final map = asMap(item);
      if (map.isNotEmpty) out.add(map);
    }
    return out;
  }

  Future<VoucherPage> getVoucherPage(
    int groupId, {
    int start = 0,
    int pageSize = 200,
  }) async {
    final json = _authMode == modeEmail
        ? await _portalVoucherPage(groupId, start, pageSize)
        : await _authed(
            'GET',
            'open/auth/voucher/getList/$groupId',
            query: {'start': '$start', 'pageSize': '$pageSize'},
          );
    return _parseVoucherPage(json);
  }

  Future<Map<String, dynamic>> _portalVoucherPage(
    int groupId,
    int start,
    int pageSize,
  ) async {
    await _ensurePortalContext();
    return _portalRequest(
      api: '/intlSamVoucher/getList/{tenantName}/{groupId}',
      method: 'GET',
      replaces: {
        'tenantName': Uri.encodeFull(_portalTenantName),
        'groupId': '$groupId',
      },
      querys: {
        'start': start,
        'pageSize': pageSize,
        'name': '',
        'userMac': '',
        'createBegin': '',
        'createEnd': '',
        'status': '',
        'tenantId': _portalTenantId,
        'ishttps': false,
      },
    );
  }

  VoucherPage _parseVoucherPage(Map<String, dynamic> json) {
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
    final list = extractList(vd, [
      'list',
      'vouchers',
      'records',
      'rows',
      'data',
    ]);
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
  Future<List<OnlineClient>> getOnlineUsers(int groupId) async {
    if (_authMode == modeEmail) return _portalOnlineUsers(groupId);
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

  Future<List<OnlineClient>> _portalOnlineUsers(int groupId) async {
    final users = <OnlineClient>[];
    var total = 0;
    for (var page = 1; page <= 5; page++) {
      final json = await _portalRequest(
        api: '/network/current/user/global/page',
        method: 'GET',
        module: 'logbiz',
        querys: {
          'group_id': groupId,
          'page_index': page,
          'page_size': 100,
          'keyword': '',
          'connect_type': '',
          'sta_label': '',
          'band': '',
          'linked_device': '',
        },
      );
      final list = extractList(json, [
        'list',
        'data',
        'users',
        'records',
        'rows',
      ]);
      final totalCount = asInt(json['totalCount'], 0);
      final currentCount = asInt(json['currentCount'], 0);
      total = totalCount > 0
          ? totalCount
          : (currentCount > 0
                ? currentCount
                : asInt(json['total'] ?? json['count'], list.length));
      for (final item in list) {
        final c = OnlineClient.fromJson(asMap(item));
        if (c.mac.isNotEmpty || c.ip.isNotEmpty) users.add(c);
      }
      if (list.length < 100 || (total > 0 && users.length >= total)) break;
    }
    return users;
  }

  // ── Portal (webproxy) transport ───────────────────────────────────

  Future<Map<String, dynamic>> _portalRequest({
    required String api,
    required String method,
    String module = 'default',
    Map<String, dynamic>? params,
    Map<String, dynamic>? querys,
    Map<String, String>? replaces,
  }) async {
    await ensureToken();

    var resolvedApi = api;
    if (replaces != null) {
      replaces.forEach((key, value) {
        resolvedApi = resolvedApi.replaceFirst('{$key}', value);
      });
    }
    // The official portal builds the request URL from the raw (replaced) API
    // path, then percent-encodes whitespace / `#` inside the envelope's `api`.
    final requestPath = resolvedApi.split('?').first;
    resolvedApi = resolvedApi
        .replaceAll(RegExp(r'\s'), '%20')
        .replaceAll('#', '%23');

    final mergedQuerys = <String, dynamic>{...?querys};
    mergedQuerys['lang'] = 'en';
    final cloudType = mergedQuerys['cloudType'];
    final hasCloudType =
        resolvedApi.contains('cloudType') ||
        (cloudType != null && cloudType.toString().isNotEmpty);
    if (!hasCloudType) mergedQuerys['cloudType'] = 'smb';

    final envelope = <String, dynamic>{
      'api': resolvedApi,
      'method': method,
      'module': module,
      if (params != null) 'params': params,
      'querys': mergedQuerys,
      'authParams': {'api': resolvedApi, 'method': method},
    };

    var attempts = 0;
    while (true) {
      attempts++;
      final res = await _sendPortalEnvelope(requestPath, envelope);
      final decoded = _tryDecode(res);
      final text = utf8.decode(res.bodyBytes, allowMalformed: true).trim();
      final lower = text.toLowerCase();
      final hasCode = decoded != null && decoded.containsKey('code');
      final code = hasCode ? asInt(decoded['code'], -1) : 0;
      final msg = decoded != null
          ? firstString(decoded, ['msg', 'message', 'error'])
          : '';
      final httpStatus = res.statusCode;

      final authProblem =
          httpStatus == 401 ||
          httpStatus == 403 ||
          (hasCode &&
              (code == 3 || code == -97 || code == 401 || code == 403)) ||
          lower.contains('not login') ||
          lower.contains('ssojump') ||
          lower.contains('login timeout') ||
          lower.contains('session timeout') ||
          (decoded == null && lower.contains('/sso/login')) ||
          (decoded == null && lower.contains('webproxy/private/login'));
      if (authProblem) {
        if (attempts == 1 && canAutoReauth) {
          _portalCookies = '';
          _clearPortalContext();
          await authenticate();
          continue;
        }
        _portalCookies = '';
        _clearPortalContext();
        throw RuijieException(
          3,
          msg.isNotEmpty
              ? msg
              : 'Portal session expired. Please sign in again.',
        );
      }

      if (httpStatus < 200 || httpStatus >= 300) {
        if (decoded != null && msg.isNotEmpty) {
          throw RuijieException(hasCode ? code : httpStatus, msg);
        }
        throw RuijieException(httpStatus, 'HTTP $httpStatus');
      }
      if (decoded == null) {
        throw const RuijieException(-1, 'Invalid response from Ruijie Cloud');
      }
      if (hasCode && code != 0) {
        throw RuijieException(code, _errorMessage(code, msg, decoded));
      }
      if (decoded['success'] == false) {
        throw RuijieException(
          -1,
          msg.isNotEmpty ? msg : 'Ruijie Cloud rejected the request.',
        );
      }
      return decoded;
    }
  }

  Future<http.Response> _sendPortalEnvelope(
    String requestPath,
    Map<String, dynamic> envelope,
  ) async {
    final encodedPath = Uri.encodeFull('/webproxy/common/api?$requestPath');
    final uri = Uri.parse('$_baseUrl$encodedPath');
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8',
      'Origin': _baseUrl,
      'Referer': '$_baseUrl/',
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 '
          '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
      if (_portalCookies.isNotEmpty) 'Cookie': _portalCookies,
    };
    try {
      return await _client
          .post(uri, headers: headers, body: jsonEncode(envelope))
          .timeout(_timeout);
    } on TimeoutException {
      throw const NetworkException(
        'Request timed out. Please check your connection and try again.',
      );
    } on NetworkException {
      rethrow;
    } on http.ClientException catch (e) {
      throw NetworkException(
        e.message.isEmpty ? 'Network error. Check your connection.' : e.message,
      );
    } catch (e) {
      throw NetworkException('Network error: $e');
    }
  }

  // ── OpenAPI internals ─────────────────────────────────────────────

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
      case 1106:
        return 'Incorrect username or password.';
      case -1002:
        return 'Ruijie Cloud internal error';
      default:
        return 'Ruijie Cloud error (code $code)';
    }
  }
}
