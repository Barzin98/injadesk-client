import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_hbb/injadesk/features.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:flutter_hbb/injadesk/version.dart';

/// Structured response from `POST /api/v1/identity/allocate`.
class InjaAllocatedIdentity {
  final String numericId;
  final String formattedId;
  final String? aliasPhraseFa;
  final bool aliasVisible;
  final bool isEphemeralPortable;
  final bool isVanityPaid;

  const InjaAllocatedIdentity({
    required this.numericId,
    required this.formattedId,
    this.aliasPhraseFa,
    required this.aliasVisible,
    required this.isEphemeralPortable,
    this.isVanityPaid = false,
  });

  factory InjaAllocatedIdentity.fromJson(Map<String, dynamic> json) {
    return InjaAllocatedIdentity(
      numericId: (json['numeric_id'] ?? '').toString(),
      formattedId: (json['formatted_id'] ?? '').toString(),
      aliasPhraseFa: json['alias_phrase_fa'] as String?,
      aliasVisible: json['alias_visible'] == true || json['alias_locked'] == false,
      isEphemeralPortable: json['is_ephemeral_portable'] == true,
      isVanityPaid: json['is_vanity_paid'] == true,
    );
  }
}

/// Annual combined Email+SMS sharing allowance returned by `/api/v1/identity/share/quota`.
class InjaShareQuota {
  final int annualLimit;
  final int usedThisYear;
  final int remaining;
  final String planCode;
  final bool isPaidPlan;
  final bool upgradeRequired;

  const InjaShareQuota({
    required this.annualLimit,
    required this.usedThisYear,
    required this.remaining,
    this.planCode = 'free_launch',
    this.isPaidPlan = false,
    this.upgradeRequired = false,
  });

  factory InjaShareQuota.fromJson(Map<String, dynamic> json) {
    final limit = (json['annual_limit'] is num) ? (json['annual_limit'] as num).toInt() : 10;
    final used = (json['used_this_year'] is num) ? (json['used_this_year'] as num).toInt() : 0;
    final rem = (json['remaining'] is num)
        ? (json['remaining'] as num).toInt()
        : (limit - used).clamp(0, limit);
    return InjaShareQuota(
      annualLimit: limit,
      usedThisYear: used,
      remaining: rem,
      planCode: (json['plan_code'] ?? 'free_launch').toString(),
      isPaidPlan: json['is_paid_plan'] == true,
      upgradeRequired: json['upgrade_required'] == true || rem <= 0,
    );
  }
}

/// Structured result of `POST /api/v1/identity/share`.
class InjaShareResponse {
  final bool sent;
  final String channel;
  final String provider;
  final String recipientMasked;
  final InjaShareQuota? quota;
  final String? errorCode;
  final String? errorMessageFa;
  final String? errorMessageEn;
  final int statusCode;

  const InjaShareResponse({
    required this.sent,
    required this.channel,
    this.provider = '',
    this.recipientMasked = '',
    this.quota,
    this.errorCode,
    this.errorMessageFa,
    this.errorMessageEn,
    this.statusCode = 200,
  });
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
      valid: json['found'] == true || json['valid'] == true,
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
  final String portableSha256;
  final String changelogFa;
  final String changelogEn;
  final bool forceUpdate;

  const InjaUpdateInfo({
    required this.displayVersion,
    required this.fileVersion,
    required this.downloadUrl,
    required this.portableDownloadUrl,
    required this.sha256,
    this.portableSha256 = '',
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
      portableSha256: (json['portable_sha256'] ?? '').toString(),
      changelogFa: (json['changelog_fa'] ?? json['notes_fa'] ?? '').toString(),
      changelogEn: (json['changelog_en'] ?? json['notes_en'] ?? '').toString(),
      forceUpdate: json['force_update'] == true || json['mandatory'] == true,
    );
  }

  /// True when remote semantic version is strictly newer than the running binary.
  bool get hasNewerVersion =>
      compareSemanticVersions(fileVersion, kInjaDeskBinaryVersion) > 0 ||
      compareSemanticVersions(displayVersion, kInjaDeskDisplayVersion) > 0;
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
  /// 2. 3-word Persian alias (ONLY if phrase aliases enabled AND NOT guest)
  /// 3. Formatted 10-digit numeric ID
  String get smartTitle {
    if (customName != null && customName!.trim().isNotEmpty) {
      return customName!.trim();
    }
    if (InjaFeatures.phraseAliasEnabled &&
        !isGuest &&
        aliasPhraseFa != null &&
        aliasPhraseFa!.trim().isNotEmpty) {
      return aliasPhraseFa!.trim();
    }
    return formattedId.isNotEmpty ? formattedId : numericId;
  }

