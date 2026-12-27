import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/installer/inja_installer_page.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:window_manager/window_manager.dart';

/// Smart Windows Installer host (v2.0 — ADR-024):
/// - Checks online for a newer installer in a compact mini-window first (unless `--auto-upgrade`)
/// - Detects installed Windows version from Uninstall Registry (`DisplayVersion`)
///   for automatic Upgrade CTA vs Downgrade Guard
/// - Downloads & runs newer installer automatically when found
/// - Supports transparent `--auto-upgrade` handoff from the In-App Auto-Updater
class InstallPage extends StatefulWidget {
  final bool autoUpgrade;

  const InstallPage({Key? key, this.autoUpgrade = false}) : super(key: key);

  /// Consumes fresh (`< 5 min`) `%TEMP%\injadesk_auto_upgrade.flag` created by In-App Updater.
  static bool consumeAutoUpgradeMarkerIfPresent() {
    try {
      final flagFile = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}injadesk_auto_upgrade.flag',
      );
      if (!flagFile.existsSync()) return false;
      final raw = flagFile.readAsStringSync().trim();
      try {
        flagFile.deleteSync();
      } catch (_) {}
      final ts = int.tryParse(raw);
      if (ts == null) return true;
      final age = DateTime.now()
          .difference(DateTime.fromMillisecondsSinceEpoch(ts))
          .abs();
      return age < const Duration(minutes: 5);
    } catch (_) {
      return false;
    }
  }

  @override
  State<InstallPage> createState() => _InstallPageState();
}

class _InstallPageState extends State<InstallPage> with WindowListener {
  final InjaApiService _api = InjaApiService();

  File get _statusFile =>
      File('${Directory.systemTemp.path}${Platform.pathSeparator}injadesk_install_status.txt');

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowClose() {
    gFFI.close();
    super.onWindowClose();
    windowManager.setPreventClose(false);
    windowManager.close();
  }

  /// Reads currently installed InjaDesk version from Windows Uninstall Registry (`DisplayVersion`),
  /// with fallback to installed binary version info if present.
  Future<String?> _detectInstalledWindowsVersion() async {
    if (!Platform.isWindows) return null;
    const regKeys = [
      r'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\inJaDesk',
      r'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\inJaDesk',
      r'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\inJaDesk',
    ];
    for (final key in regKeys) {
      try {
        final res = await Process.run(
          'reg',
          ['query', key, '/v', 'DisplayVersion'],
          runInShell: false,
        ).timeout(const Duration(seconds: 3));
        if (res.exitCode == 0) {
          final out = res.stdout.toString();
          final m = RegExp(r'DisplayVersion\s+REG_\w+\s+([^\r\n]+)').firstMatch(out);
          final val = m?.group(1)?.trim();
          if (val != null && val.isNotEmpty) return val;
        }
      } catch (_) {}
    }

    // Fallback: inspect C:\Program Files\inJaDesk\inJaDesk.exe PE FileVersion
    final exe = File(r'C:\Program Files\inJaDesk\inJaDesk.exe');
    if (await exe.exists()) {
      try {
        final res = await Process.run(
          'powershell',
          [
            '-NoProfile',
            '-NonInteractive',
            '-WindowStyle',
            'Hidden',
            '-Command',
            "(Get-Item 'C:\\Program Files\\inJaDesk\\inJaDesk.exe').VersionInfo.ProductVersion",
          ],
          runInShell: false,
        ).timeout(const Duration(seconds: 3));
        final val = res.stdout.toString().trim();
        if (val.isNotEmpty) return val;
      } catch (_) {}
    }
    return null;
  }

  Future<InjaUpdateInfo?> _checkServerLatestVersion() async {
    try {
      return await _api
          .checkUpdate(platform: 'windows')
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      return null;
    }
  }

