import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../models/platform_model.dart';

/// PS Desk Hub client (API v1, see uzaktankontrol/docs/api.md).
///
/// The Hub only listens on the Tailscale address, so plain HTTP is used; the
/// Android network security config allows cleartext for that address only.

const String kPsHubUrlKey = 'psdesk-hub-url';
const String kPsHubTokenKey = 'psdesk-hub-token';
const String kPsHubDefaultUrl = 'http://100.71.108.51:7100';

const Duration _kRequestTimeout = Duration(seconds: 8);
const Duration _kCommandTimeout = Duration(seconds: 20);
const Duration _kUploadTimeout = Duration(minutes: 5);

/// Error with a user-facing Turkish message.
class HubException implements Exception {
  final String message;
  final int? statusCode;
  HubException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

double? _toDouble(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

int? _toInt(dynamic v) {
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

String _toStr(dynamic v) => v == null ? '' : v.toString();

DateTime? _toDate(dynamic v) {
  if (v is! String || v.isEmpty) return null;
  return DateTime.tryParse(v)?.toLocal();
}

class HubStatus {
  final double? cpuPercent;
  final double? ramUsedGb;
  final double? ramTotalGb;
  final double? diskUsedPercent;
  final String diskLabel;
  final int? uptimeSec;
  final double? batteryPercent;
  final DateTime? updatedAt;

  HubStatus({
    this.cpuPercent,
    this.ramUsedGb,
    this.ramTotalGb,
    this.diskUsedPercent,
    this.diskLabel = '',
    this.uptimeSec,
    this.batteryPercent,
    this.updatedAt,
  });

  factory HubStatus.fromJson(Map<String, dynamic> json) => HubStatus(
        cpuPercent: _toDouble(json['cpu_percent']),
        ramUsedGb: _toDouble(json['ram_used_gb']),
        ramTotalGb: _toDouble(json['ram_total_gb']),
        diskUsedPercent: _toDouble(json['disk_used_percent']),
        diskLabel: _toStr(json['disk_label']),
        uptimeSec: _toInt(json['uptime_sec']),
        batteryPercent: _toDouble(json['battery_percent']),
        updatedAt: _toDate(json['updated_at']),
      );

  bool get isEmpty =>
      cpuPercent == null && ramUsedGb == null && diskUsedPercent == null;
}

class HubDevice {
  final String id;
  final String name;
  final String group;
  final String platform;
  final String os;
  final String hostname;
  final String rustdeskId;
  final String tailscaleIp;
  final String mac;
  final String state; // online | sleeping | offline
  final DateTime? lastSeen;
  final List<String> capabilities;
  final HubStatus? status;

  HubDevice({
    required this.id,
    required this.name,
    required this.group,
    required this.platform,
    required this.os,
    required this.hostname,
    required this.rustdeskId,
    required this.tailscaleIp,
    required this.mac,
    required this.state,
    required this.lastSeen,
    required this.capabilities,
    required this.status,
  });

  factory HubDevice.fromJson(Map<String, dynamic> json) {
    final caps = json['capabilities'];
    final status = json['status'];
    return HubDevice(
      id: _toStr(json['id']),
      name: _toStr(json['name']),
      group: _toStr(json['group']),
      platform: _toStr(json['platform']),
      os: _toStr(json['os']),
      hostname: _toStr(json['hostname']),
      // RustDesk peer ids have no spaces; tolerate a formatted id.
      rustdeskId: _toStr(json['rustdesk_id']).replaceAll(' ', ''),
      tailscaleIp: _toStr(json['tailscale_ip']),
      mac: _toStr(json['mac']),
      state: _toStr(json['state']),
      lastSeen: _toDate(json['last_seen']),
      capabilities: caps is List
          ? caps.map((e) => e.toString()).toList()
          : const <String>[],
      status: status is Map<String, dynamic> ? HubStatus.fromJson(status) : null,
    );
  }

  bool get isOnline => state == 'online';
  bool get isSleeping => state == 'sleeping';
  bool has(String capability) => capabilities.contains(capability);
  bool get canWake => mac.isNotEmpty && !isOnline;

  String get displayName {
    if (name.isNotEmpty) return name;
    if (hostname.isNotEmpty) return hostname;
    return id;
  }
}

class HubCommandResult {
  final bool ok;
  final dynamic result;
  final String error;
  HubCommandResult({required this.ok, this.result, this.error = ''});
}

/// Turkish relative time: "az önce", "5 dk önce", "2 sa önce", "3 gün önce".
String psRelativeTime(DateTime? t) {
  if (t == null) return 'bilinmiyor';
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return 'az önce';
  if (d.inMinutes < 60) return '${d.inMinutes} dk önce';
  if (d.inHours < 24) return '${d.inHours} sa önce';
  if (d.inDays < 30) return '${d.inDays} gün önce';
  final months = d.inDays ~/ 30;
  if (months < 12) return '$months ay önce';
  return '${d.inDays ~/ 365} yıl önce';
}

/// "3 gün 4 sa", "5 sa 12 dk", "12 dk".
String psDuration(int seconds) {
  final d = Duration(seconds: seconds);
  if (d.inDays > 0) return '${d.inDays} gün ${d.inHours % 24} sa';
  if (d.inHours > 0) return '${d.inHours} sa ${d.inMinutes % 60} dk';
  return '${d.inMinutes} dk';
}

/// Low level HTTP calls against one Hub.
class HubClient {
  final String baseUrl;
  final String token;

  HubClient({required String baseUrl, required this.token})
      : baseUrl = normalizeUrl(baseUrl);

  static String normalizeUrl(String url) {
    var u = url.trim();
    if (u.isEmpty) return '';
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      u = 'http://$u';
    }
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$baseUrl$path');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  Map<String, String> _headers({bool json = false}) {
    final h = <String, String>{'Accept': 'application/json'};
    if (token.isNotEmpty) h['Authorization'] = 'Bearer $token';
    if (json) h['Content-Type'] = 'application/json';
    return h;
  }

  static String _errorField(String body) {
    try {
      final j = jsonDecode(body);
      if (j is Map && j['error'] != null) return j['error'].toString();
    } catch (_) {}
    return '';
  }

  Future<http.Response> _run(
    Future<http.Response> Function(http.Client c) fn,
    Duration timeout,
  ) async {
    if (baseUrl.isEmpty) throw HubException('Hub adresi girilmemiş');
    final client = http.Client();
    try {
      return await fn(client).timeout(timeout);
    } on TimeoutException {
      throw HubException("Hub'a ulaşılamıyor (zaman aşımı)");
    } on HubException {
      rethrow;
    } on FormatException {
      throw HubException('Hub adresi geçersiz');
    } on ArgumentError {
      throw HubException('Hub adresi geçersiz');
    } catch (e) {
      debugPrint('PS Desk Hub request failed: $e');
      throw HubException("Hub'a ulaşılamıyor");
    } finally {
      client.close();
    }
  }

  /// Converts non-2xx responses into [HubException]s.
  static void _check(http.Response r) {
    if (r.statusCode >= 200 && r.statusCode < 300) return;
    final err = _errorField(r.body);
    switch (r.statusCode) {
      case 401:
      case 403:
        throw HubException('Anahtar geçersiz', statusCode: r.statusCode);
      case 404:
        throw HubException('Cihaz bulunamadı', statusCode: r.statusCode);
      case 409:
        throw HubException('Cihaz çevrimdışı', statusCode: r.statusCode);
      default:
        throw HubException(
          err.isNotEmpty
              ? 'Hub hatası: $err'
              : 'Hub hatası (HTTP ${r.statusCode})',
          statusCode: r.statusCode,
        );
    }
  }

  static dynamic _decode(http.Response r) {
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      throw HubException('Hub yanıtı okunamadı');
    }
  }

  /// GET /api/v1/health (no auth). Returns the decoded JSON.
  Future<Map<String, dynamic>> health() async {
    final r = await _run(
      (c) => c.get(_uri('/api/v1/health'), headers: _headers()),
      _kRequestTimeout,
    );
    _check(r);
    final j = _decode(r);
    if (j is Map<String, dynamic>) return j;
    throw HubException('Hub yanıtı okunamadı');
  }

  /// GET /api/v1/devices. Accepts a bare list or `{"devices": [...]}`.
  Future<List<HubDevice>> devices() async {
    final r = await _run(
      (c) => c.get(_uri('/api/v1/devices'), headers: _headers()),
      _kRequestTimeout,
    );
    _check(r);
    final j = _decode(r);
    final list = j is List ? j : (j is Map ? j['devices'] : null);
    if (list is! List) throw HubException('Hub yanıtı okunamadı');
    return list
        .whereType<Map<String, dynamic>>()
        .map(HubDevice.fromJson)
        .toList();
  }

  /// GET /api/v1/devices/{id}. Accepts the device or `{"device": {...}}`.
  Future<HubDevice> device(String id) async {
    final r = await _run(
      (c) => c.get(
        _uri('/api/v1/devices/${Uri.encodeComponent(id)}'),
        headers: _headers(),
      ),
      _kRequestTimeout,
    );
    _check(r);
    var j = _decode(r);
    if (j is Map && j['device'] is Map<String, dynamic>) j = j['device'];
    if (j is! Map<String, dynamic>) throw HubException('Hub yanıtı okunamadı');
    return HubDevice.fromJson(j);
  }

  /// POST /api/v1/devices/{id}/commands.
  Future<HubCommandResult> command(
    String id,
    String action, [
    Map<String, dynamic>? args,
  ]) async {
    final body = <String, dynamic>{'action': action};
    if (args != null) body['args'] = args;
    final r = await _run(
      (c) => c.post(
        _uri('/api/v1/devices/${Uri.encodeComponent(id)}/commands'),
        headers: _headers(json: true),
        body: jsonEncode(body),
      ),
      _kCommandTimeout,
    );
    _check(r);
    final j = _decode(r);
    if (j is! Map) throw HubException('Hub yanıtı okunamadı');
    final ok = j['ok'] == true;
    final err = _toStr(j['error']);
    if (!ok) {
      if (err == 'offline') throw HubException('Cihaz çevrimdışı');
      throw HubException(
        err.isNotEmpty ? 'Komut başarısız: $err' : 'Komut başarısız',
      );
    }
    return HubCommandResult(ok: ok, result: j['result'], error: err);
  }

  /// POST /api/v1/devices/{id}/files — raw body, `X-File-Name` header.
  Future<void> uploadFile(
    String id, {
    required String fileName,
    required List<int> bytes,
    String folder = 'desktop',
    bool open = false,
  }) async {
    final headers = _headers()
      ..['Content-Type'] = 'application/octet-stream'
      ..['X-File-Name'] = Uri.encodeComponent(fileName);
    final r = await _run(
      (c) => c.post(
        _uri('/api/v1/devices/${Uri.encodeComponent(id)}/files', {
          'folder': folder,
          'open': open ? '1' : '0',
        }),
        headers: headers,
        body: bytes,
      ),
      _kUploadTimeout,
    );
    _check(r);
    final j = _decode(r);
    if (j is Map && j['ok'] == false) {
      final err = _toStr(j['error']);
      throw HubException(
        err.isNotEmpty ? 'Dosya gönderilemedi: $err' : 'Dosya gönderilemedi',
      );
    }
  }
}

/// App-wide Hub state: settings (stored in RustDesk's local options) and the
/// last fetched device list.
class PsHub extends ChangeNotifier {
  PsHub._();
  static final PsHub instance = PsHub._();

