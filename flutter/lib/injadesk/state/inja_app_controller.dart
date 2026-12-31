import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/features.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:flutter_hbb/injadesk/version.dart';

enum InjaBottomTab { recent, favorites, myDevices, lan }

enum InjaMainViewMode { home, settings }

/// All supported duration units for Timed Password Lock (from 01 minute up to 99 years).
enum InjaLockTimeUnit { minute, hour, day, week, month, year }

/// Dual-checkmark live verification status for Target Input Box (Spec §7.2).
///
/// Tick #1 (`tick1ValidStructure`) turns green ONLY after BOTH local Damm
/// validation AND authoritative server allocation check (`/api/v1/identity/resolve`
/// returning `found: true`) succeed — unallocated random codes stay rejected.
class InjaTargetVerification {
  final String rawInput;
  final TargetInputKind kind;
  final bool tick1ValidStructure;
  final bool tick1CheckingServer;
  final bool tick1ServerRejected;
  final bool tick1NetworkError;
  final bool tick2CheckingOnline;
  final bool tick2Checked;
  final bool tick2Online;
  final String? resolvedNumericId;
  final String? resolvedDisplayHint;

  const InjaTargetVerification({
    this.rawInput = '',
    this.kind = TargetInputKind.empty,
    this.tick1ValidStructure = false,
    this.tick1CheckingServer = false,
    this.tick1ServerRejected = false,
    this.tick1NetworkError = false,
    this.tick2CheckingOnline = false,
    this.tick2Checked = false,
    this.tick2Online = false,
    this.resolvedNumericId,
    this.resolvedDisplayHint,
  });

  bool get isCodeInvalid =>
      kind == TargetInputKind.numericInvalid || tick1ServerRejected;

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
  static const Duration updatePromptCooldown = Duration(days: 3);

  final InjaApiService api;
  final Future<InjaResolvedTarget?> Function(String query)? resolveTargetOverride;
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
  bool _isVanityPaid;
  String _myTempPassword;
  bool _serviceReady;
  String _deviceUuid = '';

  // Timed Password Lock (01..99 minutes..years)
  DateTime? _passwordLockUntil;
  int _passwordLockAmount = 1;
  InjaLockTimeUnit _passwordLockUnit = InjaLockTimeUnit.hour;
  Timer? _passwordLockExpiryTimer;

  // Auth Profile
  bool _isLoggedIn;
  String? _accessToken;
  String? _userName;
  String? _userEmail;

  // Account-bound Custom Remote Password (kept active alongside temporary password)
  bool _customPasswordEnabled;
  int _customPasswordVersion;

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
  DateTime? _lastUpdatePromptAt;
  InjaSettingsState _settings;
  bool _trayToastShownOnce = false;

