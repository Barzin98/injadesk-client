import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:flutter_hbb/injadesk/version.dart';

enum InjaBottomTab { recent, favorites, myDevices, lan }

enum InjaMainViewMode { home, settings }

/// Dual-checkmark live verification status for Target Input Box (Spec §7.2).
class InjaTargetVerification {
  final String rawInput;
  final TargetInputKind kind;
  final bool tick1ValidStructure;
  final bool tick2CheckingOnline;
  final bool tick2Online;
  final String? resolvedNumericId;
  final String? resolvedDisplayHint;

  const InjaTargetVerification({
    this.rawInput = '',
    this.kind = TargetInputKind.empty,
    this.tick1ValidStructure = false,
    this.tick2CheckingOnline = false,
    this.tick2Online = false,
    this.resolvedNumericId,
    this.resolvedDisplayHint,
  });

  bool get canConnect => tick1ValidStructure;
}

/// Core 8 Simple Settings + Advanced Settings state (Spec §8).
class InjaSettingsState {
  final bool startWithWindows;
  final bool closeToTray;
  final String recordDirectory;
  final String screenshotDirectory;
  final bool autoRecordSessions;
  final bool lockWindowsOnDisconnect;
  final bool alwaysAllowSpeaker;
  final bool alwaysAllowMic;
  final bool alwaysAllowWebcam;
  final bool crashTelemetryEnabled;
  final bool iranVpnBypassEnabled;
  final bool showAdvanced;

  const InjaSettingsState({
    this.startWithWindows = true,
    this.closeToTray = true,
    this.recordDirectory = r'Documents\inJaDesk\inJa Record',
    this.screenshotDirectory = r'Documents\inJaDesk\inJa Screen',
    this.autoRecordSessions = false,
    this.lockWindowsOnDisconnect = false,
    this.alwaysAllowSpeaker = false,
    this.alwaysAllowMic = false,
    this.alwaysAllowWebcam = false,
    this.crashTelemetryEnabled = true,
    this.iranVpnBypassEnabled = true,
    this.showAdvanced = false,
  });

  InjaSettingsState copyWith({
    bool? startWithWindows,
    bool? closeToTray,
    String? recordDirectory,
    String? screenshotDirectory,
    bool? autoRecordSessions,
    bool? lockWindowsOnDisconnect,
    bool? alwaysAllowSpeaker,
    bool? alwaysAllowMic,
    bool? alwaysAllowWebcam,
    bool? crashTelemetryEnabled,
    bool? iranVpnBypassEnabled,
    bool? showAdvanced,
  }) {
    return InjaSettingsState(
      startWithWindows: startWithWindows ?? this.startWithWindows,
      closeToTray: closeToTray ?? this.closeToTray,
      recordDirectory: recordDirectory ?? this.recordDirectory,
      screenshotDirectory: screenshotDirectory ?? this.screenshotDirectory,
      autoRecordSessions: autoRecordSessions ?? this.autoRecordSessions,
      lockWindowsOnDisconnect: lockWindowsOnDisconnect ?? this.lockWindowsOnDisconnect,
      alwaysAllowSpeaker: alwaysAllowSpeaker ?? this.alwaysAllowSpeaker,
      alwaysAllowMic: alwaysAllowMic ?? this.alwaysAllowMic,
      alwaysAllowWebcam: alwaysAllowWebcam ?? this.alwaysAllowWebcam,
      crashTelemetryEnabled: crashTelemetryEnabled ?? this.crashTelemetryEnabled,
      iranVpnBypassEnabled: iranVpnBypassEnabled ?? this.iranVpnBypassEnabled,
      showAdvanced: showAdvanced ?? this.showAdvanced,
    );
  }
}

/// Unified cross-platform state controller for InjaDesk (Windows + Android + macOS + Linux).
class InjaAppController extends ChangeNotifier {
  final InjaApiService api;
  final Future<bool> Function(String numericId)? queryPeerOnlineOverride;
  final Future<void> Function(InjaPeerItem peer)? onCreateDesktopShortcut;
  final Future<void> Function(String targetId, {String? displayTitle, bool viewOnly})? onConnectPeer;
  final Future<void> Function(String key, String value)? onPersistOption;
  final Future<void> Function(String url)? onOpenExternalUrl;
  final VoidCallback? onHideToTray;
  final VoidCallback? onMinimizeWindow;
  final Future<void> Function()? onFullExit;
  final Future<void> Function()? onCleanRestart;

