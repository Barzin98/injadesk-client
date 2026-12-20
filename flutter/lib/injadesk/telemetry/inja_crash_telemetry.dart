import 'dart:io';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';

/// Privacy-Safe Automated Crash Telemetry Client (Spec §10.2):
/// - Respects user opt-out toggle in Advanced Settings (`enabled`)
/// - Scrubs bearer tokens, passwords, email addresses, and user profile paths
///   before sending lightweight HTTPS JSON to `POST /api/v1/telemetry/crash`.
class InjaCrashTelemetry {
  final InjaApiService api;
  bool enabled;

  InjaCrashTelemetry({
    required this.api,
    this.enabled = true,
  });

  /// Removes sensitive credentials, emails, tokens, and home usernames from stack traces.
  static String scrubSensitiveData(String raw) {
    var out = raw;
    // Redact Bearer / JWT tokens
    out = out.replaceAll(
      RegExp(r'Bearer\s+[A-Za-z0-9\-._~+/]+=*', caseSensitive: false),
      'Bearer [REDACTED]',
    );
    // Redact password/token JSON/query values
    out = out.replaceAll(
      RegExp(r'(password|passwd|token|secret)\s*[:=]\s*[^\s,&"}]+', caseSensitive: false),
      r'$1=[REDACTED]',
    );
    // Redact emails
    out = out.replaceAll(
      RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'),
      '[REDACTED_EMAIL]',
    );
    // Redact Windows/Unix user folder names
    out = out.replaceAll(
      RegExp(r'([A-Za-z]:\\Users\\|/home/|/Users/)[^\\/\s]+'),
      r'$1[USER]',
    );
    return out;
  }

  Future<bool> captureException({
    required Object error,
    required StackTrace stackTrace,
    String errorCode = 'FLUTTER_UNHANDLED',
    String? deviceNumericId,
  }) async {
    if (!enabled) return false;
    final cleanTrace = scrubSensitiveData('$error\n$stackTrace');
    final osInfo = '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    final arch = Platform.version.contains('arm64') ? 'arm64' : 'x64';
    try {
      return await api.submitCrashReport(
        osInfo: osInfo,
        arch: arch,
        errorCode: errorCode,
        stackTrace: cleanTrace.length > 6000 ? cleanTrace.substring(0, 6000) : cleanTrace,
        deviceNumericId: deviceNumericId,
      );
    } catch (_) {
      return false;
    }
  }
}
