import '../utils/formatters.dart';

/// A site / network group returned by Ruijie Cloud (`group/single/tree`).
class SiteGroup {
  final int id;
  final String name;
  final String type;
  final String description;
  final int parentId;
  final int depth;

  const SiteGroup({
    required this.id,
    required this.name,
    this.type = '',
    this.description = '',
    this.parentId = 0,
    this.depth = 0,
  });

  bool get isRootLike =>
      type.toUpperCase() == 'ROOT' || type.toUpperCase() == 'LOCATION';

  @override
  String toString() => '$name (#$id)';
}

/// Flatten the nested `group/single/tree` response into a selectable list.
List<SiteGroup> parseGroupTree(Map<String, dynamic> json) {
  final result = <SiteGroup>[];
  final seen = <int>{};

  void visit(dynamic node, int parentId, int depth) {
    if (node == null || depth > 10) return;
    if (node is List) {
      for (final n in node) {
        visit(n, parentId, depth);
      }
      return;
    }
    if (node is! Map) return;
    final map = asMap(node);
    final id = asInt(
      map['groupId'] ?? map['id'] ?? map['group_id'] ?? map['gid'],
    );
    final name = firstString(map, [
      'name',
      'groupName',
      'aliasName',
      'group_name',
    ]);
    final type = asString(map['type'] ?? map['groupType']);
    final desc = asString(map['description']);
    final childParent = id > 0 ? id : parentId;

    if (id > 0 && !seen.contains(id)) {
      seen.add(id);
      if (name.isNotEmpty) {
        result.add(
          SiteGroup(
            id: id,
            name: name,
            type: type,
            description: desc,
            parentId: parentId,
            depth: depth,
          ),
        );
      }
    }

    final subs =
        map['subGroups'] ??
        map['subgroups'] ??
        map['children'] ??
        map['childGroups'] ??
        map['groups'];
    if (subs != null) visit(subs, childParent, depth + 1);
  }

  visit(json['groups'] ?? json['group'], 0, 0);
  if (result.isEmpty) {
    final data = json['data'];
    if (data != null) visit(data, 0, 0);
  }
  if (result.isEmpty) visit(json, 0, 0);
  return result;
}

/// Voucher package (user group + auth profile) from `intl/usergroup/list`.
class VoucherPackage {
  final int id;
  final String name;
  final String authProfileId;
  final int timePeriodMinutes;
  final double quota;
  final int downloadRateKbps;
  final int uploadRateKbps;
  final double price;
  final int noOfDevice;
  final String packageType;

  const VoucherPackage({
    required this.id,
    required this.name,
    required this.authProfileId,
    this.timePeriodMinutes = 0,
    this.quota = 0,
    this.downloadRateKbps = 0,
    this.uploadRateKbps = 0,
    this.price = 0,
    this.noOfDevice = 1,
    this.packageType = '',
  });

  String get validityLabel => formatValidityEn(timePeriodMinutes);

  String get speedLabel {
    if (downloadRateKbps <= 0 && uploadRateKbps <= 0) return '';
    String speed(int kbps) {
      if (kbps <= 0) return '—';
      if (kbps >= 1024) {
        final mbps = kbps / 1024;
        return '${mbps == mbps.roundToDouble() ? mbps.toStringAsFixed(0) : mbps.toStringAsFixed(1)} Mbps';
      }
      return '$kbps Kbps';
    }

    return '↓ ${speed(downloadRateKbps)} · ↑ ${speed(uploadRateKbps)}';
  }

  factory VoucherPackage.fromJson(Map<String, dynamic> j) {
    return VoucherPackage(
      id: asInt(j['id'] ?? j['userGroupId'] ?? j['groupId']),
      name: firstString(j, [
        'userGroupName',
        'name',
        'profileName',
        'packageName',
        'groupName',
      ]),
      authProfileId: firstString(j, [
        'authProfileId',
        'profile',
        'profileId',
        'authProfileUuid',
        'authProfile',
      ]),
      timePeriodMinutes: asInt(
        j['timePeriod'] ?? j['timePeriodMinutes'] ?? j['duration'],
      ),
      quota: asDouble(j['quota']),
      downloadRateKbps: asInt(
        j['downloadRateLimit'] ?? j['downRateLimit'] ?? j['downloadRate'],
      ),
      uploadRateKbps: asInt(
        j['uploadRateLimit'] ?? j['upRateLimit'] ?? j['uploadRate'],
      ),
      price: asDouble(j['price'] ?? j['packagePrice']),
      noOfDevice: asInt(
        j['noOfDevice'] ?? j['maxClients'] ?? j['deviceNum'],
        1,
      ),
      packageType: asString(j['packageType']),
    );
  }
}