  InjaLang _lang;
  ThemeMode _themeMode;
  InjaMainViewMode _viewMode = InjaMainViewMode.home;
  InjaBottomTab _activeTab = InjaBottomTab.recent;
  bool _isPortable;

  // My Device Identity
  String _myNumericId;
  String? _myAliasPhraseFa;
  String _myTempPassword;
  bool _serviceReady;

  // Auth Profile
  bool _isLoggedIn;
  String? _accessToken;
  String? _userName;
  String? _userEmail;

  // Privacy-by-Default controls (Spec §7.3)
  bool _speakerEnabled = false;
  bool _micEnabled = false;
  bool _webcamEnabled = false;
  bool _clipboardEnabled = true;
  bool _hasCameraHardware;

  // Target Input & Dual Checkmarks
  InjaTargetVerification _target = const InjaTargetVerification();
  Timer? _resolveDebounce;

  // Peer Lists
  List<InjaPeerItem> _recentPeers;
  List<InjaPeerItem> _favoritePeers;
  List<InjaPeerItem> _accountDevices;
  List<InjaPeerItem> _lanPeers;

  // Updater & Settings
  InjaUpdateInfo? _updateInfo;
  InjaSettingsState _settings;
  bool _trayToastShownOnce = false;

  InjaAppController({
    InjaApiService? api,
    InjaLang initialLang = InjaLang.fa,
    ThemeMode initialThemeMode = ThemeMode.light,
    bool? isPortable,
    String myNumericId = '',
    String? myAliasPhraseFa,
    String myTempPassword = '',
    bool serviceReady = true,
    bool isLoggedIn = false,
    String? accessToken,
    String? userName,
    String? userEmail,
    bool hasCameraHardware = true,
    List<InjaPeerItem>? recentPeers,
    List<InjaPeerItem>? favoritePeers,
    List<InjaPeerItem>? accountDevices,
    List<InjaPeerItem>? lanPeers,
    InjaUpdateInfo? updateInfo,
    InjaSettingsState settings = const InjaSettingsState(),
    this.queryPeerOnlineOverride,
    this.onCreateDesktopShortcut,
    this.onConnectPeer,
    this.onPersistOption,
    this.onOpenExternalUrl,
    this.onHideToTray,
    this.onMinimizeWindow,
    this.onFullExit,
    this.onCleanRestart,
  })  : api = api ?? InjaApiService(),
        _lang = initialLang,
        _themeMode = initialThemeMode,
        _isPortable = isPortable ?? kInjaDeskIsPortable,
        _myNumericId = isValidRawNumericId(myNumericId)
            ? normalizeNumericId(myNumericId)
            : '',
        _myAliasPhraseFa = myAliasPhraseFa,
        _myTempPassword = myTempPassword.isNotEmpty
            ? myTempPassword
            : generateReadablePassword(),
        _serviceReady = serviceReady,
        _isLoggedIn = isLoggedIn && !(isPortable ?? kInjaDeskIsPortable),
        _accessToken = accessToken,
        _userName = userName,
        _userEmail = userEmail,
        _hasCameraHardware = hasCameraHardware,
        _recentPeers = List.of(recentPeers ?? const []),
        _favoritePeers = List.of(favoritePeers ?? const []),
        _accountDevices = List.of(accountDevices ?? const []),
        _lanPeers = List.of(lanPeers ?? const []),
        _updateInfo = updateInfo,
        _settings = settings {
    // Apply Always-Allow policies if configured, else Privacy-by-Default OFF
    _speakerEnabled = _settings.alwaysAllowSpeaker;
    _micEnabled = _settings.alwaysAllowMic;
    _webcamEnabled = _settings.alwaysAllowWebcam && _hasCameraHardware;
  }

  // Getters
  InjaLang get lang => _lang;
  InjaStrings get strings => InjaStrings(_lang);
  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;
  InjaMainViewMode get viewMode => _viewMode;
  InjaBottomTab get activeTab => _activeTab;
  bool get isPortable => _isPortable;
  bool get serviceReady => _serviceReady;

  String get myNumericId => _myNumericId;
  bool get isGeneratingId => _myNumericId.isEmpty;
  String get myFormattedId =>
      _myNumericId.isNotEmpty ? formatGroupedNumericId(_myNumericId) : '';
  String? get myVisibleAliasPhrase =>
      (_isLoggedIn && !_isPortable) ? _myAliasPhraseFa : null;
  String get myTempPassword => _myTempPassword;

