import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_hbb/injadesk/version.dart';

/// Structured response from `POST /api/v1/identity/allocate`.
class InjaAllocatedIdentity {
  final String numericId;
  final String formattedId;
  final String? aliasPhraseFa;
  final bool aliasVisible;
  final bool isEphemeralPortable;

  const InjaAllocatedIdentity({
    required this.numericId,
    required this.formattedId,
    this.aliasPhraseFa,
    required this.aliasVisible,
    required this.isEphemeralPortable,
  });

  factory InjaAllocatedIdentity.fromJson(Map<String, dynamic> json) {
    return InjaAllocatedIdentity(
      numericId: (json['numeric_id'] ?? '').toString(),
      formattedId: (json['formatted_id'] ?? '').toString(),
      aliasPhraseFa: json['alias_phrase_fa'] as String?,
      aliasVisible: json['alias_visible'] == true || json['alias_locked'] == false,
      isEphemeralPortable: json['is_ephemeral_portable'] == true,
    );
  }
}

/// Structured response from `POST /api/v1/identity/resolve`.
class InjaResolvedTarget {
  final bool valid;
  final String numericId;
  final String formattedId;
  final bool isOnline;
  final String? aliasPhraseFa;
  final bool isGuest;
  final String? deviceName;

  const InjaResolvedTarget({
    required this.valid,
    required this.numericId,
    required this.formattedId,
    required this.isOnline,
    this.aliasPhraseFa,
    required this.isGuest,
    this.deviceName,
  });

  factory InjaResolvedTarget.fromJson(Map<String, dynamic> json) {
    final numId = (json['numeric_id'] ?? '').toString();
    final isGuestFlag = json.containsKey('is_guest')
        ? json['is_guest'] == true
        : json['is_logged_in'] != true;
    return InjaResolvedTarget(
      valid: json['found'] == true || json['valid'] == true || numId.isNotEmpty,
      numericId: numId,
      formattedId: (json['formatted_id'] ?? '').toString(),
      isOnline: json['is_online'] == true,
      aliasPhraseFa: json['alias_phrase_fa'] as String?,
      isGuest: isGuestFlag,
      deviceName: json['device_name'] as String?,
    );
  }
}

/// Structured response from `GET /api/client/update?platform=...`.
class InjaUpdateInfo {
  final String displayVersion;
  final String fileVersion;
  final String downloadUrl;
  final String portableDownloadUrl;
  final String sha256;
  final String changelogFa;
  final String changelogEn;
  final bool forceUpdate;

  const InjaUpdateInfo({
    required this.displayVersion,
    required this.fileVersion,
    required this.downloadUrl,
    required this.portableDownloadUrl,
    required this.sha256,
    required this.changelogFa,
    required this.changelogEn,
    required this.forceUpdate,
  });

  factory InjaUpdateInfo.fromJson(Map<String, dynamic> json) {
    return InjaUpdateInfo(
      displayVersion: (json['display_version'] ?? json['version'] ?? kInjaDeskDisplayVersion).toString(),
      fileVersion: (json['file_version'] ?? json['version'] ?? kInjaDeskBinaryVersion).toString(),
      downloadUrl: (json['download_url'] ?? '').toString(),
      portableDownloadUrl: (json['portable_download_url'] ?? '').toString(),
      sha256: (json['sha256'] ?? '').toString(),
      changelogFa: (json['changelog_fa'] ?? json['notes_fa'] ?? '').toString(),
      changelogEn: (json['changelog_en'] ?? json['notes_en'] ?? '').toString(),
      forceUpdate: json['force_update'] == true,
    );
  }

  /// True when remote semantic 4-part version is strictly newer than local binary.
  bool get hasNewerVersion => _compareVersions(fileVersion, kInjaDeskBinaryVersion) > 0;

  static int _compareVersions(String a, String b) {
    final pa = a.split('.').map((e) => int.tryParse(e.trim()) ?? 0).toList();
    final pb = b.split('.').map((e) => int.tryParse(e.trim()) ?? 0).toList();
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }
}

/// Remote peer record used across Recent, Favorites, My Devices, and LAN tabs.
class InjaPeerItem {
  final String numericId;
  final String formattedId;
  final String? customName;
  final String? aliasPhraseFa;
  final bool isGuest;
  final bool isOnline;
  final bool isFavorite;
  final String osName;
  final String? lastConnectedLabel;

