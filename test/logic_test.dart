import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:space_rj_voucher_manager/api/ruijie_api.dart';
import 'package:space_rj_voucher_manager/models/models.dart';
import 'package:space_rj_voucher_manager/services/portal_envelopes.dart';
import 'package:space_rj_voucher_manager/services/voucher_pdf.dart';
import 'package:space_rj_voucher_manager/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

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