  bool get isLoggedIn => _isLoggedIn && !_isPortable;
  String? get accessToken => _accessToken;
  String? get userName => _userName;
  String? get userEmail => _userEmail;

  bool get speakerEnabled => _speakerEnabled;
  bool get micEnabled => _micEnabled;
  bool get webcamEnabled => _webcamEnabled;
  bool get clipboardEnabled => _clipboardEnabled;
  bool get hasCameraHardware => _hasCameraHardware;

  InjaTargetVerification get target => _target;
  List<InjaPeerItem> get recentPeers => List.unmodifiable(_recentPeers);
  List<InjaPeerItem> get favoritePeers => List.unmodifiable(_favoritePeers);
  /// Account devices strictly excluding this current machine (Spec §7.4).
  List<InjaPeerItem> get accountDevices => List.unmodifiable(
        _accountDevices.where((d) =>
            normalizeNumericId(d.numericId) !=
            normalizeNumericId(_myNumericId)),
      );
  List<InjaPeerItem> get lanPeers => List.unmodifiable(_lanPeers);

  InjaUpdateInfo? get updateInfo => _updateInfo;
  bool get hasUpdateAvailable => _updateInfo?.hasNewerVersion == true;
  InjaSettingsState get settings => _settings;
  bool get trayToastShownOnce => _trayToastShownOnce;

  /// Readable 10-char password matching Spec §5.2 (`HM128 - GR569`, zero O/I/L).
  static String generateReadablePassword() {
    const letters = 'ABCDEFGHJKMNPQRSTUVWXYZ';
    const digits = '23456789';
    final rng = Random.secure();
    String chunk() {
      final l1 = letters[rng.nextInt(letters.length)];
      final l2 = letters[rng.nextInt(letters.length)];
      final d1 = digits[rng.nextInt(digits.length)];
      final d2 = digits[rng.nextInt(digits.length)];
      final d3 = digits[rng.nextInt(digits.length)];
      return '$l1$l2$d1$d2$d3';
    }
    return '${chunk()} - ${chunk()}';
  }

  void setLang(InjaLang next) {
    if (_lang == next) return;
    _lang = next;
    onPersistOption?.call('lang', next == InjaLang.fa ? 'fa' : 'en');
    notifyListeners();
  }

  void toggleLang() => setLang(_lang == InjaLang.fa ? InjaLang.en : InjaLang.fa);

  void toggleTheme() {
    _themeMode = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    onPersistOption?.call('theme', _themeMode == ThemeMode.dark ? 'dark' : 'light');
    notifyListeners();
  }

  void setViewMode(InjaMainViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    notifyListeners();
  }

  void setActiveTab(InjaBottomTab tab) {
    if (_activeTab == tab) return;
    _activeTab = tab;
    notifyListeners();
  }

  void updateMyIdentity({
    required String numericId,
    String? aliasPhraseFa,
    String? tempPassword,
    bool? serviceReady,
  }) {
    if (isValidRawNumericId(numericId)) {
      _myNumericId = normalizeNumericId(numericId);
    }
    if (aliasPhraseFa != null) _myAliasPhraseFa = aliasPhraseFa;
    if (tempPassword != null && tempPassword.isNotEmpty) {
      _myTempPassword = tempPassword;
    }
    if (serviceReady != null) _serviceReady = serviceReady;
    notifyListeners();
  }

  void refreshTempPassword([String? customPassword]) {
    _myTempPassword = (customPassword != null && customPassword.isNotEmpty)
        ? customPassword
        : generateReadablePassword();
    onPersistOption?.call('injadesk-ephemeral-password', _myTempPassword);
    notifyListeners();
  }

  void setAuthenticatedUser({
    required String token,
    required String name,
    required String email,
    String? aliasPhraseFa,
  }) {
    if (_isPortable) return;
    _isLoggedIn = true;
    _accessToken = token;
    _userName = name;
    _userEmail = email;
    if (aliasPhraseFa != null && aliasPhraseFa.isNotEmpty) {
      _myAliasPhraseFa = aliasPhraseFa;
    }
    notifyListeners();
  }

  void signOut() {
    _isLoggedIn = false;
    _accessToken = null;
    _userName = null;
    _userEmail = null;
    _accountDevices = [];
    notifyListeners();
  }

