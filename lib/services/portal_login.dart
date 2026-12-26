import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'portal_envelopes.dart';

/// Raised when Ruijie Cloud asks for a two-factor code before it will create
/// a portal session. The user can still finish sign-in in the in-app browser.
class PortalTwoFactorException extends PortalException {
  const PortalTwoFactorException()
    : super(
        'Two-factor authentication is enabled on this account. Sign in to the '
        'portal manually.',
      );
}

/// Pure-Dart sign-in against the Ruijie Cloud web portal (SSO) with an email
/// and password. Mirrors the official `/sso/login` page:
///
///  1. GET  `/sso/login?service=.../webproxy/private/login` to obtain the CAS
///     session + form tokens.
///  2. POST `/sso/validate/password` with the RSA-encrypted password.
///  3. POST `/sso/login?service=...` with the form fields and follow redirects
///     until the `/webproxy` session cookie is issued.
///
/// The returned cookie header can be sent to `/webproxy/common/api` (used for
/// MAC block / unblock).
class PortalSsoClient {
  static const Duration _timeout = Duration(seconds: 30);
  static const int _maxRedirects = 8;

  /// Public key published by the Ruijie Cloud web sign-in page
  /// (`/sso/assets/ssologin/js/init.intl.js`). 512-bit RSA, PKCS#1 v1.5.
  static const String _rsaModulusHex =
      'A8DE52F7FF1064AB858500A5994945862C60891642EE6D70F73C6E4595AA7940'
      '16B2655569AF803E7377D49EBE2EEA34897DFB536F36515CAA250682C7AF08D3';
  static const int _rsaExponent = 65537;
  static const int _rsaBlockSize = 64;

  static final BigInt _rsaModulus = BigInt.parse(_rsaModulusHex, radix: 16);

  /// Encrypts [password] the same way the official SSO page does.
  static String encryptPassword(String password) {
    final message = utf8.encode(password);
    if (message.length > _rsaBlockSize - 11) {
      throw const PortalException('Password is too long.');
    }

    final paddingLength = _rsaBlockSize - 3 - message.length;
    final block = Uint8List(_rsaBlockSize);
    block[0] = 0x00;
    block[1] = 0x02;
    final random = Random.secure();
    for (var i = 0; i < paddingLength; i++) {
      var b = 1 + random.nextInt(255);
      block[2 + i] = b;
    }
    block[2 + paddingLength] = 0x00;
    block.setRange(3 + paddingLength, _rsaBlockSize, message);

    var value = BigInt.zero;
    for (final byte in block) {
      value = (value << 8) | BigInt.from(byte);
    }
    var encrypted = value.modPow(BigInt.from(_rsaExponent), _rsaModulus);
    final bytes = Uint8List(_rsaBlockSize);
    final mask = BigInt.from(0xff);
    for (var i = _rsaBlockSize - 1; i >= 0; i--) {
      bytes[i] = (encrypted & mask).toInt();
      encrypted = encrypted >> 8;
    }
    return base64.encode(bytes);
  }

  static Future<String> signIn({
    required String baseUrl,
    required String email,
    required String password,
    http.Client? client,
  }) async {
    final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final base = Uri.parse(cleanBase);
    if (base.scheme != 'http' && base.scheme != 'https' || base.host.isEmpty) {
      throw const PortalException('Invalid Ruijie Cloud server address.');
    }

    final httpClient = client ?? http.Client();
    final jar = _CookieJar();
    final session = _SsoHttp(httpClient, jar);

    Uri endpoint(String path, [Map<String, String>? query]) => Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.hasPort ? base.port : null,
      path: path,
      queryParameters: query == null || query.isEmpty ? null : query,
    );