  const InjaPeerItem({
    required this.numericId,
    required this.formattedId,
    this.customName,
    this.aliasPhraseFa,
    this.isGuest = false,
    this.isOnline = false,
    this.isFavorite = false,
    this.osName = 'Windows',
    this.lastConnectedLabel,
  });

  /// Smart title hierarchy (Spec §9.1):
  /// 1. User's custom saved name
  /// 2. 3-word Persian alias (ONLY if NOT guest)
  /// 3. Formatted 10-digit numeric ID
  String get smartTitle {
    if (customName != null && customName!.trim().isNotEmpty) {
      return customName!.trim();
    }
    if (!isGuest && aliasPhraseFa != null && aliasPhraseFa!.trim().isNotEmpty) {
      return aliasPhraseFa!.trim();
    }
    return formattedId.isNotEmpty ? formattedId : numericId;
  }

  /// Subtitle showing hidden-alias enforcement for guest devices (Spec §4.3 & §7.4).
  String? get visibleAliasOrNull => isGuest ? null : aliasPhraseFa;

  InjaPeerItem copyWith({
    String? customName,
    String? aliasPhraseFa,
    bool? isGuest,
    bool? isOnline,
    bool? isFavorite,
    String? osName,
    String? lastConnectedLabel,
  }) {
    return InjaPeerItem(
      numericId: numericId,
      formattedId: formattedId,
      customName: customName ?? this.customName,
      aliasPhraseFa: aliasPhraseFa ?? this.aliasPhraseFa,
      isGuest: isGuest ?? this.isGuest,
      isOnline: isOnline ?? this.isOnline,
      isFavorite: isFavorite ?? this.isFavorite,
      osName: osName ?? this.osName,
      lastConnectedLabel: lastConnectedLabel ?? this.lastConnectedLabel,
    );
  }
}

/// Unified HTTP API client for `https://api.injadesk.com` (Phase 4.1 contract).
class InjaApiService {
  final String baseUrl;
  final http.Client _client;

  InjaApiService({
    this.baseUrl = 'https://api.injadesk.com',
    http.Client? client,
  }) : _client = client ?? http.Client();