  /// Subtitle showing hidden-alias enforcement for guest devices (Spec §4.3 & §7.4).
  /// SUSPENDED_PHRASE_ALIAS: returns null while phrase aliases are suspended.
  String? get visibleAliasOrNull =>
      (!InjaFeatures.phraseAliasEnabled || isGuest) ? null : aliasPhraseFa;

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
      h['X-InjaDesk-Device-UUID'] = deviceUuid;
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

  Future<List<InjaPeerItem>> fetchAccountDevices(
    String bearerToken, {
    String? deviceUuid,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/devices');
    final resp = await _client
        .get(uri, headers: _headers(bearerToken, deviceUuid))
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

  /// Fetches the authenticated user's rolling 365-day combined Email+SMS share quota.
  Future<InjaShareQuota?> fetchShareQuota({
    required String bearerToken,
    String? deviceUuid,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/identity/share/quota');
    final resp = await _client
        .get(uri, headers: _headers(bearerToken, deviceUuid))
        .timeout(const Duration(seconds: 8));
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      return InjaShareQuota.fromJson(data);
    }
    return null;
  }

  /// Dispatches Quick Share invitation via Email (inline QR + credentials) or SMS (text credentials).
  Future<InjaShareResponse> sendQuickShare({
    required String bearerToken,
    String? deviceUuid,
    required String channel,
    required String recipient,
    required String numericId,
    String? aliasPhraseFa,
    required String password,
    String lang = 'fa',
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/identity/share');
    final resp = await _client
        .post(
          uri,
          headers: _headers(bearerToken, deviceUuid),
          body: jsonEncode({
            'channel': channel,
            'recipient': recipient.trim(),
            'numeric_id': normalizeNumericId(numericId),
            if (aliasPhraseFa != null && aliasPhraseFa.trim().isNotEmpty)
              'alias_phrase_fa': aliasPhraseFa.trim(),
            'password': password.trim(),
            'lang': lang,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final map = _decodeResponseMap(resp);
    final quotaMap = map['quota'] is Map<String, dynamic>
        ? map['quota'] as Map<String, dynamic>
        : null;
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return InjaShareResponse(
        sent: map['sent'] == true,
        channel: (map['channel'] ?? channel).toString(),
        provider: (map['provider'] ?? '').toString(),
        recipientMasked: (map['recipient_masked'] ?? '').toString(),
        quota: quotaMap != null ? InjaShareQuota.fromJson(quotaMap) : null,
        statusCode: resp.statusCode,
      );
    }
    return InjaShareResponse(
      sent: false,
      channel: channel,
      quota: quotaMap != null ? InjaShareQuota.fromJson(quotaMap) : null,
      errorCode: map['code']?.toString(),
      errorMessageFa: map['message_fa']?.toString(),
      errorMessageEn: map['error']?.toString(),
      statusCode: resp.statusCode,
    );
  }

  /// Streams an installer or package download to [destination] with live byte progress callbacks.
  Future<File> downloadFileWithProgress({
    required String url,
    required File destination,
    void Function(int receivedBytes, int totalBytes)? onProgress,
    Duration connectTimeout = const Duration(seconds: 15),
  }) async {
    final uri = Uri.parse(url);
    final req = http.Request('GET', uri);
    req.headers['User-Agent'] = 'inJaDesk/$kInjaDeskBinaryVersion';
    final streamed = await _client.send(req).timeout(connectTimeout);
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw HttpException('Download failed with HTTP ${streamed.statusCode}', uri: uri);
    }
    final total = streamed.contentLength ?? -1;
    await destination.parent.create(recursive: true);
    final sink = destination.openWrite();
    var received = 0;
    try {
      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    return destination;
  }

  /// Verifies SHA-256 of [file] against [expectedSha256] on Windows when hash is provided.
  static Future<bool> verifyFileSha256(File file, String expectedSha256) async {
    final cleanExpected = expectedSha256.trim().toLowerCase();
    if (cleanExpected.isEmpty) return true;
    if (!Platform.isWindows) return true;
    try {
      final res = await Process.run(
        'powershell',
        [
          '-NoProfile',
          '-NonInteractive',
          '-WindowStyle',
          'Hidden',
          '-Command',
          "(Get-FileHash -Algorithm SHA256 -LiteralPath '${file.path.replaceAll("'", "''")}').Hash.ToLowerInvariant()",
        ],
        runInShell: false,
      ).timeout(const Duration(seconds: 20));
      final actual = res.stdout.toString().trim().toLowerCase();
      return actual == cleanExpected;
    } catch (_) {
      return false;
    }
  }

  /// Fetches the authenticated user's custom remote password status (never returns hash/plaintext).
  Future<InjaCustomPasswordStatus?> fetchCustomPasswordStatus({
    required String bearerToken,
    String? deviceUuid,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/account/custom-password/status');
    final resp = await _client
        .get(uri, headers: _headers(bearerToken, deviceUuid))
        .timeout(const Duration(seconds: 8));
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final map = _decodeResponseMap(resp);
      return InjaCustomPasswordStatus.fromJson(map);
    }
    return null;
  }

  /// Saves a one-way Argon2id+pepper hashed custom remote password on the account.
  Future<InjaCustomPasswordResult> setCustomPassword({
    required String bearerToken,
    required String password,
    required String confirmPassword,
    String? currentPassword,
    String? deviceUuid,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/account/custom-password');
    final resp = await _client
        .post(
          uri,
          headers: _headers(bearerToken, deviceUuid),
          body: jsonEncode({
            'password': password,
            'confirm_password': confirmPassword,
            if (currentPassword != null && currentPassword.isNotEmpty)
              'current_password': currentPassword,
          }),
        )
        .timeout(const Duration(seconds: 12));
    return InjaCustomPasswordResult.fromResponse(_decodeResponseMap(resp), resp.statusCode);
  }

  /// Disables the custom remote password after verifying the current one.
  Future<InjaCustomPasswordResult> disableCustomPassword({
    required String bearerToken,
    required String currentPassword,
    String? deviceUuid,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/account/custom-password/disable');
    final resp = await _client
        .post(
          uri,
          headers: _headers(bearerToken, deviceUuid),
          body: jsonEncode({'current_password': currentPassword}),
        )
        .timeout(const Duration(seconds: 12));
    return InjaCustomPasswordResult.fromResponse(_decodeResponseMap(resp), resp.statusCode);
  }

  /// Requests a 6-digit email verification code to reset a forgotten custom remote password.
  Future<InjaCustomPasswordResult> requestCustomPasswordReset({
    required String bearerToken,
    String? deviceUuid,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/account/custom-password/reset/request');
    final resp = await _client
        .post(
          uri,
          headers: _headers(bearerToken, deviceUuid),
          body: '{}',
        )
        .timeout(const Duration(seconds: 12));
    return InjaCustomPasswordResult.fromResponse(_decodeResponseMap(resp), resp.statusCode);
  }

  /// Confirms the 6-digit email OTP to either revoke or replace the forgotten custom password.
  Future<InjaCustomPasswordResult> confirmCustomPasswordReset({
    required String bearerToken,
    required String code,
    String? newPassword,
    String? confirmNewPassword,
    String? deviceUuid,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/account/custom-password/reset/confirm');
    final resp = await _client
        .post(
          uri,
          headers: _headers(bearerToken, deviceUuid),
          body: jsonEncode({
            'code': code.trim(),
            if (newPassword != null && newPassword.isNotEmpty) ...{
              'new_password': newPassword,
              'confirm_new_password': confirmNewPassword ?? newPassword,
            },
          }),
        )
        .timeout(const Duration(seconds: 12));
    return InjaCustomPasswordResult.fromResponse(_decodeResponseMap(resp), resp.statusCode);
  }
}

/// Status metadata for the account's one-way hashed custom remote password.
class InjaCustomPasswordStatus {
  final bool enabled;
  final int version;
  final bool hasEmail;
  final String maskedEmail;

  const InjaCustomPasswordStatus({
    required this.enabled,
    this.version = 0,
    this.hasEmail = false,
    this.maskedEmail = '',
  });

  factory InjaCustomPasswordStatus.fromJson(Map<String, dynamic> json) {
    return InjaCustomPasswordStatus(
      enabled: json['enabled'] == true,
      version: (json['version'] is num) ? (json['version'] as num).toInt() : 0,
      hasEmail: json['has_email'] == true,
      maskedEmail: (json['masked_email'] ?? '').toString(),
    );
  }
}

/// Result of custom password mutation or email OTP reset endpoints.
class InjaCustomPasswordResult {
  final bool ok;
  final bool enabled;
  final int version;
  final String maskedEmail;
  final String? messageFa;
  final String? errorEn;
  final int statusCode;

  const InjaCustomPasswordResult({
    required this.ok,
    this.enabled = false,
    this.version = 0,
    this.maskedEmail = '',
    this.messageFa,
    this.errorEn,
    this.statusCode = 200,
  });

  factory InjaCustomPasswordResult.fromResponse(Map<String, dynamic> map, int statusCode) {
    final success = statusCode >= 200 && statusCode < 300 && (map['ok'] == true || map['error'] == null);
    return InjaCustomPasswordResult(
      ok: success,
      enabled: map['enabled'] == true,
      version: (map['version'] is num) ? (map['version'] as num).toInt() : 0,
      maskedEmail: (map['masked_email'] ?? '').toString(),
      messageFa: map['message_fa']?.toString(),
      errorEn: map['error']?.toString(),
      statusCode: statusCode,
    );
  }
}


