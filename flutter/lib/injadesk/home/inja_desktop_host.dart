import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart' hide Dialog;
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/desktop_setting_page.dart';
import 'package:flutter_hbb/injadesk/auth/inja_dpapi_vault.dart';
import 'package:flutter_hbb/injadesk/auth/inja_oauth_deeplink.dart';
import 'package:flutter_hbb/injadesk/auth/inja_smart_merge_dialog.dart';
import 'package:flutter_hbb/injadesk/auth/inja_unified_auth_modal.dart';
import 'package:flutter_hbb/injadesk/home/inja_main_window.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/session/inja_session_models.dart';
import 'package:flutter_hbb/injadesk/session/inja_session_shell.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/telemetry/inja_crash_telemetry.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:flutter_hbb/injadesk/widgets/inja_update_dialog.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher_string.dart';
import 'package:window_manager/window_manager.dart';

/// Production Desktop Host wiring [InjaMainWindow] and single-window [InjaSessionShell]
/// to RustDesk FFI (`gFFI`/`bind`), Windows `window_manager`, DPAPI Auth Vault,
/// Unified Login + Smart Merge, live `hbbs` online queries, Windows `.lnk` direct
/// desktop shortcuts, one-time tray toast, heartbeat factory-reset, Crash Telemetry,
/// Timed Password Lock persistence, and 3-day cadence In-App + System Tray Auto-Updater.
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
  late final InjaSessionController _sessionController;
  late final InjaCrashTelemetry _crashTelemetry;
  final InjaDpapiVault _vault = const InjaDpapiVault();
  static const String _cbQueryOnlines = 'callback_query_onlines';
  static const String _presenceHandlerKey = 'injadesk_desktop_host';

  Timer? _syncTimer;
  Timer? _heartbeatTimer;
  Timer? _presencePollTimer;
  Timer? _updatePollTimer;
  StreamSubscription<Uri>? _oauthSub;
  StreamSubscription? _uniLinksSub;
  bool _authModalOpen = false;
  bool _updateDialogOpen = false;
  bool _isHiddenInTray = false;
  String _deviceUuid = '';
  bool _serverIdAllocated = false;

  String _safeLocalOpt(String key) {
    try {
      return bind.mainGetLocalOption(key: key);
    } catch (_) {
      return '';
    }
  }

  String _safeOpt(String key) {
    try {
      return bind.mainGetOptionSync(key: key);
    } catch (_) {
      return '';
    }
  }

  Future<String> _resolveDeviceUuid() async {
    if (_deviceUuid.isNotEmpty) return _deviceUuid;
    try {
      final rawUuid = (await bind.mainGetUuid()).trim();
      if (rawUuid.isNotEmpty) {
        _deviceUuid = rawUuid;
        return _deviceUuid;
      }
    } catch (_) {}

    final stored = _safeLocalOpt('injadesk-device-uuid').trim();
    if (stored.isNotEmpty) {
      _deviceUuid = stored;
      return _deviceUuid;
    }

    final fallbackId = (() {
      try {
        return gFFI.serverModel.serverId.text.trim();
      } catch (_) {
        return '';
      }
    })();
    final generated = isValidRawNumericId(fallbackId)
        ? 'inja-${normalizeNumericId(fallbackId)}'
        : 'inja-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${pid.toRadixString(36)}';
    _deviceUuid = generated;
    try {
      await bind.mainSetLocalOption(key: 'injadesk-device-uuid', value: generated);
    } catch (_) {}
    return _deviceUuid;
  }

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);

    final savedLang = _safeLocalOpt(kCommConfKeyLang);
    final initialLang = savedLang == 'en' ? InjaLang.en : InjaLang.fa;
    final savedTheme = _safeLocalOpt('theme');
    final initialTheme =
        savedTheme == 'dark' ? ThemeMode.dark : ThemeMode.light;

    final docsBase = Platform.isWindows
        ? '${Platform.environment['USERPROFILE'] ?? r'C:\Users\Public'}\\Documents\\inJaDesk'
        : '${Platform.environment['HOME'] ?? ''}/Documents/inJaDesk';

    final rawServerId = (() {
      try {
        return gFFI.serverModel.serverId.text;
      } catch (_) {
        return '';
      }
    })();
    final initialServerId =
        isValidRawNumericId(rawServerId) ? normalizeNumericId(rawServerId) : '';
    final savedEphemeralPass = _safeOpt('injadesk-ephemeral-password');
    final savedLockUntilMs = int.tryParse(_safeOpt('injadesk-password-lock-until').trim());
    final savedLockAmount = int.tryParse(_safeOpt('injadesk-password-lock-amount').trim()) ?? 1;
    final savedLockUnit = InjaAppController.parseLockTimeUnit(_safeOpt('injadesk-password-lock-unit'));
    final savedLastUpdateMs = int.tryParse(_safeOpt('injadesk-update-prompt-last-ts').trim());
    final savedCustomPwEnabled = _safeOpt('injadesk-custom-password-enabled') == 'Y';
    final savedCustomPwVersion = int.tryParse(_safeOpt('injadesk-custom-password-version').trim()) ?? 0;

    _controller = InjaAppController(
      initialLang: initialLang,
      initialThemeMode: initialTheme,
      myNumericId: initialServerId,
      myTempPassword: savedEphemeralPass.isNotEmpty
          ? savedEphemeralPass
          : InjaAppController.generateReadablePassword(),
      passwordLockUntil: savedLockUntilMs != null
          ? DateTime.fromMillisecondsSinceEpoch(savedLockUntilMs)
          : null,
      passwordLockAmount: savedLockAmount,
      passwordLockUnit: savedLockUnit,
      lastUpdatePromptAt: savedLastUpdateMs != null
          ? DateTime.fromMillisecondsSinceEpoch(savedLastUpdateMs)
          : null,
      customPasswordEnabled: savedCustomPwEnabled,
      customPasswordVersion: savedCustomPwVersion,
      settings: InjaSettingsState(
        startWithWindows: _safeOpt('stop-service') != 'Y',
        closeToTray: true,
        recordDirectory: '$docsBase${Platform.pathSeparator}inJa Record',
        screenshotDirectory: '$docsBase${Platform.pathSeparator}inJa Screen',
        autoRecordSessions: _safeOpt('injadesk-auto-record') == 'Y',
        lockWindowsOnDisconnect:
            _safeOpt('injadesk-lock-on-disconnect') == 'Y',
        alwaysAllowSpeaker: _safeOpt('injadesk-always-allow-audio') == 'Y',
        alwaysAllowMic: _safeOpt('injadesk-always-allow-mic') == 'Y',
        alwaysAllowWebcam: _safeOpt('injadesk-always-allow-webcam') == 'Y',
        crashTelemetryEnabled: _safeOpt('injadesk-crash-telemetry') != 'N',
        iranVpnBypassEnabled: _safeOpt('injadesk-iran-vpn-bypass') != 'N',
      ),
      resolveTargetOverride: _resolveTargetViaApiAndHbbs,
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

    _sessionController = InjaSessionController(
      onAllSessionsClosed: _onReturnToHomeMode,
    );
    _crashTelemetry = InjaCrashTelemetry(
      api: _controller.api,
      enabled: _controller.settings.crashTelemetryEnabled,
    );
    _controller.addListener(() {
      _crashTelemetry.enabled = _controller.settings.crashTelemetryEnabled;
    });

    platformFFI.registerEventHandler(
      _cbQueryOnlines,
      _presenceHandlerKey,
      _handleHbbsOnlineStates,
    );

    _uniLinksSub = listenUniLinks(handleByFlutter: true);
    _oauthSub = InjaOAuthDeepLinkBus.instance.stream.listen((uri) {
      unawaited(handleOAuthDeepLink(uri));
    });
    final pendingOAuth = InjaOAuthDeepLinkBus.instance.takePending();
    if (pendingOAuth != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(handleOAuthDeepLink(pendingOAuth));
      });
    }

    _bootstrapAsync();
    _syncTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _syncFromRustModel();
    });
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _pollHeartbeatAndFactoryReset();
    });
    // Zero-overhead presence poller: skips completely while in tray or active session;
    // queries hbbs RAM bitmask directly (TCP 21115) when visible with tracked peers.
    _presencePollTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(_pollTrackedPeersOnline());
    });
    // Periodic background update check (works seamlessly even while minimized in System Tray)
    _updatePollTimer = Timer.periodic(const Duration(hours: 6), (_) {
      unawaited(_checkAndNotifyUpdateIfDue());
    });
  }

  @override
  void dispose() {
    platformFFI.unregisterEventHandler(_cbQueryOnlines, _presenceHandlerKey);
    _uniLinksSub?.cancel();
    _oauthSub?.cancel();
    _syncTimer?.cancel();
    _heartbeatTimer?.cancel();
    _presencePollTimer?.cancel();
    _updatePollTimer?.cancel();
    windowManager.removeListener(this);
    _sessionController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  void onWindowFocus() {
    _isHiddenInTray = false;
    unawaited(_pollTrackedPeersOnline());
  }

  @override
  void onWindowRestore() {
    _isHiddenInTray = false;
    unawaited(_pollTrackedPeersOnline());
  }

  @override
  void onWindowClose() {
    _handleCloseToTray();
  }

  Future<void> _syncRustIdFromEngine() async {
    try {
      await gFFI.serverModel.fetchID();
    } catch (_) {}
    try {
      final rawId = (await bind.mainGetMyId()).trim();
      if (mounted &&
          isValidRawNumericId(rawId) &&
          !_serverIdAllocated &&
          normalizeNumericId(rawId) != _controller.myNumericId) {
        _controller.updateMyIdentity(
          numericId: normalizeNumericId(rawId),
          serviceReady: gFFI.serverModel.connectStatus == 1,
        );
      }
    } catch (_) {}
  }

  Future<void> _allocateAuthoritativeIdentity({int maxAttempts = 4}) async {
    final deviceUuid = await _resolveDeviceUuid();
    const backoffSeconds = [0, 3, 6, 12];
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      if (!mounted) return;
      if (backoffSeconds[attempt] > 0) {
        await Future<void>.delayed(Duration(seconds: backoffSeconds[attempt]));
      }
      if (!mounted) return;
      final wasCustomPwEnabled = _controller.customPasswordEnabled;
      final allocated = await _controller.bootstrapFromServer(
        deviceFingerprint: deviceUuid,
      );
      if (wasCustomPwEnabled && !_controller.customPasswordEnabled) {
        await _clearLocalPermanentPassword();
      }
      if (allocated != null && isValidRawNumericId(allocated.numericId)) {
        _serverIdAllocated = true;
        final targetId = normalizeNumericId(allocated.numericId);
        // Keep Windows DPAPI vault synchronized when the server upgrades or rotates the 3-word alias.
        if (!_controller.isPortable &&
            _controller.isLoggedIn &&
            _controller.accessToken != null &&
            allocated.aliasPhraseFa != null &&
            allocated.aliasPhraseFa!.isNotEmpty) {
          unawaited(_vault.saveSession(InjaAuthSession(
            accessToken: _controller.accessToken!,
            userName: _controller.userName ?? '',
            userEmail: _controller.userEmail ?? '',
            aliasPhraseFa: allocated.aliasPhraseFa,
          )));
        }
        try {
          final currentRustId = normalizeNumericId(await bind.mainGetMyId());
          if (currentRustId != targetId) {
            await bind.mainChangeId(newId: targetId);
          }
        } catch (_) {}
        unawaited(_pollHeartbeatAndFactoryReset());
        unawaited(_pollTrackedPeersOnline());
        return;
      }
    }
  }

  Future<void> _bootstrapAsync() async {
    await _syncRustIdFromEngine();
    _syncFromRustModel();

    // Restore Windows DPAPI encrypted session when non-portable
    if (!_controller.isPortable) {
      final restored = await _vault.loadSession();
      if (restored != null && mounted) {
        _controller.setAuthenticatedUser(
          token: restored.accessToken,
          name: restored.userName,
          email: restored.userEmail,
          aliasPhraseFa: restored.aliasPhraseFa,
        );
      }
    }

    // Allocate authoritative 10-digit Damm ID immediately (don't block behind camera probe)
    unawaited(_allocateAuthoritativeIdentity().then((_) => _maybePromptUpdateIfDue()));

    final hasCam = await _detectCameraHardware();
    if (mounted) {
      _controller.setPrivacyControls(hasCameraHardware: hasCam);
    }
  }

  Future<void> _handleHbbsOnlineStates(Map<String, dynamic> evt) async {
    if (!mounted) return;
    final onlinesRaw = (evt['onlines'] ?? '').toString();
    final offlinesRaw = (evt['offlines'] ?? '').toString();
    final onlines = onlinesRaw
        .split(',')
        .map(normalizeNumericId)
        .where((id) => id.isNotEmpty)
        .toSet();
    final offlines = offlinesRaw
        .split(',')
        .map(normalizeNumericId)
        .where((id) => id.isNotEmpty)
        .toSet();
    if (onlines.isEmpty && offlines.isEmpty) return;
    _controller.applyLiveOnlineStates(onlines: onlines, offlines: offlines);
  }

  Future<void> _pollTrackedPeersOnline() async {
    if (!mounted || _isHiddenInTray || _sessionController.hasActiveSessions) {
      return;
    }
    try {
      await _controller.refreshTargetPresence();
    } catch (_) {}
    final ids = _controller.collectTrackedPeerIds();
    if (ids.isEmpty) return;
    try {
      await bind.queryOnlines(ids: ids);
    } catch (_) {}
  }

  /// Applies the user's Custom Remote Password into RustDesk's native local
  /// challenge-response verifier while keeping BOTH temporary and custom passwords active.
  Future<bool> _applyLocalPermanentPassword(String password) async {
    try {
      final ok = await bind.mainSetPermanentPasswordWithResult(password: password);
      if (ok) {
        await bind.mainSetOption(
          key: 'verification-method',
          value: 'use-both-passwords',
        );
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  Future<void> _clearLocalPermanentPassword() async {
    try {
      await bind.mainSetPermanentPasswordWithResult(password: '');
    } catch (_) {}
  }

  Future<void> _pollHeartbeatAndFactoryReset() async {
    if (_controller.myNumericId.isEmpty) return;
    try {
      final uuid = await _resolveDeviceUuid();
      final uri = Uri.parse('${_controller.api.baseUrl}/api/heartbeat');
      final resp = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              if (_controller.accessToken != null)
                'Authorization': 'Bearer ${_controller.accessToken}',
            },
            body: jsonEncode({
              'id': _controller.myNumericId,
              'uuid': uuid,
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        if (data['factory_reset'] == true) {
          await _executeRemoteFactoryReset();
          return;
        }
        if (_controller.isLoggedIn && data.containsKey('custom_password_enabled')) {
          final srvEnabled = data['custom_password_enabled'] == true;
          final srvVersion = (data['custom_password_version'] is num)
              ? (data['custom_password_version'] as num).toInt()
              : 0;
          if (!srvEnabled && _controller.customPasswordEnabled) {
            await _clearLocalPermanentPassword();
            _controller.setCustomPasswordState(
              enabled: false,
              version: srvVersion,
            );
          } else if (srvEnabled != _controller.customPasswordEnabled ||
              srvVersion != _controller.customPasswordVersion) {
            _controller.setCustomPasswordState(
              enabled: srvEnabled,
              version: srvVersion,
            );
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _executeRemoteFactoryReset() async {
    await _clearLocalPermanentPassword();
    await _vault.wipe();
    final fresh = await _controller.api.allocateIdentity(
      deviceFingerprint: 'reset-${DateTime.now().millisecondsSinceEpoch}',
      isEphemeralPortable: _controller.isPortable,
    );
    final newId = fresh?.numericId ?? '';
    _controller.performRemoteFactoryReset(newNumericId: newId);
    if (mounted) {
      final isFa = _controller.lang == InjaLang.fa;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            isFa
                ? 'این دستگاه از پنل کاربری لغو دسترسی شد و با شناسه ۱۰ رقمی جدید ریست گردید.'
                : 'This device was revoked from the web panel and factory-reset with a fresh 10-digit ID.',
          ),
        ),
      );
    }
  }

  Future<void> _handleAuthenticatedSession(InjaAuthSession session) async {
    await _vault.saveSession(session);
    final localCount =
        _controller.favoritePeers.length + _controller.recentPeers.length;
    _controller.setAuthenticatedUser(
      token: session.accessToken,
      name: session.userName,
      email: session.userEmail,
      aliasPhraseFa: session.aliasPhraseFa,
    );

    // Mandatory Smart Merge confirmation when guest had local saved/recent peers (ADR-008)
    if (mounted && localCount > 0) {
      final mergeRes = await showDialog<InjaSmartMergeResult>(
        context: context,
        barrierDismissible: false,
        builder: (_) => InjaSmartMergeDialog(
          lang: _controller.lang,
          localPeerCount: localCount,
        ),
      );
      if (mergeRes?.choice == InjaSmartMergeChoice.keepCloudOnly) {
        _controller.setRecentPeers(const []);
      }
    }

    await _allocateAuthoritativeIdentity(maxAttempts: 2);
  }

  /// Handles `injadesk://auth-callback?token=...&name=...&email=...` from Google OAuth.
  Future<void> handleOAuthDeepLink(Uri uri) async {
    if (uri.scheme.toLowerCase() != 'injadesk' ||
        uri.host.toLowerCase() != 'auth-callback') {
      return;
    }
    final token = uri.queryParameters['token'] ?? '';
    if (token.isEmpty) return;
    try {
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
    if (_authModalOpen && mounted) {
      _authModalOpen = false;
      Navigator.of(context).maybePop();
    }
    await _handleAuthenticatedSession(
      InjaAuthSession(
        accessToken: token,
        userName: uri.queryParameters['name'] ?? '',
        userEmail: uri.queryParameters['email'] ?? '',
        aliasPhraseFa: uri.queryParameters['alias'],
      ),
    );
    if (mounted) {
      final isFa = _controller.lang == InjaLang.fa;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF15803D),
          content: Text(
            isFa
                ? 'ورود با حساب گوگل با موفقیت انجام شد.'
                : 'Signed in with Google successfully.',
          ),
        ),
      );
    }
  }

  void _syncFromRustModel() {
    if (!mounted) return;
    if (_controller.isGeneratingId) {
      unawaited(_syncRustIdFromEngine());
    }
    final idText = gFFI.serverModel.serverId.text;
    final validId = isValidRawNumericId(idText) ? normalizeNumericId(idText) : '';
    final ready = gFFI.serverModel.connectStatus == 1;
    if (validId.isNotEmpty && !_serverIdAllocated && validId != _controller.myNumericId) {
      _controller.updateMyIdentity(
        numericId: validId,
        serviceReady: ready,
      );
    } else if (ready != _controller.serviceReady) {
      _controller.updateMyIdentity(
        numericId: _controller.myNumericId,
        serviceReady: ready,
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
          '-WindowStyle',
          'Hidden',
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

  Future<InjaResolvedTarget?> _resolveTargetViaApiAndHbbs(String query) async {
    final res = await _controller.api.resolveTarget(
      query,
      bearerToken: _controller.accessToken,
    );
    if (res != null && res.valid && res.numericId.isNotEmpty) {
      try {
        await bind.queryOnlines(ids: [res.numericId]);
      } catch (_) {}
    }
    return res;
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
    _controller.recordConnectedPeer(targetId, customName: displayTitle);
    unawaited(_pollTrackedPeersOnline());
    if (widget.onOpenSingleWindowSession != null) {
      await widget.onOpenSingleWindowSession!(targetId, displayTitle, viewOnly);
      return;
    }
    await connect(context, targetId);
  }

  Future<void> _handleCloseToTray() async {
    _isHiddenInTray = true;
    await windowManager.hide();
    final alreadyShown = _safeOpt('injadesk-tray-toast-shown') == 'Y';
    if (!alreadyShown && _controller.consumeOneTimeTrayToast() && Platform.isWindows) {
      final msg = _controller.strings.t('tray_running_toast');
      unawaited(_showWindowsTrayBalloon(title: 'inJaDesk', body: msg));
    }
  }

  Future<void> _showWindowsTrayBalloon({
    required String title,
    required String body,
  }) async {
    if (!Platform.isWindows) return;
    final safeTitle = title.replaceAll("'", "''");
    final safeBody = body.replaceAll("'", "''");
    final exe = Platform.resolvedExecutable.replaceAll("'", "''");
    final ps = '''
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
\$ni = New-Object System.Windows.Forms.NotifyIcon
try { \$ni.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon('$exe') } catch { \$ni.Icon = [System.Drawing.SystemIcons]::Information }
\$ni.BalloonTipTitle = '$safeTitle'
\$ni.BalloonTipText = '$safeBody'
\$ni.BalloonTipIcon = [System.Windows.Forms.ToolTipIcon]::Info
\$ni.Visible = \$true
\$ni.ShowBalloonTip(9000)
Start-Sleep -Seconds 10
\$ni.Visible = \$false
\$ni.Dispose()
''';
    try {
      await Process.start(
        'powershell',
        ['-NoProfile', '-NonInteractive', '-WindowStyle', 'Hidden', '-Command', ps],
        runInShell: false,
        mode: ProcessStartMode.detached,
      );
    } catch (_) {}
  }

  Future<void> _checkAndNotifyUpdateIfDue() async {
    if (!mounted) return;
    try {
      final upd = await _controller.api.checkUpdate(platform: 'windows');
      if (upd != null) {
        _controller.setUpdateInfo(upd);
      }
    } catch (_) {}
    await _maybePromptUpdateIfDue();
  }

  Future<void> _maybePromptUpdateIfDue() async {
    if (!mounted) return;
    final info = _controller.updateInfo;
    if (info == null || !_controller.shouldShowUpdatePromptNow()) return;

    _controller.markUpdatePromptShown();
    final isVisible = !_isHiddenInTray && (await _isWindowVisibleSafe());

    if (!isVisible) {
      final s = _controller.strings;
      final isFa = _controller.lang == InjaLang.fa;
      final title = isFa
          ? 'نسخه جدید ${info.displayVersion} اینجادسک آماده است'
          : 'inJaDesk ${info.displayVersion} Update Available';
      unawaited(_showWindowsTrayBalloon(
        title: title,
        body: s.t('updater_tray_body'),
      ));
      return;
    }

    if (_updateDialogOpen || _sessionController.hasActiveSessions) return;
    await _openAutoUpdateDialog(info);
  }

  Future<bool> _isWindowVisibleSafe() async {
    try {
      return await windowManager.isVisible();
    } catch (_) {
      return !_isHiddenInTray;
    }
  }

  Future<void> _openAutoUpdateDialog(InjaUpdateInfo info) async {
    if (!mounted || _updateDialogOpen) return;
    _updateDialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: !info.forceUpdate,
        builder: (_) => InjaUpdateDialog(
          updateInfo: info,
          api: _controller.api,
          lang: _controller.lang,
          isDark: _controller.isDark,
          isPortable: _controller.isPortable,
          onLaunchDownloadedInstaller: _launchDownloadedUpdateAndExit,
          onFallbackOpenUrl: (url) async {
            if (await canLaunchUrlString(url)) {
              await launchUrlString(url, mode: LaunchMode.externalApplication);
            }
          },
        ),
      );
    } finally {
      _updateDialogOpen = false;
    }
  }

  Future<void> _launchDownloadedUpdateAndExit(File downloadedFile) async {
    try {
      await windowManager.hide();
    } catch (_) {}
    if (!_controller.isPortable) {
      try {
        final flagFile = File(
          '${Directory.systemTemp.path}${Platform.pathSeparator}injadesk_auto_upgrade.flag',
        );
        await flagFile.writeAsString(
          DateTime.now().millisecondsSinceEpoch.toString(),
          flush: true,
        );
      } catch (_) {}
    }
    try {
      await bind.mainStopService();
    } catch (_) {}
    try {
      await Process.start(
        downloadedFile.path,
        _controller.isPortable ? const [] : const ['--install', '--auto-upgrade'],
        workingDirectory: downloadedFile.parent.path,
        mode: ProcessStartMode.detached,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    } catch (_) {}
    try {
      await gFFI.close();
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
    } catch (_) {}
    exit(0);
  }

  Future<void> _handleFullExit() async {
    if (_controller.myNumericId.isNotEmpty) {
      try {
        final uuid = await _resolveDeviceUuid();
        final uri = Uri.parse('${_controller.api.baseUrl}/api/heartbeat');
        await http
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                if (_controller.accessToken != null)
                  'Authorization': 'Bearer ${_controller.accessToken}',
              },
              body: jsonEncode({
                'id': _controller.myNumericId,
                'uuid': uuid,
                'offline': true,
              }),
            )
            .timeout(const Duration(milliseconds: 1500));
      } catch (_) {}
    }
    try {
      await bind.mainStopService();
    } catch (_) {}
    if (Platform.isWindows) {
      try {
        await Process.run(
          'taskkill',
          ['/F', '/IM', 'inJaDesk.exe', '/FI', 'PID ne $pid'],
          runInShell: false,
        ).timeout(const Duration(seconds: 3));
      } catch (_) {}
    }
    try {
      await gFFI.close();
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
    } catch (_) {}
    exit(0);
  }

  Future<void> _handleCleanRestart() async {
    try {
      await windowManager.setTitle('inJaDesk - Restarting');
      await windowManager.hide();
    } catch (_) {}
    try {
      final exe = Platform.resolvedExecutable;
      final dir = File(exe).parent.path;
      await bind.mainStopService();
      await Process.start(
        exe,
        const [],
        workingDirectory: dir,
        environment: {'SET_FOREGROUND_WINDOW': '1'},
        mode: ProcessStartMode.detached,
      );
    } catch (_) {}
    try {
      await gFFI.close();
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
    } catch (_) {}
    exit(0);
  }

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
    await _openAutoUpdateDialog(info);
  }

  void _openUnifiedAuthModal({String? contextualSubtitle}) {
    _authModalOpen = true;
    if (widget.loginModalBuilder != null) {
      showDialog<void>(
        context: context,
        builder: (ctx) => widget.loginModalBuilder!(ctx, _controller),
      ).whenComplete(() => _authModalOpen = false);
      return;
    }
    showDialog<void>(
      context: context,
      builder: (_) => InjaUnifiedAuthModal(
        api: _controller.api,
        lang: _controller.lang,
        contextualSubtitle: contextualSubtitle,
        deviceUuid: _deviceUuid,
        onLaunchGoogleOAuth: (url) async {
          if (await canLaunchUrlString(url)) {
            await launchUrlString(url, mode: LaunchMode.externalApplication);
          }
        },
        onAuthenticated: _handleAuthenticatedSession,
      ),
    ).whenComplete(() => _authModalOpen = false);
  }

  Future<void> _onReturnToHomeMode() async {
    _controller.resetMediaPrivacyOnSessionEnd();
    await windowManager.setFullScreen(false);
    await windowManager.setMaximizable(false);
    await windowManager.setResizable(false);
    await windowManager.setSize(const Size(920, 620));
    await windowManager.center();
    unawaited(_pollTrackedPeersOnline());
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_controller, _sessionController]),
      builder: (context, _) {
        if (_sessionController.hasActiveSessions) {
          return Scaffold(
            backgroundColor: Colors.transparent,
            body: InjaSessionShell(
              sessionController: _sessionController,
              lang: _controller.lang,
              isLoggedIn: _controller.isLoggedIn,
              isPortable: _controller.isPortable,
              titleBarWrapper: (child) => DragToMoveArea(child: child),
              onRequestLoginNonDisruptive: () => _openUnifiedAuthModal(
                contextualSubtitle: _controller.strings.t('guest_multi_tab_body'),
              ),
              onToggleFullscreenOs: () async {
                await windowManager.setFullScreen(_sessionController.isFullscreen);
              },
            ),
          );
        }

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: InjaMainWindow(
            controller: _controller,
            titleBarWrapper: (child) => DragToMoveArea(child: child),
            onOpenLoginModal: () => _openUnifiedAuthModal(),
            onOpenMyPanelSso: _handleOpenMyPanelSso,
            onStartAutoUpdate: _handleStartAutoUpdate,
            onApplyLocalPermanentPassword: _applyLocalPermanentPassword,
            onClearLocalPermanentPassword: _clearLocalPermanentPassword,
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
      },
    );
  }
}
