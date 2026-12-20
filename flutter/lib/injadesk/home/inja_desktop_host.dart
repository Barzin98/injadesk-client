import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/desktop_setting_page.dart';
import 'package:flutter_hbb/injadesk/home/inja_main_window.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:window_manager/window_manager.dart';

/// Production Desktop Host wiring [InjaMainWindow] to RustDesk FFI (`gFFI`/`bind`),
/// Windows `window_manager`, live `hbbs` online queries, Windows `.lnk` direct desktop
/// shortcuts, one-time tray toast notifications, and `api.injadesk.com`.
class InjaDesktopHost extends StatefulWidget {
  final Widget Function(
    BuildContext context,
    InjaAppController controller,
  )? loginModalBuilder;
  final Future<void> Function(
    String targetId,
    String? displayTitle,
    bool viewOnly,
  )? onOpenSingleWindowSession;

  const InjaDesktopHost({
    super.key,
    this.loginModalBuilder,
    this.onOpenSingleWindowSession,
  });

  @override
  State<InjaDesktopHost> createState() => _InjaDesktopHostState();
}

class _InjaDesktopHostState extends State<InjaDesktopHost> with WindowListener {
  late final InjaAppController _controller;
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);

    final savedLang = bind.mainGetLocalOption(key: kCommConfKeyLang);
    final initialLang = savedLang == 'en' ? InjaLang.en : InjaLang.fa;
    final savedTheme = bind.mainGetLocalOption(key: 'theme');
    final initialTheme =
        savedTheme == 'dark' ? ThemeMode.dark : ThemeMode.light;

    final docsBase = Platform.isWindows
        ? '${Platform.environment['USERPROFILE'] ?? r'C:\Users\Public'}\Documents\inJaDesk'
        : '${Platform.environment['HOME'] ?? ''}/Documents/inJaDesk';

    _controller = InjaAppController(
      initialLang: initialLang,
      initialThemeMode: initialTheme,
      myNumericId: gFFI.serverModel.serverId.text,
      myTempPassword: bind.mainGetOptionSync(key: 'injadesk-ephemeral-password').isNotEmpty
          ? bind.mainGetOptionSync(key: 'injadesk-ephemeral-password')
          : InjaAppController.generateReadablePassword(),
      settings: InjaSettingsState(
        startWithWindows: bind.mainGetOptionSync(key: 'stop-service') != 'Y',
        closeToTray: true,
        recordDirectory: '$docsBase${Platform.pathSeparator}inJa Record',
        screenshotDirectory: '$docsBase${Platform.pathSeparator}inJa Screen',
        autoRecordSessions:
            bind.mainGetOptionSync(key: 'injadesk-auto-record') == 'Y',
        lockWindowsOnDisconnect:
            bind.mainGetOptionSync(key: 'injadesk-lock-on-disconnect') == 'Y',
        alwaysAllowSpeaker:
            bind.mainGetOptionSync(key: 'injadesk-always-allow-audio') == 'Y',
        alwaysAllowMic:
            bind.mainGetOptionSync(key: 'injadesk-always-allow-mic') == 'Y',
        alwaysAllowWebcam:
            bind.mainGetOptionSync(key: 'injadesk-always-allow-webcam') == 'Y',
        crashTelemetryEnabled:
            bind.mainGetOptionSync(key: 'injadesk-crash-telemetry') != 'N',
        iranVpnBypassEnabled:
            bind.mainGetOptionSync(key: 'injadesk-iran-vpn-bypass') != 'N',
      ),
      queryPeerOnlineOverride: _queryPeerOnlineViaHbbs,
      onCreateDesktopShortcut: _createWindowsDirectShortcut,
      onConnectPeer: _handleConnectPeer,
      onPersistOption: _persistOption,
      onOpenExternalUrl: (url) async {
        if (await canLaunchUrlString(url)) {
          await launchUrlString(url, mode: LaunchMode.externalApplication);
        }
      },
      onHideToTray: _handleCloseToTray,
      onMinimizeWindow: () => windowManager.minimize(),
      onFullExit: _handleFullExit,
      onCleanRestart: _handleCleanRestart,
    );

    _bootstrapAsync();
    _syncTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _syncFromRustModel();
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    windowManager.removeListener(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void onWindowClose() {
    // Spec §7.1: Close button moves silently to System Tray without interrupting sessions
    _handleCloseToTray();
  }

  Future<void> _bootstrapAsync() async {
    _syncFromRustModel();
    final hasCam = await _detectCameraHardware();
    if (mounted) {
      _controller.setPrivacyControls(hasCameraHardware: hasCam);
    }
    final fingerprint = await bind.mainGetMyId();
    await _controller.bootstrapFromServer(
      deviceFingerprint: fingerprint.isNotEmpty ? fingerprint : 'windows-host',
    );
  }

  void _syncFromRustModel() {
    if (!mounted) return;
    final idText = gFFI.serverModel.serverId.text;
    final normalized = normalizeNumericId(idText);
    if (normalized.length >= 6 && normalized != _controller.myNumericId) {
      _controller.updateMyIdentity(
        numericId: normalized,
        serviceReady: gFFI.serverModel.connectStatus == 1,
      );
    } else {
      _controller.updateMyIdentity(
        numericId: _controller.myNumericId,
        serviceReady: gFFI.serverModel.connectStatus == 1,
      );
    }
  }

  Future<bool> _detectCameraHardware() async {
    if (!Platform.isWindows) return true;
    try {
      final result = await Process.run(
        'powershell',
        [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          "(Get-PnpDevice -Class Camera,Image -Status OK -ErrorAction SilentlyContinue | Measure-Object).Count",
        ],
        runInShell: false,
      ).timeout(const Duration(seconds: 4));
      final count = int.tryParse(result.stdout.toString().trim()) ?? 0;
      return count > 0;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _queryPeerOnlineViaHbbs(String numericId) async {
    try {
      await bind.queryOnlines(ids: [numericId]);
      // Fall back to API resolve if local online cache has not yet returned
      final res = await _controller.api.resolveTarget(
        numericId,
        bearerToken: _controller.accessToken,
      );
      return res?.isOnline == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _persistOption(String key, String value) async {
    try {
      if (key == 'lang' || key == 'theme') {
        await bind.mainSetLocalOption(
          key: key == 'lang' ? kCommConfKeyLang : key,
          value: value,
        );
      } else {
        await bind.mainSetOption(key: key, value: value);
      }
    } catch (_) {}
  }

  Future<void> _handleConnectPeer(
    String targetId, {
    String? displayTitle,
    bool viewOnly = false,
  }) async {
    if (widget.onOpenSingleWindowSession != null) {
      await widget.onOpenSingleWindowSession!(targetId, displayTitle, viewOnly);
      return;
    }
    await connect(context, targetId);
  }

  Future<void> _handleCloseToTray() async {
    await windowManager.hide();
    // Respect Windows 11 notification rules: notify once only on first hide
    final alreadyShown =
        bind.mainGetOptionSync(key: 'injadesk-tray-toast-shown') == 'Y';
    if (!alreadyShown && _controller.consumeOneTimeTrayToast() && Platform.isWindows) {
      final msg = _controller.strings.t('tray_running_toast');
      unawaited(
        Process.start(
          'powershell',
          [
            '-NoProfile',
            '-WindowStyle',
            'Hidden',
            '-Command',
            "[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] > \$null; "
                "\$xml = [Windows.UI.Notifications.ToastNotificationManager]::GetTemplateContent([Windows.UI.Notifications.ToastTemplateType]::ToastText02); "
                "\$txt = \$xml.GetElementsByTagName('text'); \$txt[0].AppendChild(\$xml.CreateTextNode('inJaDesk')) > \$null; "
                "\$txt[1].AppendChild(\$xml.CreateTextNode('$msg')) > \$null; "
                "\$toast = [Windows.UI.Notifications.ToastNotification]::new(\$xml); "
                "[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('inJaDesk').Show(\$toast);",
          ],
          mode: ProcessStartMode.detached,
        ).catchError((_) => throw StateError('toast skipped')),
      );
    }
  }

  Future<void> _handleFullExit() async {
    try {
      await bind.mainStopService();
    } catch (_) {}
    await gFFI.close();
    await windowManager.setPreventClose(false);
    exit(0);
  }

  Future<void> _handleCleanRestart() async {
    try {
      final exe = Platform.resolvedExecutable;
      await bind.mainStopService();
      await Process.start(
        'cmd',
        ['/c', 'timeout', '/t', '1', '/nobreak', '&', 'start', '""', exe],
        mode: ProcessStartMode.detached,
      );
    } catch (_) {}
    await gFFI.close();
    await windowManager.setPreventClose(false);
    exit(0);
  }

  /// Creates a direct Windows desktop `.lnk` shortcut using `shortcut_remote.ico` (Spec §7.4).
  Future<void> _createWindowsDirectShortcut(InjaPeerItem peer) async {
    if (!Platform.isWindows) return;
    final exe = Platform.resolvedExecutable;
    final exeDir = File(exe).parent.path;
    final iconPath = '$exeDir\\shortcut_remote.ico';
    final effectiveIcon = File(iconPath).existsSync() ? iconPath : '$exe,0';
    final safeName = peer.smartTitle
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim();
    final shortcutName = safeName.isNotEmpty ? safeName : peer.numericId;
    final ps = '''
\$ws = New-Object -ComObject WScript.Shell
\$desktop = [Environment]::GetFolderPath('Desktop')
\$lnk = \$ws.CreateShortcut((Join-Path \$desktop '${shortcutName.replaceAll("'", "''")}.lnk'))
\$lnk.TargetPath = '${exe.replaceAll("'", "''")}'
\$lnk.Arguments = '--connect ${peer.numericId}'
\$lnk.IconLocation = '${effectiveIcon.replaceAll("'", "''")}'
\$lnk.Description = 'inJaDesk Direct Remote - ${peer.formattedId}'
\$lnk.Save()
''';
    try {
      await Process.run(
        'powershell',
        ['-NoProfile', '-NonInteractive', '-Command', ps],
      ).timeout(const Duration(seconds: 6));
      if (mounted) {
        final isFa = _controller.lang == InjaLang.fa;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              isFa
                  ? 'شورتکات مستقیم روی دسکتاپ ساخته شد: $shortcutName'
                  : 'Direct desktop shortcut created: $shortcutName',
            ),
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _handleOpenMyPanelSso() async {
    final token = _controller.accessToken;
    if (token == null || token.isEmpty) return;
    final ssoUrl = await _controller.api.issueSsoPanelUrl(token);
    final target = ssoUrl ?? 'https://my.injadesk.com';
    if (await canLaunchUrlString(target)) {
      await launchUrlString(target, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _handleStartAutoUpdate(InjaUpdateInfo info) async {
    final url = _controller.isPortable && info.portableDownloadUrl.isNotEmpty
        ? info.portableDownloadUrl
        : info.downloadUrl;
    if (url.isNotEmpty && await canLaunchUrlString(url)) {
      await launchUrlString(url, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: InjaMainWindow(
        controller: _controller,
        titleBarWrapper: (child) => DragToMoveArea(child: child),
        onOpenLoginModal: () {
          if (widget.loginModalBuilder != null) {
            showDialog<void>(
              context: context,
              builder: (ctx) => widget.loginModalBuilder!(ctx, _controller),
            );
          }
        },
        onOpenMyPanelSso: _handleOpenMyPanelSso,
        onStartAutoUpdate: _handleStartAutoUpdate,
        onPickDirectory: (current) => FilePicker.platform.getDirectoryPath(
          initialDirectory: current,
        ),
        onOpenLegacyExpertSettings: () {
          showDialog<void>(
            context: context,
            builder: (_) => Dialog(
              child: SizedBox(
                width: 820,
                height: 540,
                child: DesktopSettingPage(
                  initialTabkey: SettingsTabKey.general,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