  Map<String, String> _headers([String? bearerToken, String? deviceUuid]) {
    final h = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-InjaDesk-Version': kInjaDeskBinaryVersion,
    };
    if (bearerToken != null && bearerToken.isNotEmpty) {
      h['Authorization'] = 'Bearer $bearerToken';
    }
    if (deviceUuid != null && deviceUuid.isNotEmpty) {
      h['X-Device-UUID'] = deviceUuid;
    }
    return h;
  }

  Map<String, dynamic> _decodeResponseMap(http.Response resp) {
    try {
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        return {
          ...decoded,
          '_status': resp.statusCode,
        };
      }
    } catch (_) {}
    return {'_status': resp.statusCode};
  }

  Future<InjaAllocatedIdentity?> allocateIdentity({
    required String deviceFingerprint,
    required bool isEphemeralPortable,
    String? bearerToken,
    String? existingId,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/identity/allocate');
    final resp = await _client
        .post(
          uri,
          headers: _headers(bearerToken, deviceFingerprint),
          body: jsonEncode({
            'device_uuid': deviceFingerprint,
            'is_portable': isEphemeralPortable,
            if (existingId != null && existingId.isNotEmpty) 'existing_id': existingId,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      return InjaAllocatedIdentity.fromJson(data);
    }
    return null;
  }

  Future<InjaResolvedTarget?> resolveTarget(
    String query, {
    String? bearerToken,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/identity/resolve');
    final resp = await _client
        .post(
          uri,
          headers: _headers(bearerToken),
          body: jsonEncode({'query': query}),
        )
        .timeout(const Duration(seconds: 6));
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      return InjaResolvedTarget.fromJson(data);
    }
    return null;
  }

  Future<InjaUpdateInfo?> checkUpdate({String platform = 'windows'}) async {
    final uri = Uri.parse('$baseUrl/api/client/update?platform=$platform');
    final resp = await _client
        .get(uri, headers: _headers())
        .timeout(const Duration(seconds: 6));
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      return InjaUpdateInfo.fromJson(data);
    }
    return null;
  }

  Future<List<InjaPeerItem>> fetchAccountDevices(String bearerToken) async {
    final uri = Uri.parse('$baseUrl/api/v1/devices');
    final resp = await _client
        .get(uri, headers: _headers(bearerToken))
        .timeout(const Duration(seconds: 8));
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      final rawList = decoded is Map<String, dynamic>
          ? (decoded['devices'] as List? ?? const [])
          : (decoded as List? ?? const []);
      return rawList.whereType<Map<String, dynamic>>().map((d) {
        final rawId = (d['rustdesk_id'] ?? d['numeric_id'] ?? '').toString();
        final fmtId = (d['formatted_id'] ?? rawId).toString();
        return InjaPeerItem(
          numericId: rawId,
          formattedId: fmtId,
          customName: (d['device_name'] ?? d['name'])?.toString(),
          aliasPhraseFa: d['alias_phrase_fa']?.toString(),
          isGuest: false,
          isOnline: d['is_online'] == true,
          osName: (d['os'] ?? 'Windows').toString(),
        );
      }).toList();
    }
    return const [];
  }

  Future<Map<String, dynamic>> checkUnifiedEmail(String email) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/unified/check');
    final resp = await _client
        .post(
          uri,
          headers: _headers(),
          body: jsonEncode({'email': email}),
        )
        .timeout(const Duration(seconds: 8));
    return _decodeResponseMap(resp);
  }

  Future<Map<String, dynamic>> requestEmailOtp(String email) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/email/otp/request');
    final resp = await _client
        .post(
          uri,
          headers: _headers(),
          body: jsonEncode({'email': email}),
        )
        .timeout(const Duration(seconds: 10));
    return _decodeResponseMap(resp);
  }

  Future<Map<String, dynamic>> verifyEmailOtp({
    required String email,
    required String code,
    required String password,
    String fullName = '',
    String deviceUuid = '',
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/email/otp/verify');
    final resp = await _client
        .post(
          uri,
          headers: _headers(null, deviceUuid),
          body: jsonEncode({
            'email': email,
            'code': code,
            'password': password,
            'full_name': fullName,
            if (deviceUuid.isNotEmpty) 'device_uuid': deviceUuid,
          }),
        )
        .timeout(const Duration(seconds: 12));
    return _decodeResponseMap(resp);
  }

  Future<Map<String, dynamic>> loginWithEmailPassword({
    required String email,
    required String password,
    String deviceUuid = '',
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/login');
    final resp = await _client
        .post(
          uri,
          headers: _headers(null, deviceUuid),
          body: jsonEncode({
            'identifier': email,
            'email': email,
            'password': password,
            if (deviceUuid.isNotEmpty) 'device_uuid': deviceUuid,
          }),
        )
        .timeout(const Duration(seconds: 10));
    return _decodeResponseMap(resp);
  }

  Future<Map<String, dynamic>> requestPhoneOtp(String phone) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/otp/request');
    final resp = await _client
        .post(
          uri,
          headers: _headers(),
          body: jsonEncode({'phone': phone}),
        )
        .timeout(const Duration(seconds: 10));
    return _decodeResponseMap(resp);
  }

  Future<Map<String, dynamic>> verifyPhoneOtp({
    required String phone,
    required String code,
    String fullName = '',
    String deviceUuid = '',
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/otp/verify');
    final resp = await _client
        .post(
          uri,
          headers: _headers(null, deviceUuid),
          body: jsonEncode({
            'phone': phone,
            'code': code,
            'full_name': fullName,
            if (deviceUuid.isNotEmpty) 'device_uuid': deviceUuid,
          }),
        )
        .timeout(const Duration(seconds: 12));
    return _decodeResponseMap(resp);
  }

  Future<String?> issueSsoPanelUrl(String bearerToken) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/sso/ticket');
    final resp = await _client
        .post(uri, headers: _headers(bearerToken), body: '{}')
        .timeout(const Duration(seconds: 8));
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      return data['sso_url']?.toString();
    }
    return null;
  }

  Future<bool> submitCrashReport({
    required String osInfo,
    required String arch,
    required String errorCode,
    required String stackTrace,
    String? deviceNumericId,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/telemetry/crash');
    final resp = await _client
        .post(
          uri,
          headers: _headers(),
          body: jsonEncode({
            'app_version': kInjaDeskBinaryVersion,
            'display_version': kInjaDeskDisplayVersion,
            'os_info': osInfo,
            'arch': arch,
            'is_portable': kInjaDeskIsPortable,
            'error_code': errorCode,
            'stack_trace': stackTrace,
            if (deviceNumericId != null && deviceNumericId.isNotEmpty)
              'device_numeric_id': deviceNumericId,
          }),
        )
        .timeout(const Duration(seconds: 8));
    return resp.statusCode >= 200 && resp.statusCode < 300;
  }
}