String parseVoucherStatus(dynamic v) {
  final s = asString(v).toLowerCase();
  if (s == '1' ||
      s == 'unused' ||
      s == 'notused' ||
      s == 'not_used' ||
      s == 'remain' ||
      s == 'available') {
    return 'unused';
  }
  if (s == '2' ||
      s == 'inuse' ||
      s == 'in_use' ||
      s == 'used' ||
      s == 'active' ||
      s == 'online') {
    return 'inuse';
  }
  if (s == '3' || s == 'expired' || s == 'expire' || s == 'overdue') {
    return 'expired';
  }
  return 'unknown';
}

/// One voucher code with the metadata needed for lists and printing.
class Voucher {
  final String code;
  final String packageName;
  final double price;
  final int timePeriodMinutes;
  final String status; // unused | inuse | expired | unknown
  final int? createTimeMs;
  final int? expiryTimeMs;
  final int? usedTimeMinutes;
  final String comment;
  final String uuid;
  final bool local;

  const Voucher({
    required this.code,
    this.packageName = '',
    this.price = 0,
    this.timePeriodMinutes = 0,
    this.status = 'unused',
    this.createTimeMs,
    this.expiryTimeMs,
    this.usedTimeMinutes,
    this.comment = '',
    this.uuid = '',
    this.local = false,
  });

  /// Voucher returned right after `open/auth/voucher/create/{groupId}`.
  factory Voucher.fromCreateJson(Map<String, dynamic> j, VoucherPackage pkg) {
    final code = firstString(j, [
      'voucherCode',
      'codeNo',
      'code',
      'voucher',
      'name',
      'userName',
    ]);
    return Voucher(
      code: code,
      packageName: firstString(j, [
        'packageName',
        'userGroupName',
        'profileName',
      ]).ifEmpty(pkg.name),
      price: j.containsKey('packagePrice')
          ? asDouble(j['packagePrice'])
          : pkg.price,
      timePeriodMinutes: asInt(j['timePeriod'], pkg.timePeriodMinutes),
      status: j.containsKey('status')
          ? parseVoucherStatus(j['status'])
          : 'unused',
      createTimeMs: parseTimeMs(
        j['createTime'] ?? j['create_date'] ?? j['createDate'],
      ),
      expiryTimeMs: parseTimeMs(
        j['expiryTime'] ?? j['expireTime'] ?? j['expiry_time'],
      ),
      usedTimeMinutes: asIntOrNull(j['usedTime']),
      comment: asString(j['comment']),
      uuid: asString(j['uuid'] ?? j['id']),
      local: true,
    );
  }

  /// Voucher returned by `open/auth/voucher/getList/{groupId}`.
  factory Voucher.fromCloudJson(Map<String, dynamic> j) {
    return Voucher(
      code: firstString(j, [
        'voucherCode',
        'codeNo',
        'code',
        'voucher',
        'name',
      ]),
      packageName: firstString(j, [
        'packageName',
        'userGroupName',
        'profileName',
        'nameRef',
      ]),
      price: asDouble(j['packagePrice'] ?? j['price']),
      timePeriodMinutes: asInt(j['timePeriod']),
      status: parseVoucherStatus(j['status']),
      createTimeMs: parseTimeMs(j['createTime'] ?? j['create_date']),
      expiryTimeMs: parseTimeMs(
        j['expiryTime'] ?? j['expireTime'] ?? j['expiry_time'],
      ),
      usedTimeMinutes: asIntOrNull(j['usedTime']),
      comment: asString(j['comment']),
      uuid: asString(j['uuid'] ?? j['id']),
      local: false,
    );
  }

  factory Voucher.fromPrefsJson(Map<String, dynamic> j) {
    return Voucher(
      code: asString(j['code']),
      packageName: asString(j['packageName']),
      price: asDouble(j['price']),
      timePeriodMinutes: asInt(j['timePeriodMinutes']),
      status: asString(j['status']).ifEmpty('unused'),
      createTimeMs: asIntOrNull(j['createTimeMs']),
      expiryTimeMs: asIntOrNull(j['expiryTimeMs']),
      usedTimeMinutes: asIntOrNull(j['usedTimeMinutes']),
      comment: asString(j['comment']),
      uuid: asString(j['uuid']),
      local: j['local'] == true,
    );
  }