  List<HubDevice> _devices = const [];
  String _error = '';
  bool _loading = false;
  DateTime? _updatedAt;

  List<HubDevice> get devices => _devices;
  String get error => _error;
  bool get loading => _loading;
  DateTime? get updatedAt => _updatedAt;

  String get url {
    final v = bind.mainGetLocalOption(key: kPsHubUrlKey);
    return v.trim().isEmpty ? kPsHubDefaultUrl : v.trim();
  }

  String get token => bind.mainGetLocalOption(key: kPsHubTokenKey).trim();

  /// The Hub is used only after an access key was saved.
  bool get configured => token.isNotEmpty;

  HubClient client() => HubClient(baseUrl: url, token: token);

  Future<void> saveSettings(String url, String token) async {
    await bind.mainSetLocalOption(
      key: kPsHubUrlKey,
      value: HubClient.normalizeUrl(url),
    );
    await bind.mainSetLocalOption(key: kPsHubTokenKey, value: token.trim());
    _devices = const [];
    _error = '';
    _updatedAt = null;
    notifyListeners();
    if (configured) refresh();
  }

  HubDevice? byRustdeskId(String peerId) {
    if (peerId.isEmpty) return null;
    for (final d in _devices) {
      if (d.rustdeskId == peerId) return d;
    }
    return null;
  }

  HubDevice? byId(String id) {
    for (final d in _devices) {
      if (d.id == id) return d;
    }
    return null;
  }

  /// Fetches the device list; keeps the last list on error.
  Future<void> refresh() async {
    if (!configured) {
      if (_devices.isNotEmpty || _error.isNotEmpty) {
        _devices = const [];
        _error = '';
        notifyListeners();
      }
      return;
    }
    if (_loading) return;
    _loading = true;
    try {
      _devices = await client().devices();
      _error = '';
      _updatedAt = DateTime.now();
    } on HubException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = "Hub'a ulaşılamıyor";
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Replaces one device in the cached list (after a detail refresh).
  void updateDevice(HubDevice d) {
    final i = _devices.indexWhere((e) => e.id == d.id);
    if (i < 0) return;
    final list = List<HubDevice>.from(_devices);
    list[i] = d;
    _devices = list;
    notifyListeners();
  }

  Future<HubCommandResult> command(
    String deviceId,
    String action, [
    Map<String, dynamic>? args,
  ]) =>
      client().command(deviceId, action, args);
}