  Future<void> _downloadAndLaunchNewerInstaller(
    InjaUpdateInfo info,
    void Function(int receivedBytes, int totalBytes) onProgress,
  ) async {
    final safeVer = info.displayVersion.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final dest = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}inJaDesk_Latest_$safeVer.exe',
    );
    if (await dest.exists()) {
      try {
        await dest.delete();
      } catch (_) {}
    }

    await _api.downloadFileWithProgress(
      url: info.downloadUrl,
      destination: dest,
      onProgress: onProgress,
    );

    final ok = await InjaApiService.verifyFileSha256(dest, info.sha256);
    if (!ok) {
      try {
        await dest.delete();
      } catch (_) {}
      throw Exception('SHA-256 verification failed');
    }

    try {
      await windowManager.hide();
    } catch (_) {}
    await Process.start(
      dest.path,
      const ['--install'],
      workingDirectory: dest.parent.path,
      mode: ProcessStartMode.detached,
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));
    try {
      await gFFI.close();
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
    } catch (_) {}
    exit(0);
  }

  Future<void> _resizeWindow(Size size) async {
    try {
      await windowManager.setSize(size);
      await windowManager.setAlignment(Alignment.center);
    } catch (_) {}
  }

  Future<void> _performInstall(InjaLang selectedLang, String installPath) async {
    final langCode = selectedLang == InjaLang.fa ? 'fa' : 'en';
    try {
      await bind.mainSetLocalOption(key: kCommConfKeyLang, value: langCode);
    } catch (_) {}

    final statusFile = _statusFile;
    try {
      await statusFile.writeAsString('running', flush: true);
    } catch (_) {}

    final startedAt = DateTime.now();

    // Fixed path C:\Program Files\inJaDesk with Start Menu + Desktop icons
    // and automatic Windows Firewall rules + InjaDesk service setup.
    await bind.installInstallMe(
      options: ' startmenu desktopicon',
      path: installPath,
    );

    // Poll real installation status written by src/ui_interface.rs::install_me
    final deadline = DateTime.now().add(const Duration(seconds: 180));
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 140));
      String raw = 'running';
      try {
        if (await statusFile.exists()) {
          raw = (await statusFile.readAsString()).trim();
        }
      } catch (_) {}

      if (raw == 'done') {
        // Ensure smooth visual progression animation is visible even on very fast NVMe PCs
        final elapsed = DateTime.now().difference(startedAt);
        const minAnim = Duration(milliseconds: 2600);
        if (elapsed < minAnim) {
          await Future<void>.delayed(minAnim - elapsed);
        }
        try {
          if (await statusFile.exists()) await statusFile.delete();
        } catch (_) {}
        return;
      }
      if (raw == 'cancelled') {
        try {
          if (await statusFile.exists()) await statusFile.delete();
        } catch (_) {}
        throw const InjaInstallCancelledException();
      }
      if (raw.startsWith('error:')) {
        try {
          if (await statusFile.exists()) await statusFile.delete();
        } catch (_) {}
        throw Exception(raw.substring('error:'.length).trim());
      }
    }

    // Safety fallback: verify installed executable exists even if status file could not be read
    final installedExe = File('$installPath\\inJaDesk.exe');
    if (await installedExe.exists()) {
      return;
    }
    throw Exception(
      selectedLang == InjaLang.fa
          ? 'زمان انتظار برای تکمیل نصب به پایان رسید. لطفاً مجدداً تلاش کنید.'
          : 'Installation timed out waiting for completion. Please try again.',
    );
  }

  Future<void> _launchInstalledAppAndClose(String installPath) async {
    try {
      await windowManager.setTitle('inJaDesk - Closing');
      await windowManager.hide();
    } catch (_) {}
    try {
      final exePath = '$installPath\\inJaDesk.exe';
      if (Platform.isWindows && await File(exePath).exists()) {
        await Process.start(
          exePath,
          const [],
          workingDirectory: installPath,
          environment: {'SET_FOREGROUND_WINDOW': '1'},
          mode: ProcessStartMode.detached,
        );
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    } catch (e) {
      debugPrint('Failed to launch installed inJaDesk: $e');
    }
    try {
      await gFFI.close();
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
      await windowManager.close();
    } catch (_) {}
    exit(0);
  }

  void _closeInstaller() {
    windowManager.setPreventClose(false);
    windowManager.close();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: InjaInstallerView(
        autoUpgrade: widget.autoUpgrade,
        onPerformInstall: _performInstall,
        onCompleteAndLaunch: _launchInstalledAppAndClose,
        onDetectInstalledVersion: _detectInstalledWindowsVersion,
        onCheckServerLatestVersion: _checkServerLatestVersion,
        onDownloadAndLaunchNewerInstaller: _downloadAndLaunchNewerInstaller,
        onResizeWindow: _resizeWindow,
        onClose: _closeInstaller,
        completionDelay: widget.autoUpgrade
            ? const Duration(seconds: 4)
            : const Duration(seconds: 10),
        titleBarWrapper: (child) => DragToMoveArea(child: child),
      ),
    );
  }
}

