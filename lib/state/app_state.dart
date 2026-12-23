import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/ruijie_api.dart';
import '../models/models.dart';
import '../services/portal_service.dart';
import '../utils/formatters.dart';

/// Thrown when Block / Unblock is attempted without a portal session.
class PortalRequiredException implements Exception {
  const PortalRequiredException();
}

/// Thrown when Ruijie's portal rejects the saved portal session.
class PortalExpiredException implements Exception {
  const PortalExpiredException();
}

/// Thrown when the user backs out of the in-app Ruijie sign-in page.
class PortalCancelledException implements Exception {
  const PortalCancelledException();
}

/// Global application state. Persists credentials and preferences locally and
/// exposes every network action the screens need.
class AppState extends ChangeNotifier {
  AppState._(this._prefs) : _api = RuijieApi(baseUrl: defaultBase);

  static const String defaultBase = RuijieApi.defaultBase;

  static const String _kMode = 'auth_mode';
  static const String _kAppId = 'app_id';
  static const String _kSecret = 'app_secret';
  static const String _kToken = 'access_token';
  static const String _kBaseUrl = 'base_url';
  static const String _kGroupId = 'group_id';
  static const String _kLang = 'lang';
  static const String _kThreshold = 'threshold_mb';
  static const String _kGenerated = 'generated_vouchers';
  static const String _kPortal = 'portal_cookies';
  static const String _kBlocked = 'blocked_macs';
  static const String _kAutoRefresh = 'auto_refresh';
  static const int maxGeneratedStored = 4000;

  final SharedPreferences _prefs;
  final RuijieApi _api;

  // Lifecycle / connection
  bool initialized = false;
  bool restoring = false;
  bool connecting = false;
  bool connected = false;
  String? connectionError;
  Object? connectionFailure;

  // Credentials (kept so Settings and Login can show them)
  String _mode = RuijieApi.modeAppId;
  String _appId = '';
  String _appSecret = '';
  String _token = '';
  String _baseUrl = defaultBase;

  // Account & site
  Map<String, dynamic> account = <String, dynamic>{};
  List<SiteGroup> groups = <SiteGroup>[];
  int? selectedGroupId;

  // Vouchers
  List<Voucher> generated = <Voucher>[];
  List<Voucher> cloudVouchers = <Voucher>[];
  int cloudTotal = 0;
  bool cloudLoading = false;
  bool cloudFetched = false;
  String? cloudError;

  // Packages
  List<VoucherPackage> packages = <VoucherPackage>[];
  bool packagesLoading = false;
  String? packagesError;
  int? _packagesGroupId;

  // Generator
  bool generating = false;
  int generatedDone = 0;
  int generatedTotal = 0;
  int lastGeneratedCount = 0;

  // Online users
  List<OnlineClient> onlineUsers = <OnlineClient>[];
  bool usersLoading = false;
  bool _usersInFlight = false;
  String? usersError;
  DateTime? usersUpdatedAt;
  bool autoRefresh = true;
  Timer? _usersTimer;
  String? blockingMac;
  final Set<String> _blockedMacs = <String>{};

  // Portal session
  String portalCookies = '';
  bool portalBusy = false;

  // Preferences
  String lang = 'en';
  int thresholdMb = 500;

  static Future<AppState> create() async {
    final prefs = await SharedPreferences.getInstance();
    final state = AppState._(prefs);
    state._loadLocal();
    state.initialized = true;
    if (state._hasCreds) {
      state.restoring = true;
      unawaited(state._restoreSession());
    }
    return state;
  }

  Future<void> _restoreSession() async {
    try {
      await connect(
        mode: _mode,
        appId: _appId,
        secret: _appSecret,
        token: _token,
        baseUrl: _baseUrl,
        reuseAppIdToken: true,
      );
    } finally {
      restoring = false;
      notifyListeners();
    }
  }

  RuijieApi get api => _api;

  String get authMode => _mode;
  String get appId => _appId;
  String get appSecret => _appSecret;
  String get accessToken => _token;
  String get serverUrl => _baseUrl;
  bool get hasPortalSession => portalCookies.isNotEmpty;
  bool get hasCreds => _hasCreds;

