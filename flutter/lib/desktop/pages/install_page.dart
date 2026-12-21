import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/installer/inja_installer_page.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:window_manager/window_manager.dart';

/// InjaDesk Single-Window Windows Installer page (INJADESK-SPEC-V1 §3).
/// Awaits real Windows elevated installation completion via the Rust status
/// handoff file, guarantees smooth progress animation visibility, and cleanly
/// launches `C:\Program Files\inJaDesk\inJaDesk.exe` after the 10-second
/// completion countdown (or immediate user click).
class InstallPage extends StatefulWidget {
  const InstallPage({Key? key}) : super(key: key);

  @override
  State<InstallPage> createState() => _InstallPageState();
}

class _InstallPageState extends State<InstallPage> with WindowListener {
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
        onPerformInstall: _performInstall,
        onCompleteAndLaunch: _launchInstalledAppAndClose,
        onClose: _closeInstaller,
        completionDelay: const Duration(seconds: 10),
        titleBarWrapper: (child) => DragToMoveArea(child: child),
      ),
    );
  }
}