  /// Triggered instantly when `/api/heartbeat` returns `factory_reset: true`
  /// after the user revoked this device from `my.injadesk.com` (Spec §6.5).
  void performRemoteFactoryReset({required String newNumericId}) {
    _isLoggedIn = false;
    _accessToken = null;
    _userName = null;
    _userEmail = null;
    _myAliasPhraseFa = null;
    _accountDevices = [];
    _favoritePeers = [];
    _myNumericId = isValidRawNumericId(newNumericId)
        ? normalizeNumericId(newNumericId)
        : '';
    _myTempPassword = generateReadablePassword();
    onPersistOption?.call('injadesk-ephemeral-password', _myTempPassword);
    notifyListeners();
  }

  void setPrivacyControls({
    bool? speaker,
    bool? mic,
    bool? webcam,
    bool? clipboard,
    bool? hasCameraHardware,
  }) {
    if (hasCameraHardware != null) _hasCameraHardware = hasCameraHardware;
    if (speaker != null) {
      _speakerEnabled = speaker;
      onPersistOption?.call('enable-audio', speaker ? 'Y' : 'N');
    }
    if (mic != null) {
      _micEnabled = mic;
      onPersistOption?.call('injadesk-mic-enabled', mic ? 'Y' : 'N');
    }
    if (webcam != null) {
      _webcamEnabled = _hasCameraHardware ? webcam : false;
      onPersistOption?.call('injadesk-webcam-enabled', _webcamEnabled ? 'Y' : 'N');
    }
    if (clipboard != null) {
      _clipboardEnabled = clipboard;
      onPersistOption?.call('enable-clipboard', clipboard ? 'Y' : 'N');
    }
    notifyListeners();
  }

  /// Automatically resets speaker, mic, and webcam to OFF after a remote session ends (Spec §7.3).
  void resetMediaPrivacyOnSessionEnd() {
    _speakerEnabled = _settings.alwaysAllowSpeaker;
    _micEnabled = _settings.alwaysAllowMic;
    _webcamEnabled = _settings.alwaysAllowWebcam && _hasCameraHardware;
    onPersistOption?.call('enable-audio', _speakerEnabled ? 'Y' : 'N');
    onPersistOption?.call('injadesk-mic-enabled', _micEnabled ? 'Y' : 'N');
    onPersistOption?.call('injadesk-webcam-enabled', _webcamEnabled ? 'Y' : 'N');
    notifyListeners();
  }

  /// Real-time Target Input evaluator driving Dual Checkmarks (Spec §7.2).
  void onTargetInputChanged(String raw) {
    _resolveDebounce?.cancel();
    final trimmed = raw.trim();
    final kind = classifyTargetInput(trimmed);
    final tick1 = isTickOneGreen(trimmed);

    _target = InjaTargetVerification(
      rawInput: raw,
      kind: kind,
      tick1ValidStructure: tick1,
      tick2CheckingOnline: tick1,
      tick2Online: false,
      resolvedNumericId: kind == TargetInputKind.numericValid10 ||
              kind == TargetInputKind.numericValidVanity
          ? normalizeNumericId(trimmed)
          : null,
    );
    notifyListeners();

    if (!tick1) return;

    _resolveDebounce = Timer(const Duration(milliseconds: 300), () async {
      await _verifyTargetOnline(trimmed, kind);
    });
  }

  Future<void> _verifyTargetOnline(String query, TargetInputKind kind) async {
    String? resolvedId = (kind == TargetInputKind.numericValid10 ||
            kind == TargetInputKind.numericValidVanity)
        ? normalizeNumericId(query)
        : null;
    bool online = false;
    String? hint;

    try {
      if (queryPeerOnlineOverride != null && resolvedId != null) {
        online = await queryPeerOnlineOverride!(resolvedId);
      } else {
        final res = await api.resolveTarget(query, bearerToken: _accessToken);
        if (res != null && res.valid) {
          resolvedId = res.numericId.isNotEmpty ? res.numericId : resolvedId;
          online = res.isOnline;
          hint = res.deviceName ?? (!res.isGuest ? res.aliasPhraseFa : null);
          if (!online && resolvedId != null && queryPeerOnlineOverride != null) {
            online = await queryPeerOnlineOverride!(resolvedId);
          }
        }
      }
    } catch (_) {
      online = false;
    }

    // Discard stale async results if user already kept typing
    if (_target.rawInput.trim() != query) return;

    _target = InjaTargetVerification(
      rawInput: _target.rawInput,
      kind: kind,
      tick1ValidStructure: true,
      tick2CheckingOnline: false,
      tick2Online: online,
      resolvedNumericId: resolvedId,
      resolvedDisplayHint: hint,
    );
    notifyListeners();
  }