    try {
      final serviceUrl = '$cleanBase/webproxy/private/login';
      final loginPageUrl = endpoint('/sso/login', {'service': serviceUrl});
      final loginPage = await session.request('GET', loginPageUrl);
      if (loginPage.status != 200) {
        throw PortalException(
          'Ruijie Cloud sign-in page returned HTTP ${loginPage.status}.',
        );
      }
      final hidden = _hiddenInputs(loginPage.text);
      final lt = hidden['lt'] ?? '';
      final execution = hidden['execution'] ?? '';
      if (lt.isEmpty || execution.isEmpty) {
        throw const PortalException(
          'Ruijie Cloud sign-in page did not include the expected form. '
          'Please try again or use the in-app sign-in browser.',
        );
      }

      final encrypted = encryptPassword(password);
      final validate = await session.request(
        'POST',
        endpoint('/sso/validate/password'),
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          'Accept': 'application/json, text/plain, */*',
          'X-Requested-With': 'XMLHttpRequest',
          'Origin': cleanBase,
          'Referer': loginPageUrl.toString(),
        },
        body: utf8.encode(
          jsonEncode({'account': email, 'password': encrypted}),
        ),
      );
      Map<String, dynamic> validateJson = <String, dynamic>{};
      try {
        final decoded = jsonDecode(utf8.decode(validate.bodyBytes));
        if (decoded is Map) {
          validateJson = decoded.map(
            (key, value) => MapEntry(key.toString(), value),
          );
        }
      } catch (_) {}
      final validateCode = _asInt(validateJson['code'], -1);
      if (validate.status != 200 || validateCode != 0 || validateJson.isEmpty) {
        final msg = _asString(validateJson['msg'] ?? validateJson['message']);
        throw PortalException(
          msg.isNotEmpty
              ? msg
              : 'Incorrect username or password. Please try again.',
        );
      }
      final twoFactorRaw = validateJson['isOpen2FA'];
      final twoFactor =
          twoFactorRaw == true ||
          twoFactorRaw == 1 ||
          (twoFactorRaw != null &&
              (twoFactorRaw.toString().trim() == '1' ||
                  twoFactorRaw.toString().trim().toLowerCase() == 'true'));
      if (twoFactor) {
        throw const PortalTwoFactorException();
      }
      var area = _asString(
        validateJson['area'] ?? hidden['selectedCloud'] ?? '',
      );
      if (area.isEmpty) area = 'AS';

      final hiddenEventId = _asString(hidden['_eventId']);
      final form = <String, String>{
        ...hidden,
        'username': email,
        'password': encrypted,
        'action': '',
        '_eventId': hiddenEventId.isEmpty ? 'submit' : hiddenEventId,
        'timeZone': 'GMT+07:00',
        'selectedCloud': area,
        'googleTotpCode': '',
        'disposableCode': '',
        'submit': 'Sign In',
      };
      final submit = await session.request(
        'POST',
        endpoint('/sso/login', {'service': serviceUrl}),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          'Origin': cleanBase,
          'Referer': loginPageUrl.toString(),
        },
        body: utf8.encode(Uri(queryParameters: form).query),
      );

      if (jar.hasSession) {
        final cookies = jar.headerFor('/webproxy/common/api');
        if (cookies.isNotEmpty && cookies.contains('SESSION=')) {
          return cookies;
        }
      }

      final pageError = _extractErrorMessage(submit.text);
      if (pageError.isNotEmpty) {
        throw PortalException(pageError);
      }
      if (submit.text.contains('Two-factor authentication') ||
          submit.text.contains('two2faView')) {
        throw const PortalTwoFactorException();
      }
      throw const PortalException(
        'Ruijie Cloud did not return a portal session. Check your email and '
        'password, or use the in-app sign-in browser.',
      );
    } on TimeoutException {
      throw const PortalException(
        'Ruijie Cloud portal sign-in timed out. Please try again.',
      );
    } on PortalException {
      rethrow;
    } on http.ClientException catch (e) {
      throw PortalException(
        e.message.isEmpty
            ? 'Network error during portal sign-in. Check your connection.'
            : e.message,
      );
    } catch (e) {
      throw PortalException('Portal sign-in failed: $e');
    } finally {
      if (client == null) httpClient.close();
    }
  }

  static String _asString(dynamic value) =>
      value == null ? '' : value.toString().trim();

  static int _asInt(dynamic value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? fallback;
    return fallback;
  }

  static String _decodeEntities(String value) => value
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');

  /// Reads `<input name="..." value="...">` pairs (hidden or not) from HTML.
  static Map<String, String> _hiddenInputs(String html) {
    final out = <String, String>{};
    final tagPattern = RegExp(r'<input\b[^>]*>', caseSensitive: false);
    final namePattern = RegExp(
      r'''\bname\s*=\s*["']([^"']*)["']''',
      caseSensitive: false,
    );
    final valuePattern = RegExp(
      r'''\bvalue\s*=\s*["']([^"']*)["']''',
      caseSensitive: false,
    );
    for (final match in tagPattern.allMatches(html)) {
      final tag = match.group(0) ?? '';
      final name = namePattern.firstMatch(tag)?.group(1) ?? '';
      if (name.isEmpty) continue;
      final value = valuePattern.firstMatch(tag)?.group(1) ?? '';
      out[name] = _decodeEntities(value);
    }
    return out;
  }

  static String _extractErrorMessage(String html) {
    final match = RegExp(
      r'''id\s*=\s*["']msg["'][^>]*>([\s\S]*?)</div>''',
      caseSensitive: false,
    ).firstMatch(html);
    if (match == null) return '';
    final raw = match
        .group(1)!
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return _decodeEntities(raw);
  }
}

class _SsoResponse {
  final int status;
  final Map<String, String> headers;
  final List<int> bodyBytes;

  const _SsoResponse(this.status, this.headers, this.bodyBytes);

  String get text => utf8.decode(bodyBytes, allowMalformed: true);
}

