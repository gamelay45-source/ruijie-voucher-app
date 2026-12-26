import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/ruijie_api.dart';
import '../models/models.dart';
import '../services/portal_login.dart';
import '../services/portal_service.dart';
import '../services/secure_store.dart';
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
  AppState._(this._prefs, this._secure)
    : _api = RuijieApi(baseUrl: defaultBase);

  static const String defaultBase = RuijieApi.defaultBase;

  static const String _kMode = 'auth_mode';
  static const String _kAppId = 'app_id';
  static const String _kSecret = 'app_secret';
  static const String _kEmail = 'email';
  static const String _kPassword = 'password';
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

  static const List<String> _secretKeys = [
    _kAppId,
    _kSecret,
    _kEmail,
    _kPassword,
    _kToken,
    _kPortal,
  ];

  final SharedPreferences _prefs;
  final SecureStore _secure;
  final RuijieApi _api;

  // Lifecycle / connection
  bool initialized = false;
  bool restoring = false;
  bool connecting = false;
  bool connected = false;
  String? connectionError;
  Object? connectionFailure;

  // Credentials (kept so Settings and Login can show them)
  String _mode = RuijieApi.modeEmail;
  String _appId = '';
  String _appSecret = '';
  String _email = '';
  String _password = '';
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
  String? portalError;

  // Preferences
  String lang = 'en';
  int thresholdMb = 500;

  static Future<AppState> create() async {
    final prefs = await SharedPreferences.getInstance();
    final state = AppState._(prefs, SecureStore(prefs));
    await state._loadLocal();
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
        email: _email,
        password: _password,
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
  String get email => _email;
  String get password => _password;
  String get accessToken => _token;
  String get serverUrl => _baseUrl;
  bool get hasPortalSession => portalCookies.isNotEmpty;
  bool get canAutoPortalSignIn =>
      _mode == RuijieApi.modeEmail && _email.isNotEmpty && _password.isNotEmpty;
  bool get hasCreds => _hasCreds;

  bool get _hasCreds {
    if (_mode == RuijieApi.modeEmail) {
      return _email.isNotEmpty && _password.isNotEmpty;
    }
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
    if (_mode == RuijieApi.modeEmail && _email.isNotEmpty) return _email;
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
    if (_email.isNotEmpty) return _email;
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

  Future<void> _loadLocal() async {
    try {
      _mode = _prefs.getString(_kMode) ?? RuijieApi.modeEmail;
      if (_mode != RuijieApi.modeToken &&
          _mode != RuijieApi.modeAppId &&
          _mode != RuijieApi.modeEmail) {
        _mode = RuijieApi.modeEmail;
      }
      _baseUrl = normalizeBaseUrl(_prefs.getString(_kBaseUrl) ?? defaultBase);
      lang = _prefs.getString(_kLang) == 'my' ? 'my' : 'en';
      thresholdMb = (_prefs.getInt(_kThreshold) ?? 500)
          .clamp(1, 102400)
          .toInt();
      autoRefresh = _prefs.getBool(_kAutoRefresh) ?? true;
      selectedGroupId = _prefs.getInt(_kGroupId);

      _email = await _secure.read(_kEmail);
      _password = await _secure.read(_kPassword);
      _appId = await _secure.read(_kAppId);
      _appSecret = await _secure.read(_kSecret);
      _token = await _secure.read(_kToken);
      portalCookies = await _secure.read(_kPortal);

      // Migrate credentials written by older builds to plain SharedPreferences.
      final legacyEmail = _prefs.getString(_kEmail) ?? '';
      final legacyPassword = _prefs.getString(_kPassword) ?? '';
      final legacyAppId = _prefs.getString(_kAppId) ?? '';
      final legacySecret = _prefs.getString(_kSecret) ?? '';
      final legacyToken = _prefs.getString(_kToken) ?? '';
      final legacyPortal = _prefs.getString(_kPortal) ?? '';
      if (_email.isEmpty) _email = legacyEmail;
      if (_password.isEmpty) _password = legacyPassword;
      if (_appId.isEmpty) _appId = legacyAppId;
      if (_appSecret.isEmpty) _appSecret = legacySecret;
      if (_token.isEmpty) _token = legacyToken;
      if (portalCookies.isEmpty) portalCookies = legacyPortal;

      if (_secretKeys.any((key) => _prefs.containsKey(key))) {
        await _persistSecure();
        for (final key in _secretKeys) {
          await _prefs.remove(key);
        }
      }

      try {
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
        // Corrupt cached vouchers should never block app start.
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
    String email = '',
    String password = '',
    String token = '',
    String baseUrl = defaultBase,
    bool reuseAppIdToken = false,
  }) async {
    if (connecting) return false;
    connecting = true;
    connectionError = null;
    connectionFailure = null;
    portalError = null;
    notifyListeners();

    final cleanMode = mode == RuijieApi.modeToken
        ? RuijieApi.modeToken
        : (mode == RuijieApi.modeEmail
              ? RuijieApi.modeEmail
              : RuijieApi.modeAppId);
    final cleanBase = normalizeBaseUrl(baseUrl);
    final cleanAppId = appId.trim();
    final cleanSecret = secret.trim();
    final cleanEmail = email.trim();
    final cleanPassword = password;
    final cleanToken = token.trim();

    try {
      if (cleanMode == RuijieApi.modeToken && cleanToken.isEmpty) {
        throw const RuijieException(4, 'Access token is required.');
      }
      if (cleanMode == RuijieApi.modeEmail &&
          (cleanEmail.isEmpty || cleanPassword.isEmpty)) {
        throw const RuijieException(1106, 'Email and password are required.');
      }
      final reuseSavedPortal =
          cleanMode == RuijieApi.modeEmail &&
          cleanBase == _baseUrl &&
          cleanEmail.toLowerCase() == _email.trim().toLowerCase();
      _api.configure(
        mode: cleanMode,
        appId: cleanAppId,
        secret: cleanSecret,
        email: cleanEmail,
        password: cleanPassword,
        token: cleanMode == RuijieApi.modeToken
            ? cleanToken
            : (cleanMode == RuijieApi.modeAppId && reuseAppIdToken
                  ? cleanToken
                  : ''),
        baseUrl: cleanBase,
        portalCookies: reuseSavedPortal ? portalCookies : '',
      );
      if (cleanMode == RuijieApi.modeEmail) {
        // Reuse the saved portal session when present; the API signs in again
        // automatically if Ruijie reports that it has expired.
        if (_api.portalCookies.isEmpty) {
          await _api.authenticate();
        }
      } else if (cleanMode == RuijieApi.modeAppId &&
          !(reuseAppIdToken && cleanToken.isNotEmpty)) {
        await _api.authenticate();
      }

      final accountInfo = await _api.getAccountInfo();
      final loadedGroups = await _api.getGroupTree();

      _mode = cleanMode;
      _appId = cleanMode == RuijieApi.modeAppId ? cleanAppId : '';
      _appSecret = cleanMode == RuijieApi.modeAppId ? cleanSecret : '';
      _email = cleanMode == RuijieApi.modeEmail ? cleanEmail : '';
      _password = cleanMode == RuijieApi.modeEmail ? cleanPassword : '';
      _baseUrl = cleanBase;
      _token = cleanMode == RuijieApi.modeToken
          ? cleanToken
          : (_api.accessToken ?? cleanToken);
      if (cleanMode == RuijieApi.modeEmail) {
        portalCookies = _api.portalCookies;
      }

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
      if (cleanMode == RuijieApi.modeEmail &&
          cleanBase == _baseUrl &&
          cleanEmail.toLowerCase() == _email.trim().toLowerCase() &&
          cleanPassword == _password) {
        // If a silent re-login succeeded before a later call failed, keep the
        // fresh portal cookie for the next attempt / app restart.
        await _syncPortalFromApi(persist: true);
      }
      connecting = false;
      connected = false;
      connectionError = _rawError(e);
      connectionFailure = e;
      notifyListeners();
      return false;
    }
  }

  /// Copies portal cookie changes made by auto re-login out of the API client.
  Future<void> _syncPortalFromApi({bool persist = false}) async {
    if (_api.authMode != RuijieApi.modeEmail) return;
    final live = _api.portalCookies;
    if (live == portalCookies) return;
    portalCookies = live;
    if (persist) {
      await _secure.write(_kPortal, live);
      await _prefs.remove(_kPortal);
    }
  }

  String _rawError(Object e) {
    if (e is RuijieException) {
      final lower = e.message.toLowerCase();
      if (e.code == 1 || e.code == 1009) return 'Invalid App ID or App Secret.';
      if ((e.code == 1106 || e.code == 17) && lower.contains('required')) {
        return e.message;
      }
      if (e.code == 1106 || e.code == 17) return 'Incorrect email or password.';
      if (e.code == 3 || e.code == 4) {
        final lower = e.message.toLowerCase();
        if (lower.contains('portal') ||
            lower.contains('sign in') ||
            lower.contains('session expired')) {
          return e.message;
        }
        return 'Access token is invalid or expired.';
      }
      return e.message;
    }
    if (e is PortalTwoFactorException) {
      return 'Two-factor authentication is enabled on this account.';
    }
    if (e is PortalException) {
      final raw = e.message.trim();
      final lower = raw.toLowerCase();
      if (lower.contains('incorrect username or password') ||
          lower.contains('incorrect email') ||
          lower.contains('email or password')) {
        return 'Incorrect email or password.';
      }
      return raw;
    }
    if (e is NetworkException) return e.message;
    return e.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _persistSecure() async {
    await _secure.write(_kEmail, _mode == RuijieApi.modeEmail ? _email : '');
    await _secure.write(
      _kPassword,
      _mode == RuijieApi.modeEmail ? _password : '',
    );
    await _secure.write(_kAppId, _mode == RuijieApi.modeAppId ? _appId : '');
    await _secure.write(
      _kSecret,
      _mode == RuijieApi.modeAppId ? _appSecret : '',
    );
    await _secure.write(_kToken, _token);
    await _secure.write(_kPortal, portalCookies);
  }

  Future<void> _persistCreds() async {
    await _prefs.setString(_kMode, _mode);
    await _prefs.setString(_kBaseUrl, _baseUrl);
    await _persistSecure();
  }

  Future<void> _persistAccessToken() async {
    if (_mode != RuijieApi.modeToken) {
      final live = _api.accessToken;
      if (live != null && live.isNotEmpty && live != _token) {
        _token = live;
        await _secure.write(_kToken, live);
      }
    }
    if (_mode == RuijieApi.modeEmail) {
      final livePortal = _api.portalCookies;
      if (livePortal != portalCookies) {
        portalCookies = livePortal;
        await _secure.write(_kPortal, livePortal);
        await _prefs.remove(_kPortal);
      }
    }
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
    _email = '';
    _password = '';
    _token = '';
    _mode = RuijieApi.modeEmail;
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
    portalError = null;

    for (final k in [
      _kMode,
      _kBaseUrl,
      _kGroupId,
      'last_group_name',
      _kBlocked,
      ..._secretKeys,
    ]) {
      await _prefs.remove(k);
    }
    for (final k in _secretKeys) {
      await _secure.remove(k);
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
      if (selectedGroupId == groupId) {
        packages = loaded;
        packagesError = null;
      }
    } catch (e) {
      if (selectedGroupId == groupId) {
        packagesError = _rawError(e);
      }
    } finally {
      await _persistAccessToken();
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
      await _persistAccessToken();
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
      await _persistAccessToken();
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
      await _persistAccessToken();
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
      if (!_hasPortalSessionCookie(cookies)) {
        throw const PortalException(
          'Ruijie sign-in finished without a session cookie. Please try again.',
        );
      }
      portalCookies = cookies;
      _api.setPortalCookies(cookies);
      portalError = null;
      await _secure.write(_kPortal, cookies);
      await _prefs.remove(_kPortal);
      return true;
    } catch (e) {
      portalError = _rawError(e);
      rethrow;
    } finally {
      portalBusy = false;
      notifyListeners();
    }
  }

  /// Signs in to the web portal over HTTPS with the saved email & password and
  /// stores the resulting `/webproxy` session cookie.
  Future<void> _portalSignInWithCredentials(
    String email,
    String password,
  ) async {
    try {
      final cookies = await _api.signInPortal(email: email, password: password);
      portalCookies = cookies;
      portalError = null;
      await _secure.write(_kPortal, cookies);
      await _prefs.remove(_kPortal);
    } catch (e) {
      portalError = _rawError(e);
      rethrow;
    }
  }

  Future<void> signOutPortal() async {
    portalCookies = '';
    portalError = null;
    _api.setPortalCookies('');
    await _secure.write(_kPortal, '');
    await _prefs.remove(_kPortal);
    await PortalService.clearCookies();
    notifyListeners();
  }

  static bool _hasPortalSessionCookie(String header) {
    for (final part in header.split(';')) {
      final p = part.trim();
      if (p.startsWith('SESSION=') && p.length > 'SESSION='.length) {
        return true;
      }
    }
    return false;
  }

  Future<void> _dropPortalSession() async {
    portalCookies = '';
    _api.setPortalCookies('');
    await _secure.write(_kPortal, '');
    await _prefs.remove(_kPortal);
    await PortalService.clearCookies();
  }

  Future<void> blockDevice(String mac) => _setBlocked(mac, true);

  Future<void> unblockDevice(String mac) => _setBlocked(mac, false);

  Future<void> _setBlocked(String mac, bool block) async {
    final group = selectedGroup;
    if (group == null) throw const PortalException('No site selected.');
    final norm = normalizeMac(mac);
    if (norm.isEmpty) throw const PortalException('Invalid MAC address.');
    if (portalCookies.isEmpty) {
      if (_mode == RuijieApi.modeEmail &&
          _email.isNotEmpty &&
          _password.isNotEmpty) {
        await _portalSignInWithCredentials(_email, _password);
      } else {
        throw const PortalRequiredException();
      }
    }

    blockingMac = norm;
    notifyListeners();
    try {
      final envelope = block
          ? PortalEnvelopes.block(group.id, norm)
          : PortalEnvelopes.unblock(group.id, norm);
      var reauthenticated = false;
      while (true) {
        try {
          final res = await PortalService.post(
            baseUrl: _api.baseUrl,
            apiPath: PortalEnvelopes.apiPath(group.id),
            envelope: envelope,
            cookies: portalCookies,
          );
          await _checkPortalResponse(res);
          break;
        } on PortalExpiredException {
          if (_mode == RuijieApi.modeEmail &&
              !reauthenticated &&
              _email.isNotEmpty &&
              _password.isNotEmpty) {
            reauthenticated = true;
            await _portalSignInWithCredentials(_email, _password);
            continue;
          }
          rethrow;
        }
      }
      await _persistAccessToken();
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

  Future<void> _checkPortalResponse(PortalPostResult res) async {
    final lower = res.lowerBody;
    if (res.sessionDead ||
        lower.contains('not login') ||
        lower.contains('ssojump') ||
        res.http == 401 ||
        res.http == 403) {
      await _dropPortalSession();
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
        if (code == 3 || code == -97 || code == 401 || code == 403) {
          await _dropPortalSession();
          throw const PortalExpiredException();
        }
        if (code != 0) {
          final msg = firstString(json, ['msg', 'message', 'error']);
          if (msg.toLowerCase().contains('not login')) {
            await _dropPortalSession();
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
