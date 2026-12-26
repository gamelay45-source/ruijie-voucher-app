import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:space_rj_voucher_manager/api/ruijie_api.dart';
import 'package:space_rj_voucher_manager/models/models.dart';
import 'package:space_rj_voucher_manager/services/portal_envelopes.dart';
import 'package:space_rj_voucher_manager/services/portal_login.dart';
import 'package:space_rj_voucher_manager/services/voucher_pdf.dart';
import 'package:space_rj_voucher_manager/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

String _requestHeader(http.Request req, String name) {
  for (final entry in req.headers.entries) {
    if (entry.key.toLowerCase() == name.toLowerCase()) return entry.value;
  }
  return '';
}

http.Response? _handleSso(
  http.Request req, {
  String session = 'SESSION=fresh',
}) {
  if (req.method == 'GET' && req.url.path == '/sso/login') {
    return http.Response(
      '<input type="hidden" name="lt" value="LT-123">'
      '<input type="hidden" name="execution" value="e1s1">'
      '<input type="hidden" name="sign" value="sign-abc">',
      200,
      headers: {'set-cookie': 'JSESSIONID=js1; Path=/sso; HttpOnly'},
    );
  }
  if (req.method == 'POST' && req.url.path == '/sso/validate/password') {
    return http.Response(
      jsonEncode({'code': 0, 'area': 'AS', 'isOpen2FA': false}),
      200,
    );
  }
  if (req.method == 'POST' && req.url.path == '/sso/login') {
    return http.Response(
      '',
      302,
      headers: {
        'location': '/webproxy/private/login?ticket=ST-1',
        'set-cookie': '$session; Path=/webproxy; HttpOnly',
      },
    );
  }
  return null;
}