class _SsoHttp {
  final http.Client _client;
  final _CookieJar _jar;

  _SsoHttp(this._client, this._jar);

  Future<_SsoResponse> request(
    String method,
    Uri uri, {
    Map<String, String>? headers,
    List<int>? body,
  }) async {
    var currentMethod = method;
    var currentUri = uri;
    var currentBody = body;
    var currentHeaders = <String, String>{...?headers};
    var currentHost = uri.host;

    for (var hop = 0; hop <= PortalSsoClient._maxRedirects; hop++) {
      final req = http.Request(currentMethod, currentUri);
      req.followRedirects = false;
      req.headers.addAll(currentHeaders);
      if (currentUri.host == currentHost) {
        final cookie = _jar.headerFor(currentUri.path);
        if (cookie.isNotEmpty) req.headers['Cookie'] = cookie;
      }
      if (currentBody != null && currentMethod != 'GET') {
        req.bodyBytes = currentBody;
      }
      final streamed = await _client
          .send(req)
          .timeout(PortalSsoClient._timeout);
      final status = streamed.statusCode;
      final responseHeaders = streamed.headers;
      final setCookies =
          streamed.headersSplitValues['set-cookie'] ?? const <String>[];
      final bytes = await streamed.stream.toBytes().timeout(
        PortalSsoClient._timeout,
      );
      _jar.absorb(setCookies);
      if (_jar.hasSession) {
        return _SsoResponse(status, responseHeaders, bytes);
      }

      final location = responseHeaders['location'] ?? '';
      if (_isRedirect(status) && location.isNotEmpty) {
        if (hop == PortalSsoClient._maxRedirects) {
          return _SsoResponse(status, responseHeaders, bytes);
        }
        final next = currentUri.resolve(location);
        if (status == 303 ||
            ((status == 301 || status == 302) &&
                currentMethod != 'GET' &&
                currentMethod != 'HEAD')) {
          currentMethod = 'GET';
          currentBody = null;
          currentHeaders.remove('Content-Type');
          currentHeaders.remove('content-type');
        }
        if (next.host != currentHost) {
          // Cross-host redirects (e.g. region migration) are followed by the
          // manual sign-in browser instead of sending credentials further.
          return _SsoResponse(status, responseHeaders, bytes);
        }
        currentUri = next;
        continue;
      }
      return _SsoResponse(status, responseHeaders, bytes);
    }
    throw const PortalException('Too many redirects during portal sign-in.');
  }

  static bool _isRedirect(int status) =>
      status == 301 ||
      status == 302 ||
      status == 303 ||
      status == 307 ||
      status == 308;
}

class _StoredCookie {
  final String name;
  final String value;
  final String path;

  const _StoredCookie(this.name, this.value, this.path);
}

class _CookieJar {
  final List<_StoredCookie> _cookies = <_StoredCookie>[];

  bool get hasSession =>
      _cookies.any((c) => c.name == 'SESSION' && c.value.isNotEmpty);

  void absorb(List<String> setCookieHeaders) {
    for (final raw in setCookieHeaders) {
      final parts = raw.split(';');
      if (parts.isEmpty) continue;
      final pair = parts.first.trim();
      final eq = pair.indexOf('=');
      if (eq <= 0) continue;
      final name = pair.substring(0, eq).trim();
      final value = pair.substring(eq + 1).trim();
      if (name.isEmpty) continue;

      var path = '/';
      var remove = value.isEmpty || value == 'deleted';
      for (final attr in parts.skip(1)) {
        final text = attr.trim();
        if (text.isEmpty) continue;
        final i = text.indexOf('=');
        final key = (i < 0 ? text : text.substring(0, i)).trim().toLowerCase();
        final val = i < 0 ? '' : text.substring(i + 1).trim();
        if (key == 'path' && val.isNotEmpty) {
          path = val.startsWith('/') ? val : '/';
        } else if (key == 'max-age') {
          final seconds = int.tryParse(val);
          if (seconds != null && seconds <= 0) remove = true;
        } else if (key == 'expires' && val.contains('1970')) {
          remove = true;
        }
      }

      _cookies.removeWhere((c) => c.name == name && c.path == path);
      if (!remove) {
        _cookies.add(_StoredCookie(name, value, path));
      }
    }
  }

  bool _matches(String cookiePath, String requestPath) {
    final path = requestPath.isEmpty ? '/' : requestPath;
    if (cookiePath == '/' || path == cookiePath) return true;
    final prefix = cookiePath.endsWith('/') ? cookiePath : '$cookiePath/';
    return path.startsWith(prefix);
  }

  String headerFor(String requestPath) {
    final merged = <String, String>{};
    for (final cookie in _cookies) {
      if (_matches(cookie.path, requestPath)) {
        merged[cookie.name] = cookie.value;
      }
    }
    return merged.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('; ');
  }
}