  InjaAppController({
    InjaApiService? api,
    InjaLang initialLang = InjaLang.fa,
    ThemeMode initialThemeMode = ThemeMode.light,
    bool? isPortable,
    String myNumericId = '',
    String? myAliasPhraseFa,
    bool isVanityPaid = false,
    String myTempPassword = '',
    DateTime? passwordLockUntil,
    int passwordLockAmount = 1,
    InjaLockTimeUnit passwordLockUnit = InjaLockTimeUnit.hour,
    DateTime? lastUpdatePromptAt,
    bool serviceReady = true,
    bool isLoggedIn = false,
    String? accessToken,
    String? userName,
    String? userEmail,
    bool customPasswordEnabled = false,
    int customPasswordVersion = 0,
    bool hasCameraHardware = true,
    List<InjaPeerItem>? recentPeers,
    List<InjaPeerItem>? favoritePeers,
    List<InjaPeerItem>? accountDevices,
    List<InjaPeerItem>? lanPeers,
    InjaUpdateInfo? updateInfo,
    InjaSettingsState settings = const InjaSettingsState(),
    this.resolveTargetOverride,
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
        _isVanityPaid = isVanityPaid,
        _myTempPassword = myTempPassword.isNotEmpty
            ? myTempPassword
            : generateReadablePassword(),
        _passwordLockUntil = passwordLockUntil,
        _passwordLockAmount = passwordLockAmount.clamp(1, 99),
        _passwordLockUnit = passwordLockUnit,
        _lastUpdatePromptAt = lastUpdatePromptAt,
        _serviceReady = serviceReady,
        _isLoggedIn = isLoggedIn && !(isPortable ?? kInjaDeskIsPortable),
        _accessToken = accessToken,
        _userName = userName,
        _userEmail = userEmail,
        _customPasswordEnabled = customPasswordEnabled &&
            isLoggedIn &&
            !(isPortable ?? kInjaDeskIsPortable),
        _customPasswordVersion = customPasswordVersion,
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

    // Immediately enforce expiration if a saved password lock already elapsed while app was closed
    if (_passwordLockUntil != null && !DateTime.now().isBefore(_passwordLockUntil!)) {
      _passwordLockUntil = null;
      _myTempPassword = generateReadablePassword();
      onPersistOption?.call('injadesk-password-lock-until', '');
      onPersistOption?.call('injadesk-ephemeral-password', _myTempPassword);
    } else if (_passwordLockUntil != null) {
      _ensurePasswordLockTimer();
    }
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
  String get deviceUuid => _deviceUuid;

  String get myNumericId => _myNumericId;
  bool get isGeneratingId => _myNumericId.isEmpty;
  String get myFormattedId =>
      _myNumericId.isNotEmpty ? formatGroupedNumericId(_myNumericId) : '';
  bool get isVanityPaid => _isVanityPaid;
  String? get myVisibleAliasPhrase {
    if (!InjaFeatures.phraseAliasEnabled) return null; // SUSPENDED_PHRASE_ALIAS
    if (!_isLoggedIn || _isPortable) return null;
    final raw = _myAliasPhraseFa;
    if (raw == null || raw.trim().isEmpty) return null;
    return formatAliasPhraseForDisplay(raw, isVanityPaid: _isVanityPaid);
  }

  String get myTempPassword => _myTempPassword;
  bool get isPasswordLocked =>
      _passwordLockUntil != null && _passwordLockUntil!.isAfter(DateTime.now());
  DateTime? get passwordLockUntil => isPasswordLocked ? _passwordLockUntil : null;
  int get passwordLockAmount => _passwordLockAmount;
  InjaLockTimeUnit get passwordLockUnit => _passwordLockUnit;

  bool get isLoggedIn => _isLoggedIn && !_isPortable;
  String? get accessToken => _accessToken;
  String? get userName => _userName;
  String? get userEmail => _userEmail;
  bool get customPasswordEnabled => _customPasswordEnabled && isLoggedIn;
  int get customPasswordVersion => _customPasswordVersion;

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
  DateTime? get lastUpdatePromptAt => _lastUpdatePromptAt;
  InjaSettingsState get settings => _settings;
  bool get trayToastShownOnce => _trayToastShownOnce;

  /// True when an update is available AND at least 3 full days (72h) have passed
  /// since the last automatic update dialog or System Tray popup.
  bool shouldShowUpdatePromptNow({DateTime? now}) {
    if (!hasUpdateAvailable) return false;
    if (_lastUpdatePromptAt == null) return true;
    final ref = now ?? DateTime.now();
    return ref.difference(_lastUpdatePromptAt!) >= updatePromptCooldown;
  }

  /// Persists the timestamp of the latest update prompt/popup to enforce 3-day cadence.
  void markUpdatePromptShown({DateTime? now}) {
    _lastUpdatePromptAt = now ?? DateTime.now();
    onPersistOption?.call(
      'injadesk-update-prompt-last-ts',
      _lastUpdatePromptAt!.millisecondsSinceEpoch.toString(),
    );
  }

  /// Computes expiration timestamp for `amount` (01..99) of [unit] from [from].
  static DateTime computeLockExpiry({
    required int amount,
    required InjaLockTimeUnit unit,
    DateTime? from,
  }) {
    final base = from ?? DateTime.now();
    final n = amount.clamp(1, 99);
    switch (unit) {
      case InjaLockTimeUnit.minute:
        return base.add(Duration(minutes: n));
      case InjaLockTimeUnit.hour:
        return base.add(Duration(hours: n));
      case InjaLockTimeUnit.day:
        return base.add(Duration(days: n));
      case InjaLockTimeUnit.week:
        return base.add(Duration(days: n * 7));
      case InjaLockTimeUnit.month:
        return DateTime(
          base.year,
          base.month + n,
          base.day,
          base.hour,
          base.minute,
          base.second,
        );
      case InjaLockTimeUnit.year:
        return DateTime(
          base.year + n,
          base.month,
          base.day,
          base.hour,
          base.minute,
          base.second,
        );
    }
  }

  /// Parses persisted unit name safely back to [InjaLockTimeUnit].
  static InjaLockTimeUnit parseLockTimeUnit(String raw) {
    for (final u in InjaLockTimeUnit.values) {
      if (u.name == raw.trim().toLowerCase()) return u;
    }
    return InjaLockTimeUnit.hour;
  }

  void _ensurePasswordLockTimer() {
    _passwordLockExpiryTimer?.cancel();
    if (_passwordLockUntil == null) return;
    _passwordLockExpiryTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => checkPasswordLockExpiry(),
    );
  }

  /// Locks temporary password for [amount] (`01..99`) × [unit] (`minute..year`).
  /// Disables manual refresh until unlocked or expired.
  void lockPasswordFor({
    required int amount,
    required InjaLockTimeUnit unit,
    DateTime? now,
  }) {
    final clamped = amount.clamp(1, 99);
    _passwordLockAmount = clamped;
    _passwordLockUnit = unit;
    _passwordLockUntil = computeLockExpiry(amount: clamped, unit: unit, from: now);
    onPersistOption?.call(
      'injadesk-password-lock-until',
      _passwordLockUntil!.millisecondsSinceEpoch.toString(),
    );
    onPersistOption?.call('injadesk-password-lock-amount', clamped.toString());
    onPersistOption?.call('injadesk-password-lock-unit', unit.name);
    onPersistOption?.call('injadesk-ephemeral-password', _myTempPassword);
    _ensurePasswordLockTimer();
    notifyListeners();
  }

  /// Unlocks temporary password immediately (optionally rotating to a fresh password).
  void unlockPassword({bool regenerateNow = false}) {
    _passwordLockUntil = null;
    _passwordLockExpiryTimer?.cancel();
    _passwordLockExpiryTimer = null;
    onPersistOption?.call('injadesk-password-lock-until', '');
    if (regenerateNow) {
      _myTempPassword = generateReadablePassword();
      onPersistOption?.call('injadesk-ephemeral-password', _myTempPassword);
    }
    notifyListeners();
  }

  /// Checks whether the timed password lock has expired; if so, automatically
  /// unlocks and rotates to a fresh random temporary password.
  bool checkPasswordLockExpiry({DateTime? now}) {
    if (_passwordLockUntil == null) return false;
    final ref = now ?? DateTime.now();
    if (!ref.isBefore(_passwordLockUntil!)) {
      unlockPassword(regenerateNow: true);
      return true;
    }
    return false;
  }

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
    bool? isVanityPaid,
    String? tempPassword,
    bool? serviceReady,
  }) {
    if (isValidRawNumericId(numericId)) {
      _myNumericId = normalizeNumericId(numericId);
    }
    if (aliasPhraseFa != null) _myAliasPhraseFa = aliasPhraseFa;
    if (isVanityPaid != null) _isVanityPaid = isVanityPaid;
    if (tempPassword != null && tempPassword.isNotEmpty) {
      _myTempPassword = tempPassword;
    }
    if (serviceReady != null) _serviceReady = serviceReady;
    notifyListeners();
  }

  void refreshTempPassword([String? customPassword, bool force = false]) {
    if (!force && isPasswordLocked) return;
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
    bool? isVanityPaid,
  }) {
    if (_isPortable) return;
    _isLoggedIn = true;
    _accessToken = token;
    _userName = name;
    _userEmail = email;
    if (aliasPhraseFa != null && aliasPhraseFa.isNotEmpty) {
      _myAliasPhraseFa = aliasPhraseFa;
    }
    if (isVanityPaid != null) {
      _isVanityPaid = isVanityPaid;
    }
    notifyListeners();
  }

  void setCustomPasswordState({required bool enabled, int? version}) {
    final effectiveEnabled = enabled && isLoggedIn;
    final nextVersion = version ?? _customPasswordVersion;
    if (_customPasswordEnabled == effectiveEnabled &&
        _customPasswordVersion == nextVersion) {
      return;
    }
    _customPasswordEnabled = effectiveEnabled;
    _customPasswordVersion = nextVersion;
    onPersistOption?.call(
      'injadesk-custom-password-enabled',
      effectiveEnabled ? 'Y' : 'N',
    );
    onPersistOption?.call(
      'injadesk-custom-password-version',
      nextVersion.toString(),
    );
    notifyListeners();
  }

  void signOut() {
    _isLoggedIn = false;
    _accessToken = null;
    _userName = null;
    _userEmail = null;
    _customPasswordEnabled = false;
    _customPasswordVersion = 0;
    _accountDevices = [];
    onPersistOption?.call('injadesk-custom-password-enabled', 'N');
    onPersistOption?.call('injadesk-custom-password-version', '0');
    notifyListeners();
  }

  /// Triggered instantly when `/api/heartbeat` returns `factory_reset: true`
  /// after the user revoked this device from `my.injadesk.com` (Spec §6.5).
  void performRemoteFactoryReset({required String newNumericId}) {
    _isLoggedIn = false;
    _accessToken = null;
    _userName = null;
    _userEmail = null;
    _customPasswordEnabled = false;
    _customPasswordVersion = 0;
    _myAliasPhraseFa = null;
    _isVanityPaid = false;
    _accountDevices = [];
    _favoritePeers = [];
    _myNumericId = isValidRawNumericId(newNumericId)
        ? normalizeNumericId(newNumericId)
        : '';
    _passwordLockUntil = null;
    _passwordLockExpiryTimer?.cancel();
    _passwordLockExpiryTimer = null;
    _myTempPassword = generateReadablePassword();
    onPersistOption?.call('injadesk-password-lock-until', '');
    onPersistOption?.call('injadesk-ephemeral-password', _myTempPassword);
    onPersistOption?.call('injadesk-custom-password-enabled', 'N');
    onPersistOption?.call('injadesk-custom-password-version', '0');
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
  ///
  /// Local Damm checksum rejects malformed codes immediately, while well-formed
  /// 10-digit codes enter a server-checking state and ONLY turn green once
  /// `/api/v1/identity/resolve` confirms the code was genuinely allocated.
  void onTargetInputChanged(String raw) {
    _resolveDebounce?.cancel();
    final trimmed = raw.trim();
    final kind = classifyTargetInput(trimmed);
    final localPass = isTickOneGreen(trimmed);

    _target = InjaTargetVerification(
      rawInput: raw,
      kind: kind,
      tick1ValidStructure: false,
      tick1CheckingServer: localPass,
      tick1ServerRejected: false,
      tick1NetworkError: false,
      tick2CheckingOnline: false,
      tick2Checked: false,
      tick2Online: false,
      resolvedNumericId: null,
    );
    notifyListeners();

    if (!localPass) return;

    _resolveDebounce = Timer(const Duration(milliseconds: 250), () async {
      await _verifyTargetOnline(trimmed, kind);
    });
  }

  bool _apiConfirmedOnline = false;

  /// Silently re-checks the typed target against the server heartbeat registry
  /// so a stale or missing `hbbs` answer can never pin a live peer to offline.
  Future<void> refreshTargetPresence() async {
    final query = _target.rawInput.trim();
    if (!_target.tick1ValidStructure || query.isEmpty) return;
    if (resolveTargetOverride != null) return;
    final res = await api.resolveTarget(query, bearerToken: _accessToken);
    if (res == null || !res.valid || _target.rawInput.trim() != query) return;
    _apiConfirmedOnline = res.isOnline;
    if (res.isOnline && !_target.tick2Online) {
      applyLiveOnlineStates(
        onlines: {normalizeNumericId(res.numericId)},
        offlines: const {},
      );
    }
  }

  Future<void> _verifyTargetOnline(String query, TargetInputKind kind) async {
    String? fallbackId = (kind == TargetInputKind.numericValid10 ||
            kind == TargetInputKind.numericValidVanity)
        ? normalizeNumericId(query)
        : null;

    InjaResolvedTarget? res;
    bool networkFailed = false;

    try {
      if (resolveTargetOverride != null) {
        res = await resolveTargetOverride!(query);
      } else {
        res = await api.resolveTarget(query, bearerToken: _accessToken);
      }
      if (res == null) {
        networkFailed = true;
      }
    } catch (_) {
      networkFailed = true;
    }

    // Discard stale async results if user already kept typing
    if (_target.rawInput.trim() != query) return;

    if (networkFailed || res == null) {
      _target = InjaTargetVerification(
        rawInput: _target.rawInput,
        kind: kind,
        tick1ValidStructure: false,
        tick1CheckingServer: false,
        tick1ServerRejected: false,
        tick1NetworkError: true,
        tick2CheckingOnline: false,
        tick2Checked: false,
        tick2Online: false,
        resolvedNumericId: null,
      );
      notifyListeners();
      return;
    }

    if (!res.valid) {
      // Server confirmed this code has NOT been generated/allocated to any user
      _target = InjaTargetVerification(
        rawInput: _target.rawInput,
        kind: kind,
        tick1ValidStructure: false,
        tick1CheckingServer: false,
        tick1ServerRejected: true,
        tick1NetworkError: false,
        tick2CheckingOnline: false,
        tick2Checked: false,
        tick2Online: false,
        resolvedNumericId: null,
      );
      notifyListeners();
      return;
    }

    final resolvedId = res.numericId.isNotEmpty ? res.numericId : fallbackId;
    var online = res.isOnline;
    _apiConfirmedOnline = res.isOnline;
    if (!online && resolvedId != null && queryPeerOnlineOverride != null) {
      try {
        online = await queryPeerOnlineOverride!(resolvedId);
      } catch (_) {}
      if (_target.rawInput.trim() != query) return;
    }

    final hint = res.deviceName ??
        (InjaFeatures.phraseAliasEnabled && !res.isGuest
            ? res.aliasPhraseFa
            : null);

    _target = InjaTargetVerification(
      rawInput: _target.rawInput,
      kind: kind,
      tick1ValidStructure: true,
      tick1CheckingServer: false,
      tick1ServerRejected: false,
      tick1NetworkError: false,
      tick2CheckingOnline: false,
      tick2Checked: true,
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

  /// Records or promotes a peer in the Recent list right when connecting so
  /// live green/red `hbbs` online indicators immediately track it.
  void recordConnectedPeer(String numericId, {String? customName}) {
    final norm = normalizeNumericId(numericId);
    if (!isValidRawNumericId(norm)) return;

    final favIdx = _favoritePeers.indexWhere(
      (p) => normalizeNumericId(p.numericId) == norm,
    );
    final recIdx = _recentPeers.indexWhere(
      (p) => normalizeNumericId(p.numericId) == norm,
    );
    final existing = favIdx >= 0
        ? _favoritePeers[favIdx]
        : (recIdx >= 0 ? _recentPeers[recIdx] : null);
    final trimmedName = customName?.trim();
    final effectiveName =
        (existing?.customName != null && existing!.customName!.trim().isNotEmpty)
            ? existing.customName
            : (trimmedName != null &&
                    trimmedName.isNotEmpty &&
                    normalizeNumericId(trimmedName) != norm
                ? trimmedName
                : null);

    final entry = InjaPeerItem(
      numericId: norm,
      formattedId: formatGroupedNumericId(norm),
      customName: effectiveName,
      aliasPhraseFa: existing?.aliasPhraseFa,
      isGuest: existing?.isGuest ?? false,
      isOnline: existing?.isOnline ?? true,
      isFavorite: existing?.isFavorite ?? (favIdx >= 0),
      osName: existing?.osName ?? 'Windows',
    );
    _recentPeers.removeWhere((p) => normalizeNumericId(p.numericId) == norm);
    _recentPeers.insert(0, entry);
    if (_recentPeers.length > 24) {
      _recentPeers = _recentPeers.sublist(0, 24);
    }
    notifyListeners();
  }

  /// Collects all visible/tracked numeric peer IDs (typed target + Recent +
  /// Favorites + My Devices) for a single zero-overhead `hbbs` RAM bitmask query.
  List<String> collectTrackedPeerIds() {
    final ids = <String>{};
    if (_target.tick1ValidStructure && _target.resolvedNumericId != null) {
      final norm = normalizeNumericId(_target.resolvedNumericId!);
      if (norm.isNotEmpty) ids.add(norm);
    }
    for (final list in [_recentPeers, _favoritePeers, _accountDevices]) {
      for (final p in list) {
        final norm = normalizeNumericId(p.numericId);
        if (norm.isNotEmpty && norm != normalizeNumericId(_myNumericId)) {
          ids.add(norm);
        }
      }
    }
    return ids.toList(growable: false);
  }

  /// Applies real-time online/offline results from `hbbs` (`callback_query_onlines`)
  /// across the typed target box and all peer lists; notifies listeners only on actual changes.
  void applyLiveOnlineStates({
    required Set<String> onlines,
    required Set<String> offlines,
  }) {
    final normOn = onlines
        .map(normalizeNumericId)
        .where((id) => id.isNotEmpty)
        .toSet();
    final normOff = offlines
        .map(normalizeNumericId)
        .where((id) => id.isNotEmpty)
        .toSet();
    if (normOn.isEmpty && normOff.isEmpty) return;

    var changed = false;

    if (_target.tick1ValidStructure && _target.resolvedNumericId != null) {
      final targetNorm = normalizeNumericId(_target.resolvedNumericId!);
      if (normOn.contains(targetNorm)) {
        if (!_target.tick2Online ||
            !_target.tick2Checked ||
            _target.tick2CheckingOnline) {
          _target = InjaTargetVerification(
            rawInput: _target.rawInput,
            kind: _target.kind,
            tick1ValidStructure: _target.tick1ValidStructure,
            tick1CheckingServer: false,
            tick1ServerRejected: false,
            tick1NetworkError: false,
            tick2CheckingOnline: false,
            tick2Checked: true,
            tick2Online: true,
            resolvedNumericId: _target.resolvedNumericId,
            resolvedDisplayHint: _target.resolvedDisplayHint,
          );
          changed = true;
        }
      } else if (normOff.contains(targetNorm) && !_apiConfirmedOnline) {
        if (_target.tick2Online ||
            !_target.tick2Checked ||
            _target.tick2CheckingOnline) {
          _target = InjaTargetVerification(
            rawInput: _target.rawInput,
            kind: _target.kind,
            tick1ValidStructure: _target.tick1ValidStructure,
            tick1CheckingServer: false,
            tick1ServerRejected: false,
            tick1NetworkError: false,
            tick2CheckingOnline: false,
            tick2Checked: true,
            tick2Online: false,
            resolvedNumericId: _target.resolvedNumericId,
            resolvedDisplayHint: _target.resolvedDisplayHint,
          );
          changed = true;
        }
      }
    }

    List<InjaPeerItem> updateList(List<InjaPeerItem> source) {
      var listChanged = false;
      final out = <InjaPeerItem>[];
      for (final item in source) {
        final norm = normalizeNumericId(item.numericId);
        if (normOn.contains(norm) && !item.isOnline) {
          out.add(item.copyWith(isOnline: true));
          listChanged = true;
        } else if (normOff.contains(norm) && item.isOnline) {
          out.add(item.copyWith(isOnline: false));
          listChanged = true;
        } else {
          out.add(item);
        }
      }
      if (listChanged) changed = true;
      return listChanged ? out : source;
    }

    _recentPeers = updateList(_recentPeers);
    _favoritePeers = updateList(_favoritePeers);
    _accountDevices = updateList(_accountDevices);

    if (changed) {
      notifyListeners();
    }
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
    _deviceUuid = deviceFingerprint;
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
        _isVanityPaid = allocated.isVanityPaid;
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
        _accountDevices = await api.fetchAccountDevices(
          _accessToken!,
          deviceUuid: deviceFingerprint,
        );
      } catch (_) {}
      try {
        final pwStatus = await api.fetchCustomPasswordStatus(
          bearerToken: _accessToken!,
          deviceUuid: deviceFingerprint,
        );
        if (pwStatus != null) {
          _customPasswordEnabled = pwStatus.enabled;
          _customPasswordVersion = pwStatus.version;
          onPersistOption?.call(
            'injadesk-custom-password-enabled',
            pwStatus.enabled ? 'Y' : 'N',
          );
          onPersistOption?.call(
            'injadesk-custom-password-version',
            pwStatus.version.toString(),
          );
        }
      } catch (_) {}
    }
    notifyListeners();
    return allocated;
  }

  @override
  void dispose() {
    _resolveDebounce?.cancel();
    _passwordLockExpiryTimer?.cancel();
    super.dispose();
  }
}
