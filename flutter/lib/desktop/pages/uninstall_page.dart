import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/uninstaller/inja_uninstaller_page.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:window_manager/window_manager.dart';

/// Desktop Windows Uninstaller wrapper launched from the staged `%TEMP%\inJaDesk-Uninstaller`
/// copy (`--uninstall-ui`). Executes hidden elevated removal via `bind.installInstallMe`
/// without flashing any black console window, guarantees a >= 5.2s animated deep-clean
/// progression, and schedules a zero-flash `wscript.exe` self-cleanup of its temp folder on exit.
class UninstallPage extends StatefulWidget {
  const UninstallPage({Key? key}) : super(key: key);

  @override
  State<UninstallPage> createState() => _UninstallPageState();
}

class _UninstallPageState extends State<UninstallPage> with WindowListener {
  late final InjaLang _initialLang;

  File get _statusFile => File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}injadesk_uninstall_status.txt');

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    String savedLang = '';
    try {
      savedLang = bind.mainGetLocalOption(key: kCommConfKeyLang);
    } catch (_) {}
    _initialLang = savedLang == 'en' ? InjaLang.en : InjaLang.fa;
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowClose() {
    _cleanupAndExit();
  }

  Future<void> _performUninstall(
    InjaLang selectedLang,
    bool wipeUserData,
  ) async {
    final statusFile = _statusFile;
    try {
      await statusFile.writeAsString('running', flush: true);
    } catch (_) {}

    final optionFlag =
        wipeUserData ? '--injadesk-uninstall-deep' : '--injadesk-uninstall';
    await bind.installInstallMe(options: optionFlag, path: '');

    final deadline = DateTime.now().add(const Duration(seconds: 120));
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 140));
      String raw = 'running';
      try {
        if (await statusFile.exists()) {
          raw = (await statusFile.readAsString()).trim();
        }
      } catch (_) {}

      if (raw == 'done') {
        try {
          if (await statusFile.exists()) await statusFile.delete();
        } catch (_) {}
        return;
      }
      if (raw == 'cancelled') {
        try {
          if (await statusFile.exists()) await statusFile.delete();
        } catch (_) {}
        throw const InjaUninstallCancelledException();
      }
      if (raw.startsWith('error:')) {
        try {
          if (await statusFile.exists()) await statusFile.delete();
        } catch (_) {}
        throw Exception(raw.substring('error:'.length).trim());
      }
    }

    throw Exception(
      selectedLang == InjaLang.fa
          ? 'زمان انتظار برای تکمیل حذف برنامه به پایان رسید. لطفاً مجدداً تلاش کنید.'
          : 'Uninstallation timed out waiting for completion. Please try again.',
    );
  }

  /// Spawns a completely invisible GUI-subsystem `wscript.exe` helper to delete the staged
  /// `%TEMP%\inJaDesk-Uninstaller` folder 2 seconds after this process exits (zero CMD flash).
  Future<void> _scheduleZeroFlashTempCleanup() async {
    if (!Platform.isWindows) return;
    try {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final tempDir = Directory.systemTemp.path;
      final exeDirLower = exeDir.toLowerCase();
      final tempLower = tempDir.toLowerCase();
      if (!exeDirLower.startsWith(tempLower) ||
          !exeDirLower.contains('uninstaller')) {
        return;
      }
      final vbsPath =
          '$tempDir\\injadesk_cleanup_${DateTime.now().millisecondsSinceEpoch}.vbs';
      final safeDir = exeDir.replaceAll('"', '');
      final safeVbs = vbsPath.replaceAll('"', '');
      final vbsContent =
          'Set sh = CreateObject("WScript.Shell")\r\n'
          'sh.Run "cmd /c ping -n 3 127.0.0.1 >nul & rd /s /q ""$safeDir"" & del /f /q ""$safeVbs""", 0, False\r\n';
      await File(vbsPath).writeAsString(vbsContent, flush: true);
      await Process.start(
        'wscript.exe',
        ['//B', '//NoLogo', vbsPath],
        mode: ProcessStartMode.detached,
      );
    } catch (_) {}
  }

  Future<void> _cleanupAndExit() async {
    try {
      await windowManager.hide();
    } catch (_) {}
    await _scheduleZeroFlashTempCleanup();
    try {
      await gFFI.close();
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
      await windowManager.close();
    } catch (_) {}
    exit(0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: InjaUninstallerView(
        initialLang: _initialLang,
        onPerformUninstall: _performUninstall,
        onCompleteAndExit: _cleanupAndExit,
        onClose: _cleanupAndExit,
        minAnimationDuration: const Duration(milliseconds: 5200),
        completionDelay: const Duration(seconds: 5),
        titleBarWrapper: (child) => DragToMoveArea(child: child),
      ),
    );
  }
}