  Map<String, dynamic> toPrefsJson() => {
    'code': code,
    'packageName': packageName,
    'price': price,
    'timePeriodMinutes': timePeriodMinutes,
    'status': status,
    'createTimeMs': createTimeMs,
    'expiryTimeMs': expiryTimeMs,
    'usedTimeMinutes': usedTimeMinutes,
    'comment': comment,
    'uuid': uuid,
    'local': local,
  };
}

extension _StringIfEmpty on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

class VoucherPage {
  final int count;
  final List<Voucher> list;
  const VoucherPage(this.count, this.list);
}

/// A currently connected client from Ruijie Cloud (wired or wireless).
class OnlineClient {
  final String mac;
  final String ip;
  final String identity;
  final String userName;
  final double flowUp;
  final double flowDown;
  final double totalBytes;
  final int? onlineTimeMs;
  final int? activeSec;
  final String ssid;
  final String os;
  final String model;
  final String band;
  final int? rssi;
  final String connectType;
  final String manufacturer;
  final String staLabel;

  const OnlineClient({
    required this.mac,
    required this.ip,
    required this.identity,
    required this.userName,
    required this.flowUp,
    required this.flowDown,
    required this.totalBytes,
    this.onlineTimeMs,
    this.activeSec,
    this.ssid = '',
    this.os = '',
    this.model = '',
    this.band = '',
    this.rssi,
    this.connectType = '',
    this.manufacturer = '',
    this.staLabel = '',
  });

  /// True when the cloud reports some authenticated identity for the client.
  /// Ruijie documents `userName` as "authenticated user (if applicable)".
  bool get hasIdentity => identity.isNotEmpty;

  bool isBypassRisk(double thresholdBytes) =>
      !hasIdentity && totalBytes >= thresholdBytes;

  int? get onlineSeconds {
    if (activeSec != null && activeSec! > 0) return activeSec;
    if (onlineTimeMs != null && onlineTimeMs! > 0) {
      final diff = DateTime.now().millisecondsSinceEpoch - onlineTimeMs!;
      if (diff > 0) return (diff / 1000).round();
    }
    return null;
  }

  factory OnlineClient.fromJson(Map<String, dynamic> j) {
    final userName = firstString(j, ['userName', 'username', 'user_name']);
    var identity = '';
    for (final k in [
      'account',
      'userAccount',
      'voucherCode',
      'authAccount',
      'userName',
      'username',
    ]) {
      final v = asString(j[k]);
      if (v.isNotEmpty) {
        identity = v;
        break;
      }
    }
    final up = asDouble(j['flowUp'] ?? j['upFlow'] ?? j['flow_up']);
    final down = asDouble(j['flowDown'] ?? j['downFlow'] ?? j['flow_down']);
    final combined = asDouble(
      j['flowUpDown'] ?? j['flowTotal'] ?? j['totalFlow'],
    );
    var total = up + down;
    if (combined > total) total = combined;

    return OnlineClient(
      mac: firstString(j, [
        'mac',
        'userMac',
        'staMac',
        'macAddress',
        'clientMac',
      ]),
      ip: firstString(j, ['ip', 'userIp', 'staIp', 'clientIp', 'ipAddress']),
      identity: identity,
      userName: userName,
      flowUp: up,
      flowDown: down,
      totalBytes: total,
      onlineTimeMs: parseTimeMs(
        j['onlineTime'] ?? j['loginTime'] ?? j['connectTime'],
      ),
      activeSec: asIntOrNull(j['activeSec'] ?? j['onlineSec'] ?? j['duration']),
      ssid: firstString(j, ['ssid', 'ssidName', 'wifiName']),
      os: firstString(j, ['staOs', 'os', 'osType', 'staOsType']),
      model: firstString(j, [
        'staModel',
        'model',
        'deviceModel',
        'terminalType',
      ]),
      band: firstString(j, ['band', 'radioBand', 'frequency']),
      rssi: asIntOrNull(j['rssi'] ?? j['signal']),
      connectType: firstString(j, [
        'connectType',
        'connect_type',
        'accessType',
      ]),
      manufacturer: firstString(j, [
        'manufacturer',
        'manufacturerId',
        'vendor',
        'brand',
      ]),
      staLabel: firstString(j, [
        'staLabelName',
        'staLabel',
        'staCategory',
        'deviceType',
      ]),
    );
  }
}