  bool get _hasCreds {
    if (_mode == RuijieApi.modeToken) return _token.isNotEmpty;
    return _appId.isNotEmpty && _appSecret.isNotEmpty;
  }

  SiteGroup? get selectedGroup {
    for (final g in groups) {
      if (g.id == selectedGroupId) return g;
    }
    return null;
  }

  /// Friendly account name for the Settings / site picker.
  String get accountName {
    final name = firstString(account, [
      'name',
      'accountName',
      'userName',
      'username',
      'email',
      'mobile',
      'nickName',
    ]);
    if (name.isNotEmpty) return name;
    return selectedGroup?.name ?? '';
  }

  Set<String> get blockedMacs => Set<String>.unmodifiable(_blockedMacs);

  List<OnlineClient> get bypassClients {
    final threshold = (thresholdMb * 1024 * 1024).toDouble();
    return onlineUsers
        .where((u) => u.isBypassRisk(threshold))
        .toList(growable: false);
  }

  bool isBlocked(String mac) {
    final n = normalizeMac(mac);
    return n.isNotEmpty && _blockedMacs.contains(n);
  }

  bool isBlocking(String mac) {
    final n = normalizeMac(mac);
    return blockingMac != null && blockingMac == n;
  }

  // ── Startup / persistence ─────────────────────────────────────────

  void _loadLocal() {
    try {
      _mode = _prefs.getString(_kMode) ?? RuijieApi.modeAppId;
      if (_mode != RuijieApi.modeToken) _mode = RuijieApi.modeAppId;
      _appId = _prefs.getString(_kAppId) ?? '';
      _appSecret = _prefs.getString(_kSecret) ?? '';
      _token = _prefs.getString(_kToken) ?? '';
      _baseUrl = normalizeBaseUrl(_prefs.getString(_kBaseUrl) ?? defaultBase);
      lang = _prefs.getString(_kLang) == 'my' ? 'my' : 'en';
      thresholdMb = (_prefs.getInt(_kThreshold) ?? 500)
          .clamp(1, 102400)
          .toInt();
      autoRefresh = _prefs.getBool(_kAutoRefresh) ?? true;
      portalCookies = _prefs.getString(_kPortal) ?? '';
      selectedGroupId = _prefs.getInt(_kGroupId);

      final rawGenerated = _prefs.getString(_kGenerated);
      if (rawGenerated != null && rawGenerated.trim().isNotEmpty) {
        final decoded = jsonDecode(rawGenerated);
        if (decoded is List) {
          generated = decoded
              .whereType<Map>()
              .map((m) => Voucher.fromPrefsJson(asMap(m)))
              .where((v) => v.code.isNotEmpty)
              .toList();
        }
      }

      final blocked = _prefs.getStringList(_kBlocked) ?? const <String>[];
      for (final m in blocked) {
        final n = normalizeMac(m);
        if (n.isNotEmpty) _blockedMacs.add(n);
      }
    } catch (_) {
      // Corrupt local data should never block app start.
    }
  }

  Future<void> setLang(String value) async {
    final next = value == 'my' ? 'my' : 'en';
    if (lang == next) return;
    lang = next;
    await _prefs.setString(_kLang, next);
    notifyListeners();
  }

  Future<void> setThresholdMb(int value) async {
    final next = value.clamp(1, 102400).toInt();
    if (thresholdMb == next) return;
    thresholdMb = next;
    await _prefs.setInt(_kThreshold, next);
    notifyListeners();
  }

  void setAutoRefresh(bool value) {
    if (autoRefresh == value) return;
    autoRefresh = value;
    _prefs.setBool(_kAutoRefresh, value);
    if (value) {
      _startTimer();
      if (connected) unawaited(refreshUsers(silent: true));
    } else {
      _usersTimer?.cancel();
      _usersTimer = null;
    }
    notifyListeners();
  }