void main() {
  group('formatters', () {
    test('MAC formats', () {
      expect(normalizeMac('AA:BB:CC:DD:EE:FF'), 'aabbccddeeff');
      expect(normalizeMac('aabb.ccdd.eeff'), 'aabbccddeeff');
      expect(normalizeMac('bad'), '');
      expect(formatMacColon('AABB.CCDD.EEFF'), 'aa:bb:cc:dd:ee:ff');
      expect(formatMacDotted('AA:BB:CC:DD:EE:FF'), 'aabb.ccdd.eeff');
      expect(formatMacDisplay('aa:bb:cc:dd:ee:ff'), 'AA:BB:CC:DD:EE:FF');
    });

    test('bytes and numbers', () {
      expect(formatBytes(0), '0 B');
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1536), '1.50 KB');
      expect(formatBytes(500 * 1024 * 1024), '500 MB');
      expect(formatNumber(1234567), '1,234,567');
      expect(formatNumber(1234.5), '1,234.5');
      expect(formatNumber(-1000), '-1,000');
    });

    test('validity and time', () {
      expect(formatValidityEn(0), 'Unlimited');
      expect(formatValidityEn(1440), '1 Day');
      expect(formatValidityEn(2880), '2 Days');
      expect(formatValidityEn(120), '2 Hours');
      expect(formatValidityEn(90), '90 Min');
      expect(parseTimeMs(1700000000), 1700000000000);
      expect(parseTimeMs(1700000000000), 1700000000000);
      expect(parseTimeMs('2026-01-02T03:04:05Z'), isNotNull);
      expect(parseTimeMs(''), isNull);
      expect(formatDurationSeconds(3725), '1h 2m');
    });
  });

  group('models', () {
    test('parseGroupTree flattens nested sites', () {
      final sites = parseGroupTree({
        'groups': {
          'groupId': 1,
          'name': 'Root',
          'type': 'ROOT',
          'subGroups': [
            {'groupId': 2, 'name': 'Site A', 'type': 'BUILDING'},
            {
              'groupId': 3,
              'name': 'Branch',
              'subGroups': [
                {'groupId': 4, 'name': 'Floor 1'},
              ],
            },
          ],
        },
      });
      expect(sites.map((e) => e.id).toList(), [1, 2, 3, 4]);
      expect(sites[3].depth, 2);
      expect(sites[0].isRootLike, isTrue);
    });

    test('package parsing', () {
      final p = VoucherPackage.fromJson({
        'id': 9,
        'name': '1 Day 1GB',
        'authProfileId': 'profile-uuid',
        'timePeriod': 1440,
        'quota': 1024,
        'downloadRateLimit': 2048,
        'uploadRateLimit': 512,
        'price': 500,
        'noOfDevice': 2,
      });
      expect(p.id, 9);
      expect(p.name, '1 Day 1GB');
      expect(p.authProfileId, 'profile-uuid');
      expect(p.validityLabel, '1 Day');
      expect(p.downloadRateKbps, 2048);
      expect(p.speedLabel, contains('2 Mbps'));
    });

    test('voucher parsing and status', () {
      expect(parseVoucherStatus('1'), 'unused');
      expect(parseVoucherStatus('2'), 'inuse');
      expect(parseVoucherStatus('3'), 'expired');
      expect(parseVoucherStatus(2), 'inuse');
      final pkg = VoucherPackage(
        id: 9,
        name: '1 Day',
        authProfileId: 'p',
        timePeriodMinutes: 1440,
        price: 500,
      );
      final v = Voucher.fromCreateJson({
        'voucherCode': 'AB12CD34',
        'expiryTime': 1700000000000,
      }, pkg);
      expect(v.code, 'AB12CD34');
      expect(v.packageName, '1 Day');
      expect(v.price, 500);
      expect(v.timePeriodMinutes, 1440);
      expect(v.expiryTimeMs, 1700000000000);
      expect(v.local, isTrue);
      final roundTrip = Voucher.fromPrefsJson(v.toPrefsJson());
      expect(roundTrip.code, 'AB12CD34');
      expect(roundTrip.packageName, '1 Day');
    });

    test('online client bypass logic', () {
      final anon = OnlineClient.fromJson({
        'mac': 'aa:bb:cc:dd:ee:01',
        'ip': '10.0.0.5',
        'flowUp': 1024,
        'flowDown': 600 * 1024 * 1024,
      });
      expect(anon.hasIdentity, isFalse);
      expect(anon.isBypassRisk(500 * 1024 * 1024), isTrue);
      expect(anon.isBypassRisk(700 * 1024 * 1024), isFalse);
      final voucher = OnlineClient.fromJson({
        'mac': 'aa:bb:cc:dd:ee:02',
        'voucherCode': 'AB12CD34',
        'flowUpDownload': 1,
        'flowUp': 100,
        'flowDown': 200,
      });
      expect(voucher.identity, 'AB12CD34');
      expect(voucher.totalBytes, 300);
      expect(voucher.isBypassRisk(1), isFalse);
      final combined = OnlineClient.fromJson({
        'mac': 'x',
        'flowUpDown': 900,
        'flowUp': 100,
        'flowDown': 100,
      });
      expect(combined.totalBytes, 900);
    });
  });

  group('RuijieApi', () {
    test('authenticate sends appid/secret to token endpoint', () async {
      late http.Request captured;
      final api = RuijieApi(
        client: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({'code': 0, 'accessToken': 'tok-123'}),
            200,
          );
        }),
      );
      api.configure(
        mode: RuijieApi.modeAppId,
        appId: 'my-id',
        secret: 'my-secret',
      );
      final token = await api.authenticate();
      expect(token, 'tok-123');
      expect(api.accessToken, 'tok-123');
      expect(captured.method, 'POST');
      expect(captured.url.path, '/service/api/oauth20/client/access_token');
      expect(captured.url.queryParameters['token'], RuijieApi.fixedLoginToken);
      expect(jsonDecode(captured.body), {
        'appid': 'my-id',
        'secret': 'my-secret',
      });
    });

    test('base url normalization', () {
      expect(
        normalizeBaseUrl('cloud-us.ruijienetworks.com/'),
        'https://cloud-us.ruijienetworks.com',
      );
      expect(
        normalizeBaseUrl('http://localhost:8080/abc?x=1'),
        'http://localhost:8080',
      );
      expect(normalizeBaseUrl(''), RuijieApi.defaultBase);
    });

    test('group tree + packages + voucher create use access_token', () async {
      final calls = <String>[];
      final api = RuijieApi(
        client: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}?${req.url.query}');
          if (req.url.path.endsWith('/group/single/tree')) {
            return http.Response(
              jsonEncode({
                'code': 0,
                'groups': [
                  {'groupId': 10, 'name': 'HQ', 'type': 'ROOT'},
                  {'groupId': 11, 'name': 'Cafe', 'type': 'BUILDING'},
                ],
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/intl/usergroup/list/11')) {
            return http.Response(
              jsonEncode({
                'code': 0,
                'data': {
                  'list': [
                    {
                      'id': 55,
                      'name': '1 Day',
                      'authProfileId': 'prof-1',
                      'timePeriod': 1440,
                      'price': 500,
                    },
                  ],
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/open/auth/voucher/create/11')) {
            return http.Response(
              jsonEncode({
                'code': 0,
                'voucherData': {
                  'list': [
                    {'voucherCode': 'AB12CD34', 'expiryTime': 1700000000000},
                    {'voucherCode': 'EF56GH78'},
                  ],
                },
              }),
              200,
            );
          }
          return http.Response('{"code":0}', 200);
        }),
      );
      api.configure(
        mode: RuijieApi.modeAppId,
        appId: 'a',
        secret: 'b',
        token: 'cached-token',
        baseUrl: 'https://cloud-us.ruijienetworks.com',
      );
      final sites = await api.getGroupTree();
      expect(sites.length, 2);
      expect(sites[1].id, 11);
      final packages = await api.getUserGroups(11);
      expect(packages.single.id, 55);
      final created = await api.createVouchers(11, {
        'quantity': 2,
        'profile': 'prof-1',
        'userGroupId': 55,
        'createCodeType': '3',
        'codeSize': 8,
      });
      expect(created.map((e) => e['voucherCode']).toList(), [
        'AB12CD34',
        'EF56GH78',
      ]);
      expect(calls, isNotEmpty);
      for (final c in calls) {
        expect(c, contains('access_token=cached-token'));
      }
      expect(calls[0], contains("depth=BUILDING"));
      expect(calls[1], contains('pageIndex=1'));
    });

    test('voucher list pagination and status parsing', () async {
      var pageCalls = 0;
      final api = RuijieApi(
        client: MockClient((req) async {
          pageCalls++;
          expect(req.url.queryParameters['access_token'], 'tok');
          return http.Response(
            jsonEncode({
              'code': 0,
              'voucherData': {
                'count': 3,
                'list': [
                  {
                    'voucherCode': 'AAA111',
                    'status': '1',
                    'packageName': '1 Day',
                    'packagePrice': 500,
                    'timePeriod': 1440,
                  },
                  {
                    'voucherCode': 'BBB222',
                    'status': '2',
                    'packageName': '1 Day',
                  },
                ],
              },
            }),
            200,
          );
        }),
      );
      api.configure(mode: RuijieApi.modeToken, token: 'tok');
      final page = await api.getVoucherPage(11, start: 0, pageSize: 200);
      expect(page.count, 3);
      expect(page.list.length, 2);
      expect(page.list[0].status, 'unused');
      expect(page.list[1].status, 'inuse');
      expect(pageCalls, 1);
      final all = await api.getAllVouchers(11, maxPages: 3);
      expect(all.count, 3);
      expect(pageCalls, 3);
    });

    test('token refresh on code 4 in appid mode', () async {
      var authCalls = 0;
      var infoCalls = 0;
      final api = RuijieApi(
        client: MockClient((req) async {
          if (req.url.path.endsWith('/oauth20/client/access_token')) {
            authCalls++;
            return http.Response(
              jsonEncode({'code': 0, 'accessToken': 'fresh-token'}),
              200,
            );
          }
          if (req.url.path.endsWith('/org/account/info')) {
            infoCalls++;
            final token = req.url.queryParameters['access_token'];
            if (token == 'old-token') {
              return http.Response(
                jsonEncode({'code': 4, 'msg': 'Login timeout'}),
                200,
              );
            }
            if (token == 'fresh-token') {
              return http.Response(
                jsonEncode({
                  'code': 0,
                  'data': {'name': 'Space RJ Cafe'},
                }),
                200,
              );
            }
          }
          return http.Response('{"code":5}', 200);
        }),
      );
      api.configure(
        mode: RuijieApi.modeAppId,
        appId: 'a',
        secret: 'b',
        token: 'old-token',
      );
      final info = await api.getAccountInfo();
      expect(authCalls, 1);
      expect(infoCalls, 2);
      expect(info['name'], 'Space RJ Cafe');
      expect(api.accessToken, 'fresh-token');
    });

    test('token mode without auto reauth throws auth error', () async {
      final api = RuijieApi(
        client: MockClient(
          (req) async => http.Response('{"code":4,"msg":"Login timeout"}', 200),
        ),
      );
      api.configure(mode: RuijieApi.modeToken, token: 'expired');
      expect(
        () => api.getAccountInfo(),
        throwsA(isA<RuijieException>().having((e) => e.code, 'code', 4)),
      );
    });

    test('online users primary endpoint', () async {
      late http.Request captured;
      final api = RuijieApi(
        client: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode({
              'code': 0,
              'totalCount': 2,
              'list': [
                {
                  'mac': 'aa:bb:cc:dd:ee:01',
                  'ip': '10.0.0.5',
                  'flowUp': 100,
                  'flowDown': 700 * 1024 * 1024,
                  'connectType': 'wireless',
                },
                {
                  'mac': 'aa:bb:cc:dd:ee:02',
                  'ip': '10.0.0.6',
                  'userName': 'voucher-user',
                  'flowUp': 10,
                  'flowDown': 20,
                },
              ],
            }),
            200,
          );
        }),
      );
      api.configure(mode: RuijieApi.modeToken, token: 'tok');
      final users = await api.getOnlineUsers(11);
      expect(users.length, 2);
      expect(users[0].isBypassRisk(500 * 1024 * 1024), isTrue);
      expect(users[1].isBypassRisk(1), isFalse);
      expect(captured.url.path, '/service/api/open/v1/dev/user/current-user');
      expect(captured.url.queryParameters, containsPair('group_id', '11'));
      expect(captured.url.queryParameters, containsPair('page_size', '100'));
      expect(captured.url.queryParameters, containsPair('access_token', 'tok'));
    });

    test('online users falls back to legacy endpoint', () async {
      final api = RuijieApi(
        client: MockClient((req) async {
          if (req.url.path.contains('current-user')) {
            return http.Response('{"code":5,"msg":"Unauthorized"}', 200);
          }
          expect(req.url.path, '/logbizagent/logbiz/api/sta/sta_users');
          expect(req.method, 'POST');
          expect(jsonDecode(req.body), {
            'groupId': 11,
            'pageIndex': 0,
            'pageSize': 200,
            'staType': 'currentUser',
          });
          return http.Response(
            jsonEncode({
              'code': 0,
              'list': [
                {'mac': 'aa:bb:cc:dd:ee:01', 'ip': '10.0.0.5', 'flowDown': 100},
              ],
            }),
            200,
          );
        }),
      );
      api.configure(mode: RuijieApi.modeToken, token: 'tok');
      final users = await api.getOnlineUsers(11);
      expect(users.single.mac, 'aa:bb:cc:dd:ee:01');
    });
  });

  group('Email login & portal SSO', () {
    const modulusHex =
        'A8DE52F7FF1064AB858500A5994945862C60891642EE6D70F73C6E4595AA7940'
        '16B2655569AF803E7377D49EBE2EEA34897DFB536F36515CAA250682C7AF08D3';

    test('email validation helper', () {
      expect(isValidEmail('owner@example.com'), isTrue);
      expect(isValidEmail('  a.b+tag@sub.example.co '), isTrue);
      expect(isValidEmail(''), isFalse);
      expect(isValidEmail('plainaddress'), isFalse);
      expect(isValidEmail('user@'), isFalse);
      expect(isValidEmail('@example.com'), isFalse);
      expect(isValidEmail('a b@example.com'), isFalse);
      expect(isValidEmail('user@example'), isFalse);
      expect(isValidEmail('user@@example.com'), isFalse);
      expect(isValidEmail('user@example..com'), isFalse);
    });

    test('email mode signs in through portal SSO (no OpenAPI token)', () async {
      final requests = <http.Request>[];
      final api = RuijieApi(
        client: MockClient((req) async {
          requests.add(req);
          final sso = _handleSso(req);
          if (sso != null) return sso;
          return http.Response('not found', 404);
        }),
      );
      api.configure(
        mode: RuijieApi.modeEmail,
        email: 'owner@example.com',
        password: 'secret',
      );
      expect(api.canAutoReauth, isTrue);
      final cookie = await api.authenticate();
      expect(cookie, 'SESSION=fresh');
      expect(api.portalCookies, 'SESSION=fresh');
      expect(api.hasPortalSession, isTrue);
      expect(api.accessToken, isNull);
      expect(requests.map((r) => '${r.method} ${r.url.path}').toList(), [
        'GET /sso/login',
        'POST /sso/validate/password',
        'POST /sso/login',
      ]);
      expect(
        requests.first.url.queryParameters['service'],
        'https://cloud-as.ruijienetworks.com/webproxy/private/login',
      );
    });

    test('portal email mode reads account, sites, packages and creates vouchers', () async {
      final envelopes = <Map<String, dynamic>>[];
      late http.Request accountRequest;
      late http.Request createRequest;
      final api = RuijieApi(
        client: MockClient((req) async {
          expect(req.method, 'POST');
          expect(req.url.path, '/webproxy/common/api');
          expect(_requestHeader(req, 'cookie'), 'SESSION=pre');
          final envelope = jsonDecode(req.body) as Map<String, dynamic>;
          envelopes.add(envelope);
          final apiPath = envelope['api'] as String;
          if (apiPath == '/org/account/info') {
            accountRequest = req;
            return http.Response(
              jsonEncode({
                'code': 0,
                'account': 'owner@example.com',
                'userName': 'Owner',
              }),
              200,
            );
          }
          if (apiPath == '/org/tenant/info') {
            return http.Response(
              jsonEncode({
                'code': 0,
                'tenantId': 123,
                'tenantName': 'Space RJ',
                'aliasName': 'Space RJ',
              }),
              200,
            );
          }
          if (apiPath == '/group/all/tree?1=1&group_id=0') {
            return http.Response(
              jsonEncode({
                'code': 0,
                'groups': {
                  'groupId': 1,
                  'name': 'Root',
                  'type': 'ROOT',
                  'subGroups': [
                    {'groupId': 11, 'name': 'Cafe', 'type': 'BUILDING'},
                  ],
                },
              }),
              200,
            );
          }
          if (apiPath ==
              '/network/cooperate/share/imported-project/list?pageNum=1&pageSize=100') {
            return http.Response(
              jsonEncode({
                'code': 0,
                'sharedGroupList': [
                  {'groupId': 22, 'groupName': 'Shared Site', 'tenantId': 456},
                ],
              }),
              200,
            );
          }
          if (apiPath == '/intl/usergroup/list/11') {
            return http.Response(
              jsonEncode({
                'code': 0,
                'data': [
                  {
                    'id': 55,
                    'userGroupName': '1 Day',
                    'authProfileId': 'prof-1',
                    'timePeriod': 1440,
                    'price': 500,
                  },
                ],
              }),
              200,
            );
          }
          if (apiPath ==
              '/intlSamVoucher/create/Space%20RJ/owner@example.com/11') {
            createRequest = req;
            return http.Response(
              jsonEncode({
                'code': 0,
                'voucherData': {
                  'code': 0,
                  'list': [
                    {'voucherCode': 'AB12CD34', 'expiryTime': 1700000000000},
                  ],
                },
              }),
              200,
            );
          }
          return http.Response('{"code":5,"msg":"unexpected"}', 200);
        }),
      );
      api.configure(
        mode: RuijieApi.modeEmail,
        email: 'owner@example.com',
        password: 'secret',
        portalCookies: 'SESSION=pre',
      );

      final info = await api.getAccountInfo();
      expect(info['account'], 'owner@example.com');
      expect(info['tenantName'], 'Space RJ');
      expect(info['tenantId'], '123');

      final accountEnvelope = envelopes.first;
      expect(accountEnvelope['api'], '/org/account/info');
      expect(accountEnvelope['method'], 'GET');
      expect(accountEnvelope['module'], 'default');
      expect(accountEnvelope['querys'], {'lang': 'en', 'cloudType': 'smb'});
      expect(accountEnvelope['authParams'], {
        'api': '/org/account/info',
        'method': 'GET',
      });
      expect(
        (accountEnvelope['authParams'] as Map).containsKey('module'),
        isFalse,
      );
      expect(
        accountRequest.url.toString(),
        contains('/webproxy/common/api?/org/account/info'),
      );
      expect(_requestHeader(accountRequest, 'user-agent'), isNotEmpty);

      final sites = await api.getGroupTree();
      expect(sites.map((g) => g.id).toList(), [1, 11, 22]);
      expect(sites.last.name, 'Shared Site');
      expect(sites.last.description, 'Shared project');
      final treeEnvelope = envelopes.firstWhere(
        (e) => e['api'] == '/group/all/tree?1=1&group_id=0',
      );
      expect(treeEnvelope['querys'], {'lang': 'en', 'cloudType': 'smb'});

      final packages = await api.getUserGroups(11);
      expect(packages.single.id, 55);
      expect(packages.single.name, '1 Day');
      expect(packages.single.authProfileId, 'prof-1');
      final pkgEnvelope = envelopes.firstWhere(
        (e) => e['api'] == '/intl/usergroup/list/11',
      );
      expect(pkgEnvelope['querys'], {
        'pageIndex': 1,
        'pageSize': 100,
        'group_id': 11,
        'lang': 'en',
        'cloudType': 'smb',
      });

      final created = await api.createVouchers(11, {
        'quantity': 2,
        'profile': 'prof-1',
        'userGroupId': 55,
        'createCodeType': '3',
        'codeSize': 8,
        'packageName': 'ignored by portal endpoint',
      });
      expect(created.map((e) => e['voucherCode']).toList(), ['AB12CD34']);
      expect(
        createRequest.url.toString(),
        contains(
          '/webproxy/common/api?/intlSamVoucher/create/Space%2520RJ/owner@example.com/11',
        ),
      );
      final createEnvelope = envelopes.last;
      expect(
        createEnvelope['api'],
        '/intlSamVoucher/create/Space%20RJ/owner@example.com/11',
      );
      expect(createEnvelope['method'], 'POST');
      expect(createEnvelope['params'], {
        'quantity': 2,
        'profile': 'prof-1',
        'userGroupId': 55,
        'createCodeType': '3',
        'codeSize': 8,
      });
    });

    test('portal email mode lists vouchers and online users', () async {
      final userPages = <int>[];
      final api = RuijieApi(
        client: MockClient((req) async {
          expect(req.url.path, '/webproxy/common/api');
          final envelope = jsonDecode(req.body) as Map<String, dynamic>;
          final apiPath = envelope['api'] as String;
          final querys = envelope['querys'] as Map<String, dynamic>;
          if (apiPath == '/org/account/info') {
            return http.Response(
              jsonEncode({'code': 0, 'account': 'owner@example.com'}),
              200,
            );
          }
          if (apiPath == '/org/tenant/info') {
            return http.Response(
              jsonEncode({
                'code': 0,
                'tenantId': 123,
                'tenantName': 'Space RJ',
              }),
              200,
            );
          }
          if (apiPath == '/intlSamVoucher/getList/Space%20RJ/11') {
            expect(querys['tenantId'], '123');
            expect(querys['ishttps'], isFalse);
            expect(querys['start'], 0);
            expect(querys['pageSize'], 200);
            expect(querys['lang'], 'en');
            expect(querys['cloudType'], 'smb');
            return http.Response(
              jsonEncode({
                'code': 0,
                'voucherData': {
                  'count': 2,
                  'list': [
                    {
                      'voucherCode': 'AAA111',
                      'status': '1',
                      'packageName': '1 Day',
                      'packagePrice': 500,
                      'timePeriod': 1440,
                    },
                    {'voucherCode': 'BBB222', 'status': '2'},
                  ],
                },
              }),
              200,
            );
          }
          if (apiPath == '/network/current/user/global/page') {
            expect(envelope['module'], 'logbiz');
            expect(querys['group_id'], 11);
            expect(querys['lang'], 'en');
            expect(querys['cloudType'], 'smb');
            final page = querys['page_index'] as int;
            userPages.add(page);
            final count = page == 1 ? 100 : 1;
            final start = page == 1 ? 1 : 101;
            final list = [
              for (var i = 0; i < count; i++)
                {
                  'mac':
                      'aa:bb:cc:dd:ee:${(start + i).toRadixString(16).padLeft(2, '0')}',
                  'ip': '10.0.0.${(start + i) % 250}',
                },
            ];
            return http.Response(
              jsonEncode({
                'code': 0,
                'totalCount': 101,
                'currentCount': 5,
                'list': list,
              }),
              200,
            );
          }
          return http.Response('{"code":5,"msg":"unexpected"}', 200);
        }),
      );
      api.configure(
        mode: RuijieApi.modeEmail,
        email: 'owner@example.com',
        password: 'secret',
        portalCookies: 'SESSION=pre',
      );

      final page = await api.getVoucherPage(11);
      expect(page.count, 2);
      expect(page.list.map((v) => v.code).toList(), ['AAA111', 'BBB222']);
      expect(page.list.map((v) => v.status).toList(), ['unused', 'inuse']);

      final users = await api.getOnlineUsers(11);
      expect(users.length, 101);
      expect(userPages, [1, 2]);
    });

    test(
      'portal email mode silently re-authenticates on expired session',
      () async {
        var ssoLogins = 0;
        var accountCalls = 0;
        final cookiesSeen = <String>[];
        final api = RuijieApi(
          client: MockClient((req) async {
            if (req.url.path == '/sso/login' && req.method == 'POST') {
              ssoLogins++;
            }
            final sso = _handleSso(req, session: 'SESSION=fresh');
            if (sso != null) return sso;
            expect(req.url.path, '/webproxy/common/api');
            final cookie = _requestHeader(req, 'cookie');
            cookiesSeen.add(cookie);
            final envelope = jsonDecode(req.body) as Map<String, dynamic>;
            if (envelope['api'] == '/org/account/info') {
              accountCalls++;
              if (cookie == 'SESSION=old') {
                return http.Response(
                  jsonEncode({'code': 3, 'msg': 'not login'}),
                  200,
                );
              }
              return http.Response(
                jsonEncode({'code': 0, 'account': 'owner@example.com'}),
                200,
              );
            }
            if (envelope['api'] == '/org/tenant/info') {
              return http.Response(
                jsonEncode({
                  'code': 0,
                  'tenantId': 123,
                  'tenantName': 'Space RJ',
                }),
                200,
              );
            }
            return http.Response('{"code":5,"msg":"unexpected"}', 200);
          }),
        );
        api.configure(
          mode: RuijieApi.modeEmail,
          email: 'owner@example.com',
          password: 'secret',
          portalCookies: 'SESSION=old',
        );
        final info = await api.getAccountInfo();
        expect(info['account'], 'owner@example.com');
        expect(ssoLogins, 1);
        expect(accountCalls, 2);
        expect(api.portalCookies, 'SESSION=fresh');
        expect(cookiesSeen.take(2).toList(), ['SESSION=old', 'SESSION=fresh']);
      },
    );

    test(
      'portal email mode clears cookies when re-authentication fails',
      () async {
        final api = RuijieApi(
          client: MockClient((req) async {
            if (req.url.path == '/sso/login' && req.method == 'GET') {
              return http.Response(
                '<input type="hidden" name="lt" value="LT-1">'
                '<input type="hidden" name="execution" value="e1">',
                200,
              );
            }
            if (req.url.path == '/sso/validate/password') {
              return http.Response(
                jsonEncode({
                  'code': 17,
                  'msg': 'Incorrect username or password.',
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode({'code': 3, 'msg': 'not login'}),
              200,
            );
          }),
        );
        api.configure(
          mode: RuijieApi.modeEmail,
          email: 'owner@example.com',
          password: 'wrong',
          portalCookies: 'SESSION=old',
        );
        await expectLater(
          api.getAccountInfo(),
          throwsA(
            isA<PortalException>().having(
              (e) => e.message,
              'message',
              contains('Incorrect username or password'),
            ),
          ),
        );
        expect(api.portalCookies, isEmpty);
        expect(api.hasPortalSession, isFalse);
      },
    );

    test('password RSA encryption is PKCS#1 padded for the web key', () {
      final rsaModulus = BigInt.parse(modulusHex, radix: 16);
      const password = 'MySecret123!';
      final first = PortalSsoClient.encryptPassword(password);
      final second = PortalSsoClient.encryptPassword(password);
      // Randomized padding means two encryptions of the same password differ.
      expect(first, isNot(second));
      final bytes = base64Decode(first);
      expect(bytes.length, 64);
      final cipherInt = BigInt.parse(
        bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
        radix: 16,
      );
      expect(cipherInt, greaterThan(BigInt.zero));
      expect(cipherInt < rsaModulus, isTrue);
      // A different password yields a different 512-bit block as well.
      final other = PortalSsoClient.encryptPassword('AnotherPass1!');
      expect(other, isNot(first));
      expect(base64Decode(other).length, 64);
      // The 512-bit key holds at most 53 bytes of message + PKCS#1 padding.
      expect(
        () => PortalSsoClient.encryptPassword('x' * 54),
        throwsA(isA<PortalException>()),
      );
    });

    test('portal SSO signs in and returns SESSION cookie', () async {
      final requests = <http.Request>[];
      final client = MockClient((req) async {
        requests.add(req);
        if (req.method == 'GET' && req.url.path == '/sso/login') {
          expect(
            req.url.queryParameters['service'],
            'https://cloud-as.ruijienetworks.com/webproxy/private/login',
          );
          return http.Response(
            '<form action="/sso/login" method="post">'
            '<input type="hidden" name="lt" value="LT-123">'
            '<input name="execution" value="e1s1">'
            '<input type="hidden" name="sign" value="sign-abc">'
            '</form>',
            200,
            headers: {'set-cookie': 'JSESSIONID=js1; Path=/sso; HttpOnly'},
          );
        }
        if (req.method == 'POST' && req.url.path == '/sso/validate/password') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['account'], 'owner@example.com');
          expect(body['password'], isA<String>());
          expect((body['password'] as String).length, greaterThan(20));
          return http.Response(
            jsonEncode({'code': 0, 'area': 'cloud-area', 'isOpen2FA': false}),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/sso/login') {
          final params = Uri.splitQueryString(req.body);
          expect(params['username'], 'owner@example.com');
          expect(params['lt'], 'LT-123');
          expect(params['execution'], 'e1s1');
          expect(params['sign'], 'sign-abc');
          expect(params['_eventId'], 'submit');
          expect(params['submit'], 'Sign In');
          expect(params['selectedCloud'], 'cloud-area');
          expect(params['password'], isNotEmpty);
          final cookie = req.headers.entries
              .firstWhere(
                (e) => e.key.toLowerCase() == 'cookie',
                orElse: () => const MapEntry('', ''),
              )
              .value;
          expect(cookie, contains('JSESSIONID=js1'));
          return http.Response(
            '',
            302,
            headers: {
              'location': '/webproxy/sso/back?ticket=ST-1',
              'set-cookie': 'SESSION=sess-abc; Path=/webproxy; HttpOnly',
            },
          );
        }
        return http.Response('not found', 404);
      });

      final cookie = await PortalSsoClient.signIn(
        baseUrl: 'https://cloud-as.ruijienetworks.com',
        email: 'owner@example.com',
        password: 'secret',
        client: client,
      );
      expect(cookie, 'SESSION=sess-abc');
      expect(requests.map((r) => '${r.method} ${r.url.path}').toList(), [
        'GET /sso/login',
        'POST /sso/validate/password',
        'POST /sso/login',
      ]);
    });

    test(
      'portal SSO follows the service redirect before returning cookies',
      () async {
        final requests = <http.Request>[];
        final client = MockClient((req) async {
          requests.add(req);
          if (req.method == 'GET' && req.url.path == '/sso/login') {
            return http.Response(
              '<input type="hidden" name="lt" value="LT-1">'
              '<input type="hidden" name="execution" value="e1">',
              200,
              headers: {'set-cookie': 'JSESSIONID=js1; Path=/sso; HttpOnly'},
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/sso/validate/password') {
            return http.Response(
              jsonEncode({'code': 0, 'area': 'AS', 'isOpen2FA': false}),
              200,
            );
          }
          if (req.method == 'POST' && req.url.path == '/sso/login') {
            return http.Response(
              '',
              302,
              headers: {'location': '/webproxy/private/login?ticket=ST-1'},
            );
          }
          if (req.method == 'GET' &&
              req.url.path == '/webproxy/private/login') {
            expect(req.url.queryParameters['ticket'], 'ST-1');
            return http.Response(
              '',
              302,
              headers: {
                'location': '/macc5/adminIntl/',
                'set-cookie': 'SESSION=sess-redirect; Path=/webproxy; HttpOnly',
              },
            );
          }
          return http.Response('not found', 404);
        });

        final cookie = await PortalSsoClient.signIn(
          baseUrl: 'https://cloud-as.ruijienetworks.com',
          email: 'owner@example.com',
          password: 'secret',
          client: client,
        );
        expect(cookie, 'SESSION=sess-redirect');
        expect(requests.map((r) => '${r.method} ${r.url.path}').toList(), [
          'GET /sso/login',
          'POST /sso/validate/password',
          'POST /sso/login',
          'GET /webproxy/private/login',
        ]);
      },
    );

    test('portal SSO maps invalid credentials and 2FA', () async {
      Future<MockClient> clientFor(Map<String, dynamic> validateJson) async {
        return MockClient((req) async {
          if (req.method == 'GET' && req.url.path == '/sso/login') {
            return http.Response(
              '<input type="hidden" name="lt" value="LT-1">'
              '<input type="hidden" name="execution" value="e1">',
              200,
            );
          }
          if (req.url.path == '/sso/validate/password') {
            return http.Response(jsonEncode(validateJson), 200);
          }
          return http.Response('', 200);
        });
      }

      await expectLater(
        PortalSsoClient.signIn(
          baseUrl: 'https://cloud-as.ruijienetworks.com',
          email: 'owner@example.com',
          password: 'wrong',
          client: await clientFor({
            'code': 17,
            'msg':
                'Incorrect username or password. You can try 4 more time(s).',
          }),
        ),
        throwsA(
          isA<PortalException>().having(
            (e) => e.message,
            'message',
            contains('Incorrect username or password'),
          ),
        ),
      );

      await expectLater(
        PortalSsoClient.signIn(
          baseUrl: 'https://cloud-as.ruijienetworks.com',
          email: 'owner@example.com',
          password: 'secret',
          client: await clientFor({
            'code': 0,
            'area': 'cloud-area',
            'isOpen2FA': true,
          }),
        ),
        throwsA(isA<PortalTwoFactorException>()),
      );
    });
  });

  group('PortalEnvelopes', () {
    test('block envelope', () {
      final map = PortalEnvelopes.block(42, 'AA:BB:CC:DD:EE:FF');
      expect(map['api'], '/enet/conf/group/42/mac_filter');
      expect(map['method'], 'POST');
      expect((map['authParams'] as Map)['method'], 'POST');
      expect(map['module'], 'default');
      expect(map['params'], {
        'type': 'deny',
        'macList': [
          {'mac': 'aa:bb:cc:dd:ee:ff'},
        ],
      });
      expect(map['querys'], {'lang': 'en', 'cloudType': 'smb'});
    });

    test('unblock envelope', () {
      final map = PortalEnvelopes.unblock(42, 'AA:BB:CC:DD:EE:FF');
      expect(map['api'], '/enet/conf/group/42/mac_filter');
      expect(map['method'], 'DELETE');
      expect((map['authParams'] as Map)['method'], 'DELETE');
      expect(map.containsKey('params'), isFalse);
      expect(map['querys'], {
        'group_id': '42',
        'mac': 'aabb.ccdd.eeff',
        'type': 'global',
        'lang': 'en',
        'cloudType': 'smb',
      });
    });

    test('post result flags', () {
      expect(
        const PortalPostResult(http: 401, body: '', error: '').sessionDead,
        isTrue,
      );
      expect(
        const PortalPostResult(
          http: 403,
          body: 'not login.',
          error: '',
        ).sessionDead,
        isTrue,
      );
      expect(
        const PortalPostResult(
          http: 200,
          body: '{"code":0}',
          error: '',
        ).sessionDead,
        isFalse,
      );
      expect(
        const PortalPostResult(
          http: 200,
          body: '{"code":0}',
          error: '',
        ).json?['code'],
        0,
      );
    });
  });

  group('Voucher PDF', () {
    test('builds multi-page A4 PDF', () async {
      final vouchers = List.generate(
        10,
        (i) => Voucher(
          code: 'AB12CD${i.toString().padLeft(2, '0')}',
          packageName: '1 Day 1GB',
          price: 500,
          timePeriodMinutes: 1440,
        ),
      );
      final bytes = await buildVoucherPdf(
        vouchers: vouchers,
        siteName: 'Space RJ Cafe',
        packageName: '1 Day 1GB',
      );
      expect(bytes, isA<Uint8List>());
      expect(bytes.length, greaterThan(2000));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      final text = latin1.decode(bytes);
      // 10 vouchers at 8 per page => 2 pages
      final pageMatches = RegExp(r'/Type\s*/Page\b').allMatches(text).length;
      expect(pageMatches, 2);
    });

    test('sanitizes non-Latin names without throwing', () async {
      final bytes = await buildVoucherPdf(
        vouchers: const [
          Voucher(
            code: 'ABC12345',
            packageName: 'မြန်မာ 1GB',
            price: 0,
            timePeriodMinutes: 60,
          ),
        ],
        options: const VoucherPdfOptions(
          header: 'မြန်မာ ဗောက်ချာ',
          footer: 'ကျေးဇူးတင်ပါသည်',
        ),
        siteName: 'ဆိုဒ် A',
        packageName: 'မြန်မာ 1GB',
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });
  });
}
