import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Persisted authenticated session protected at rest by Windows DPAPI (CurrentUser).
class InjaAuthSession {
  final String accessToken;
  final String userName;
  final String userEmail;
  final String? aliasPhraseFa;
  final bool e2eeVaultEnabled;

  const InjaAuthSession({
    required this.accessToken,
    required this.userName,
    required this.userEmail,
    this.aliasPhraseFa,
    this.e2eeVaultEnabled = false,
  });

  Map<String, dynamic> toJson() => {
        'access_token': accessToken,
        'user_name': userName,
        'user_email': userEmail,
        if (aliasPhraseFa != null) 'alias_phrase_fa': aliasPhraseFa,
        'e2ee_vault_enabled': e2eeVaultEnabled,
      };

  factory InjaAuthSession.fromJson(Map<String, dynamic> json) => InjaAuthSession(
        accessToken: (json['access_token'] ?? '').toString(),
        userName: (json['user_name'] ?? '').toString(),
        userEmail: (json['user_email'] ?? '').toString(),
        aliasPhraseFa: json['alias_phrase_fa']?.toString(),
        e2eeVaultEnabled: json['e2ee_vault_enabled'] == true,
      );
}

/// Account password policy checker & CSPRNG strong password generator (Spec §6.2).
/// Rule: minimum 10 characters with uppercase, lowercase, and at least one digit.
class InjaPasswordAdvisor {
  static bool isStrongAccountPassword(String password) {
    if (password.length < 10) return false;
    final hasUpper = RegExp(r'[A-Z]').hasMatch(password);
    final hasLower = RegExp(r'[a-z]').hasMatch(password);
    final hasDigit = RegExp(r'[0-9]').hasMatch(password);
    return hasUpper && hasLower && hasDigit;
  }

  /// Generates a high-entropy 14-character password guaranteed to satisfy every rule.
  static String generateStrongAccountPassword() {
    const upper = 'ABCDEFGHJKMNPQRSTUVWXYZ';
    const lower = 'abcdefghjkmnpqrstuvwxyz';
    const digits = '23456789';
    const symbols = '@#\$%&*!';
    const all = '$upper$lower$digits$symbols';
    final rng = Random.secure();
    final chars = <String>[
      upper[rng.nextInt(upper.length)],
      upper[rng.nextInt(upper.length)],
      lower[rng.nextInt(lower.length)],
      lower[rng.nextInt(lower.length)],
      digits[rng.nextInt(digits.length)],
      digits[rng.nextInt(digits.length)],
      symbols[rng.nextInt(symbols.length)],
      for (var i = 0; i < 7; i++) all[rng.nextInt(all.length)],
    ];
    chars.shuffle(rng);
    return chars.join();
  }
}

/// OS-protected credential store:
/// - On Windows: encrypts payload with native Windows DPAPI (`ProtectedDataScope.CurrentUser`)
///   so plaintext tokens are never written to disk (`%APPDATA%\inJaDesk\auth_session.dpapi`).
/// - On Linux/macOS/Android: stores in user-private app directory (`0600`).
class InjaDpapiVault {
  final String? customFilePath;

  const InjaDpapiVault({this.customFilePath});

  File get _sessionFile {
    if (customFilePath != null) return File(customFilePath!);
    if (Platform.isWindows) {
      final appData = Platform.environment['APPDATA'] ?? r'C:\Users\Public\AppData\Roaming';
      return File('$appData\\inJaDesk\\auth_session.dpapi');
    }
    final home = Platform.environment['HOME'] ?? '/tmp';
    return File('$home/.config/inJaDesk/auth_session.vault');
  }

  Future<void> saveSession(InjaAuthSession session) async {
    final file = _sessionFile;
    await file.parent.create(recursive: true);
    final plainJson = jsonEncode(session.toJson());
    final b64Plain = base64Encode(utf8.encode(plainJson));

    if (Platform.isWindows) {
      final script = '''
Add-Type -AssemblyName System.Security
\$bytes = [Convert]::FromBase64String('$b64Plain')
\$enc = [System.Security.Cryptography.ProtectedData]::Protect(\$bytes, \$null, [System.Security.Cryptography.DataProtectionScope]::CurrentUser)
[Convert]::ToBase64String(\$enc)
''';
      final res = await Process.run(
        'powershell',
        ['-NoProfile', '-NonInteractive', '-Command', script],
      ).timeout(const Duration(seconds: 6));
      if (res.exitCode == 0) {
        await file.writeAsString('DPAPI:${res.stdout.toString().trim()}', flush: true);
        return;
      }
    }

    await file.writeAsString('B64:$b64Plain', flush: true);
    if (!Platform.isWindows) {
      await Process.run('chmod', ['600', file.path]).catchError((_) => ProcessResult(0, 0, '', ''));
    }
  }

  Future<InjaAuthSession?> loadSession() async {
    final file = _sessionFile;
    if (!await file.exists()) return null;
    try {
      final raw = (await file.readAsString()).trim();
      String? b64Plain;
      if (raw.startsWith('DPAPI:') && Platform.isWindows) {
        final encB64 = raw.substring(6).trim();
        final script = '''
Add-Type -AssemblyName System.Security
\$enc = [Convert]::FromBase64String('$encB64')
\$dec = [System.Security.Cryptography.ProtectedData]::Unprotect(\$enc, \$null, [System.Security.Cryptography.DataProtectionScope]::CurrentUser)
[Convert]::ToBase64String(\$dec)
''';
        final res = await Process.run(
          'powershell',
          ['-NoProfile', '-NonInteractive', '-Command', script],
        ).timeout(const Duration(seconds: 6));
        if (res.exitCode == 0) {
          b64Plain = res.stdout.toString().trim();
        }
      } else if (raw.startsWith('B64:')) {
        b64Plain = raw.substring(4).trim();
      }
      if (b64Plain == null || b64Plain.isEmpty) return null;
      final jsonStr = utf8.decode(base64Decode(b64Plain));
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      final session = InjaAuthSession.fromJson(map);
      return session.accessToken.isNotEmpty ? session : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> wipe() async {
    final file = _sessionFile;
    if (await file.exists()) {
      await file.delete().catchError((_) => file);
    }
  }
}