  void _startTimer() {
    _usersTimer?.cancel();
    _usersTimer = null;
    if (!autoRefresh) return;
    _usersTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (connected && !_usersInFlight) {
        unawaited(refreshUsers(silent: true));
      }
    });
  }

  // ── Connect / disconnect ──────────────────────────────────────────

  Future<bool> connect({
    required String mode,
    String appId = '',
    String secret = '',
    String token = '',
    String baseUrl = defaultBase,
    bool reuseAppIdToken = false,
  }) async {
    if (connecting) return false;
    connecting = true;
    connectionError = null;
    connectionFailure = null;
    notifyListeners();

    final cleanMode = mode == RuijieApi.modeToken
        ? RuijieApi.modeToken
        : RuijieApi.modeAppId;
    final cleanBase = normalizeBaseUrl(baseUrl);
    final cleanAppId = appId.trim();
    final cleanSecret = secret.trim();
    final cleanToken = token.trim();

    try {
      if (cleanMode == RuijieApi.modeToken && cleanToken.isEmpty) {
        throw const RuijieException(4, 'Access token is required.');
      }
      _api.configure(
        mode: cleanMode,
        appId: cleanAppId,
        secret: cleanSecret,
        token: cleanMode == RuijieApi.modeAppId
            ? (reuseAppIdToken ? cleanToken : '')
            : cleanToken,
        baseUrl: cleanBase,
      );
      if (cleanMode == RuijieApi.modeAppId &&
          !(reuseAppIdToken && cleanToken.isNotEmpty)) {
        await _api.authenticate();
      }

      final accountInfo = await _api.getAccountInfo();
      final loadedGroups = await _api.getGroupTree();

      _mode = cleanMode;
      _appId = cleanAppId;
      _appSecret = cleanSecret;
      _baseUrl = cleanBase;
      _token = cleanMode == RuijieApi.modeToken
          ? cleanToken
          : (_api.accessToken ?? cleanToken);

      account = accountInfo;
      groups = loadedGroups;
      connected = true;
      connectionError = null;
      connectionFailure = null;

      int? wanted = selectedGroupId;
      if (wanted == null) {
        // Keep the last chosen site if it still exists.
        for (final g in groups) {
          if (g.name == _prefs.getString('last_group_name')) wanted = g.id;
        }
      }
      SiteGroup? chosen;
      for (final g in groups) {
        if (g.id == wanted) {
          chosen = g;
          break;
        }
      }
      chosen ??= groups.isNotEmpty ? groups.first : null;
      selectedGroupId = chosen?.id;

      await _persistCreds();
      if (chosen != null) {
        await _prefs.setInt(_kGroupId, chosen.id);
        await _prefs.setString('last_group_name', chosen.name);
      }

      // Reset per-site caches.
      packages = <VoucherPackage>[];
      packagesError = null;
      _packagesGroupId = null;
      cloudVouchers = <Voucher>[];
      cloudTotal = 0;
      cloudFetched = false;
      cloudError = null;
      onlineUsers = <OnlineClient>[];
      usersError = null;
      usersUpdatedAt = null;

      connecting = false;
      notifyListeners();

      _startTimer();
      if (selectedGroupId != null) {
        unawaited(loadPackages());
        if (autoRefresh) unawaited(refreshUsers(silent: true));
      }
      return true;
    } catch (e) {
      connecting = false;
      connected = false;
      connectionError = _rawError(e);
      connectionFailure = e;
      notifyListeners();
      return false;
    }
  }

  String _rawError(Object e) {
    if (e is RuijieException) {
      if (e.code == 1 || e.code == 1009) return 'Invalid App ID or App Secret.';
      if (e.code == 3 || e.code == 4) {
        return 'Access token is invalid or expired.';
      }
      return e.message;
    }
    if (e is NetworkException) return e.message;
    return e.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _persistCreds() async {
    await _prefs.setString(_kMode, _mode);
    await _prefs.setString(_kAppId, _mode == RuijieApi.modeAppId ? _appId : '');
    await _prefs.setString(
      _kSecret,
      _mode == RuijieApi.modeAppId ? _appSecret : '',
    );
    await _prefs.setString(_kToken, _token);
    await _prefs.setString(_kBaseUrl, _baseUrl);
  }

  Future<void> _persistAccessToken() async {
    if (_mode != RuijieApi.modeAppId) return;
    final live = _api.accessToken;
    if (live == null || live.isEmpty || live == _token) return;
    _token = live;
    await _prefs.setString(_kToken, live);
  }

  Future<void> disconnect() async {
    restoring = false;
    _usersTimer?.cancel();
    _usersTimer = null;
    connected = false;
    connecting = false;
    connectionError = null;
    connectionFailure = null;
    _api.clear();
    _appId = '';
    _appSecret = '';
    _token = '';
    _mode = RuijieApi.modeAppId;
    _baseUrl = defaultBase;
    account = <String, dynamic>{};
    groups = <SiteGroup>[];
    selectedGroupId = null;
    packages = <VoucherPackage>[];
    packagesError = null;
    _packagesGroupId = null;
    cloudVouchers = <Voucher>[];
    cloudTotal = 0;
    cloudFetched = false;
    cloudError = null;
    onlineUsers = <OnlineClient>[];
    usersError = null;
    usersUpdatedAt = null;
    blockingMac = null;
    _blockedMacs.clear();
    portalCookies = '';
    portalBusy = false;

    for (final k in [
      _kMode,
      _kAppId,
      _kSecret,
      _kToken,
      _kBaseUrl,
      _kGroupId,
      'last_group_name',
      _kPortal,
      _kBlocked,
    ]) {
      await _prefs.remove(k);
    }
    await PortalService.clearCookies();
    notifyListeners();
  }

  // ── Sites / packages ──────────────────────────────────────────────

  Future<void> selectGroup(int groupId) async {
    if (!connected || selectedGroupId == groupId) return;
    selectedGroupId = groupId;
    await _prefs.setInt(_kGroupId, groupId);
    final g = selectedGroup;
    if (g != null) await _prefs.setString('last_group_name', g.name);

    packages = <VoucherPackage>[];
    packagesError = null;
    _packagesGroupId = null;
    cloudVouchers = <Voucher>[];
    cloudTotal = 0;
    cloudFetched = false;
    cloudError = null;
    onlineUsers = <OnlineClient>[];
    usersError = null;
    usersUpdatedAt = null;
    notifyListeners();

    unawaited(loadPackages());
    if (autoRefresh) unawaited(refreshUsers(silent: true));
  }

  Future<void> loadPackages({bool force = false}) async {
    final groupId = selectedGroupId;
    if (!connected || groupId == null) return;
    if (packagesLoading && _packagesGroupId == groupId) return;
    if (!force && _packagesGroupId == groupId && packages.isNotEmpty) return;

    packagesLoading = true;
    packagesError = null;
    _packagesGroupId = groupId;
    notifyListeners();
    try {
      final loaded = await _api.getUserGroups(groupId);
      await _persistAccessToken();
      if (selectedGroupId == groupId) {
        packages = loaded;
        packagesError = null;
      }
    } catch (e) {
      if (selectedGroupId == groupId) {
        packagesError = _rawError(e);
      }
    } finally {
      if (_packagesGroupId == groupId) packagesLoading = false;
      notifyListeners();
    }
  }

  // ── Vouchers ──────────────────────────────────────────────────────

  Future<void> loadCloudVouchers() async {
    final groupId = selectedGroupId;
    if (!connected || groupId == null || cloudLoading) return;
    cloudLoading = true;
    cloudError = null;
    notifyListeners();
    try {
      final page = await _api.getAllVouchers(groupId);
      await _persistAccessToken();
      if (selectedGroupId == groupId) {
        cloudVouchers = page.list;
        cloudTotal = page.count;
        cloudFetched = true;
      }
    } catch (e) {
      if (selectedGroupId == groupId) {
        cloudError = _rawError(e);
      }
    } finally {
      cloudLoading = false;
      notifyListeners();
    }
  }

  /// Generates vouchers in batches of 500 and stores them on the device.
  /// Returns the number created; on failure [lastGeneratedCount] tells the UI
  /// how many were created before the error.
  Future<int> generateVouchers({
    required VoucherPackage package,
    required int quantity,
    required String codeFormat,
    required int codeSize,
    String comment = '',
    void Function(int done, int total)? onProgress,
  }) async {
    final groupId = selectedGroupId;
    if (!connected || groupId == null) {
      throw const RuijieException(5, 'No site selected.');
    }
    if (generating) {
      throw const RuijieException(25, 'Generation is already running.');
    }
    if (quantity < 1 || quantity > 2000) {
      throw const RuijieException(2, 'Quantity must be between 1 and 2000.');
    }
    if (package.authProfileId.isEmpty) {
      throw const RuijieException(2, 'This package has no voucher profile.');
    }

    String codeType;
    switch (codeFormat) {
      case 'numeric':
        codeType = '3';
        break;
      case 'alpha':
        codeType = '2';
        break;
      case 'alnum':
      default:
        codeType = '1';
        break;
    }

    generating = true;
    generatedDone = 0;
    generatedTotal = quantity;
    lastGeneratedCount = 0;
    notifyListeners();

    const chunkSize = 500;
    final added = <Voucher>[];
    try {
      var remaining = quantity;
      while (remaining > 0) {
        final batch = remaining > chunkSize ? chunkSize : remaining;
        final body = <String, dynamic>{
          'quantity': batch,
          'profile': package.authProfileId,
          'userGroupId': package.id,
          'createCodeType': codeType,
          'codeSize': codeSize,
          if (comment.trim().isNotEmpty) 'comment': comment.trim(),
          if (package.name.isNotEmpty) 'packageName': package.name,
          if (package.name.isNotEmpty) 'profileName': package.name,
          if (package.name.isNotEmpty) 'userGroupName': package.name,
        };
        final rawList = await _api.createVouchers(groupId, body);
        for (final raw in rawList) {
          final v = Voucher.fromCreateJson(raw, package);
          if (v.code.isEmpty) continue;
          final normalized = Voucher(
            code: v.code,
            packageName: v.packageName.isEmpty ? package.name : v.packageName,
            price: v.price,
            timePeriodMinutes: v.timePeriodMinutes > 0
                ? v.timePeriodMinutes
                : package.timePeriodMinutes,
            status: v.status,
            createTimeMs:
                v.createTimeMs ?? DateTime.now().millisecondsSinceEpoch,
            expiryTimeMs: v.expiryTimeMs,
            usedTimeMinutes: v.usedTimeMinutes,
            comment: v.comment.isEmpty ? comment.trim() : v.comment,
            uuid: v.uuid,
            local: true,
          );
          added.add(normalized);
        }
        await _persistAccessToken();
        lastGeneratedCount = added.length;
        generatedDone = added.length > quantity ? quantity : added.length;
        remaining -= batch;
        if (onProgress != null) {
          onProgress(
            generatedDone > quantity ? quantity : generatedDone,
            quantity,
          );
        }
        notifyListeners();
      }
      if (added.isEmpty) {
        throw const RuijieException(
          -1,
          'Ruijie Cloud did not return any voucher codes.',
        );
      }
      generated.addAll(added);
      await _saveGenerated();
      return added.length;
    } finally {
      if (added.isNotEmpty) {
        // Persist partial batches too, even if a later chunk failed.
        final alreadyStored =
            generated.length >= added.length && _endsWithSameCodes(added);
        if (!alreadyStored) {
          generated.addAll(added);
        }
        lastGeneratedCount = added.length;
        await _saveGenerated();
      }
      generating = false;
      notifyListeners();
    }
  }

  bool _endsWithSameCodes(List<Voucher> tail) {
    if (generated.length < tail.length) return false;
    final offset = generated.length - tail.length;
    for (var i = 0; i < tail.length; i++) {
      if (generated[offset + i].code != tail[i].code) return false;
    }
    return true;
  }

  Future<void> _saveGenerated() async {
    if (generated.length > maxGeneratedStored) {
      generated = generated.sublist(generated.length - maxGeneratedStored);
    }
    final payload = jsonEncode(generated.map((v) => v.toPrefsJson()).toList());
    await _prefs.setString(_kGenerated, payload);
  }

  Future<void> clearGenerated({String? code}) async {
    if (code == null) {
      generated = <Voucher>[];
    } else {
      generated = generated.where((v) => v.code != code).toList();
    }
    await _saveGenerated();
    notifyListeners();
  }

  // ── Online users ──────────────────────────────────────────────────

  Future<void> refreshUsers({bool silent = false}) async {
    final groupId = selectedGroupId;
    if (!connected || groupId == null) return;
    if (_usersInFlight) return;
    _usersInFlight = true;
    if (!silent) {
      usersLoading = true;
      notifyListeners();
    } else {
      usersLoading = true;
    }
    try {
      final list = await _api.getOnlineUsers(groupId);
      await _persistAccessToken();
      if (selectedGroupId == groupId) {
        onlineUsers = list;
        usersError = null;
        usersUpdatedAt = DateTime.now();
      }
    } catch (e) {
      if (selectedGroupId == groupId) {
        usersError = _rawError(e);
      }
    } finally {
      _usersInFlight = false;
      usersLoading = false;
      notifyListeners();
    }
  }

  // ── Portal session & MAC block ────────────────────────────────────

  /// Opens the official Ruijie Cloud sign-in page. Returns false if cancelled.
  Future<bool> signInPortal() async {
    if (portalBusy) return false;
    portalBusy = true;
    notifyListeners();
    try {
      final result = await PortalService.login(_api.baseUrl);
      if (result == null) return false;
      final cookies = asString(result['cookies']);
      if (cookies.isEmpty) {
        throw const PortalException(
          'Ruijie sign-in finished without a session cookie. Please try again.',
        );
      }
      portalCookies = cookies;
      await _prefs.setString(_kPortal, cookies);
      return true;
    } finally {
      portalBusy = false;
      notifyListeners();
    }
  }

  Future<void> signOutPortal() async {
    portalCookies = '';
    await _prefs.remove(_kPortal);
    await PortalService.clearCookies();
    notifyListeners();
  }

  void _dropPortalSession() {
    portalCookies = '';
    _prefs.remove(_kPortal);
    unawaited(PortalService.clearCookies());
  }

  Future<void> blockDevice(String mac) => _setBlocked(mac, true);

  Future<void> unblockDevice(String mac) => _setBlocked(mac, false);

  Future<void> _setBlocked(String mac, bool block) async {
    final group = selectedGroup;
    if (group == null) throw const PortalException('No site selected.');
    final norm = normalizeMac(mac);
    if (norm.isEmpty) throw const PortalException('Invalid MAC address.');
    if (portalCookies.isEmpty) throw const PortalRequiredException();

    blockingMac = norm;
    notifyListeners();
    try {
      final envelope = block
          ? PortalEnvelopes.block(group.id, norm)
          : PortalEnvelopes.unblock(group.id, norm);
      final res = await PortalService.post(
        baseUrl: _api.baseUrl,
        apiPath: PortalEnvelopes.apiPath(group.id),
        envelope: envelope,
        cookies: portalCookies,
      );
      _checkPortalResponse(res);
      if (block) {
        _blockedMacs.add(norm);
      } else {
        _blockedMacs.remove(norm);
      }
      await _prefs.setStringList(_kBlocked, _blockedMacs.toList());
    } finally {
      blockingMac = null;
      notifyListeners();
    }
  }

  void _checkPortalResponse(PortalPostResult res) {
    final lower = res.lowerBody;
    if (res.sessionDead ||
        lower.contains('not login') ||
        lower.contains('ssojump') ||
        res.http == 401 ||
        res.http == 403) {
      _dropPortalSession();
      throw const PortalExpiredException();
    }
    if (res.http == 0) {
      throw PortalException(
        res.error.isNotEmpty
            ? res.error
            : 'Network error. Check your connection.',
      );
    }
    if (!res.transportOk) {
      throw PortalException('Ruijie Cloud returned HTTP ${res.http}.');
    }
    final json = res.json;
    if (json != null) {
      if (json.containsKey('code')) {
        final code = asInt(json['code'], 0);
        if (code != 0) {
          final msg = firstString(json, ['msg', 'message', 'error']);
          if (msg.toLowerCase().contains('not login')) {
            _dropPortalSession();
            throw const PortalExpiredException();
          }
          throw PortalException(
            msg.isNotEmpty ? msg : 'Ruijie Cloud returned code $code.',
          );
        }
      }
      final ok = json['success'];
      if (ok == false) {
        final msg = firstString(json, ['msg', 'message', 'error']);
        throw PortalException(
          msg.isNotEmpty ? msg : 'Ruijie Cloud rejected the request.',
        );
      }
    } else if (lower.contains('error') || lower.contains('failed')) {
      throw const PortalException('Ruijie Cloud rejected the request.');
    }
  }

  @override
  void dispose() {
    _usersTimer?.cancel();
    _api.dispose();
    super.dispose();
  }
}