  void addOrUpdateFavorite(
    InjaPeerItem peer, {
    required String customName,
    bool createDesktopShortcut = false,
  }) {
    final updated = peer.copyWith(
      customName: customName.trim(),
      isFavorite: true,
    );
    _favoritePeers.removeWhere((p) => p.numericId == peer.numericId);
    _favoritePeers.insert(0, updated);
    _recentPeers = _recentPeers
        .map((p) => p.numericId == peer.numericId ? updated : p)
        .toList();
    if (createDesktopShortcut) {
      onCreateDesktopShortcut?.call(updated);
    }
    notifyListeners();
  }

  void removeFavorite(String numericId) {
    _favoritePeers.removeWhere((p) => p.numericId == numericId);
    _recentPeers = _recentPeers
        .map((p) => p.numericId == numericId ? p.copyWith(isFavorite: false) : p)
        .toList();
    notifyListeners();
  }

  void setRecentPeers(List<InjaPeerItem> peers) {
    _recentPeers = List.of(peers);
    notifyListeners();
  }

  void setLanPeers(List<InjaPeerItem> peers) {
    _lanPeers = List.of(peers);
    notifyListeners();
  }

  void setAccountDevices(List<InjaPeerItem> devices) {
    _accountDevices = List.of(devices);
    notifyListeners();
  }

  void updateSettings(InjaSettingsState next) {
    _settings = next;
    onPersistOption?.call('injadesk-auto-record', next.autoRecordSessions ? 'Y' : 'N');
    onPersistOption?.call('injadesk-lock-on-disconnect', next.lockWindowsOnDisconnect ? 'Y' : 'N');
    onPersistOption?.call('injadesk-always-allow-audio', next.alwaysAllowSpeaker ? 'Y' : 'N');
    onPersistOption?.call('injadesk-always-allow-mic', next.alwaysAllowMic ? 'Y' : 'N');
    onPersistOption?.call('injadesk-always-allow-webcam', next.alwaysAllowWebcam ? 'Y' : 'N');
    onPersistOption?.call('injadesk-crash-telemetry', next.crashTelemetryEnabled ? 'Y' : 'N');
    onPersistOption?.call('injadesk-iran-vpn-bypass', next.iranVpnBypassEnabled ? 'Y' : 'N');
    notifyListeners();
  }

  void setUpdateInfo(InjaUpdateInfo? info) {
    _updateInfo = info;
    notifyListeners();
  }

  /// Marks one-time Windows 11 respectful close-to-tray toast as displayed.
  bool consumeOneTimeTrayToast() {
    if (_trayToastShownOnce) return false;
    _trayToastShownOnce = true;
    onPersistOption?.call('injadesk-tray-toast-shown', 'Y');
    return true;
  }

  /// Fetches live identity, account devices (if authenticated), and latest release metadata.
  Future<InjaAllocatedIdentity?> bootstrapFromServer({required String deviceFingerprint}) async {
    InjaAllocatedIdentity? allocated;
    try {
      allocated = await api.allocateIdentity(
        deviceFingerprint: deviceFingerprint,
        isEphemeralPortable: _isPortable,
        bearerToken: _accessToken,
        existingId: _myNumericId,
      );
      if (allocated != null && isValidRawNumericId(allocated.numericId)) {
        _myNumericId = normalizeNumericId(allocated.numericId);
        if (allocated.aliasPhraseFa != null && allocated.aliasPhraseFa!.isNotEmpty) {
          _myAliasPhraseFa = allocated.aliasPhraseFa;
        }
      }
    } catch (_) {}

    try {
      final upd = await api.checkUpdate(platform: 'windows');
      if (upd != null) _updateInfo = upd;
    } catch (_) {}

    if (isLoggedIn && _accessToken != null) {
      try {
        _accountDevices = await api.fetchAccountDevices(_accessToken!);
      } catch (_) {}
    }
    notifyListeners();
    return allocated;
  }

  @override
  void dispose() {
    _resolveDebounce?.cancel();
    super.dispose();
  }
}
