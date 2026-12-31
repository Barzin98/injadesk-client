import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/injadesk/features.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/settings/inja_settings_view.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:flutter_hbb/injadesk/version.dart';
import 'package:flutter_hbb/injadesk/widgets/inja_password_lock_dialog.dart';
import 'package:flutter_hbb/injadesk/widgets/inja_quick_share_dialog.dart';
import 'package:flutter_hbb/injadesk/widgets/inja_update_dialog.dart';
import 'package:flutter_hbb/injadesk/widgets/inja_window_controls.dart';

/// Main Desktop Window UI for inJaDesk v2.0 (ADR-024):
/// - Dual-tone redesigned hero cards: Indigo-Violet Identity Card (Design #3) + Sky-Cyan Target Card (Design #1)
/// - Quick Share Modal (QR code + Email with QR + SMS text, 10/year free cap)
/// - Timed Password Lock (01..99 minutes..years with auto-reset & disabled refresh while locked)
/// - 4 custom window controls, Privacy-by-Default strip, 4 bottom tabs, and transparent In-App Auto-Updater
class InjaMainWindow extends StatefulWidget {
  final InjaAppController controller;
  final Widget Function(Widget child)? titleBarWrapper;
  final VoidCallback? onOpenLoginModal;
  final Future<void> Function()? onOpenMyPanelSso;
  final VoidCallback? onOpenLegacyExpertSettings;
  final Future<String?> Function(String currentDir)? onPickDirectory;
  final Future<void> Function(InjaUpdateInfo info)? onStartAutoUpdate;
  final Future<bool> Function(String password)? onApplyLocalPermanentPassword;
  final Future<void> Function()? onClearLocalPermanentPassword;
  final bool showWindowControls;

  const InjaMainWindow({
    super.key,
    required this.controller,
    this.titleBarWrapper,
    this.onOpenLoginModal,
    this.onOpenMyPanelSso,
    this.onOpenLegacyExpertSettings,
    this.onPickDirectory,
    this.onStartAutoUpdate,
    this.onApplyLocalPermanentPassword,
    this.onClearLocalPermanentPassword,
    this.showWindowControls = true,
  });

  @override
  State<InjaMainWindow> createState() => _InjaMainWindowState();
}

class _InjaMainWindowState extends State<InjaMainWindow>
    with SingleTickerProviderStateMixin {
  final TextEditingController _targetCtrl = TextEditingController();
  late final AnimationController _pulseCtrl;

  InjaAppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _syncPulseAnimation();
    c.addListener(_syncPulseAnimation);
  }

  void _syncPulseAnimation() {
    if (c.hasUpdateAvailable) {
      if (!_pulseCtrl.isAnimating) {
        _pulseCtrl.repeat(reverse: true);
      }
    } else if (_pulseCtrl.isAnimating) {
      _pulseCtrl.stop();
    }
  }

  @override
  void dispose() {
    c.removeListener(_syncPulseAnimation);
    _pulseCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  void _copyWithSnack(BuildContext context, String value, String feedback) {
    Clipboard.setData(ClipboardData(text: value));
    final p = InjaTheme.paletteOf(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          backgroundColor: p.violet,
          content: Text(
            feedback,
            style: const TextStyle(
              fontFamily: InjaTheme.fontFamilyFa,
              fontSize: 12.5,
              color: Colors.white,
            ),
          ),
        ),
      );
  }

  Future<void> _handlePrivacyToggle(
    BuildContext context, {
    required String sensor,
    required bool currentlyEnabled,
  }) async {
    final s = c.strings;
    final p = InjaTheme.paletteOf(context);
    final isFa = c.lang == InjaLang.fa;

    if (sensor == 'speaker') {
      c.setPrivacyControls(speaker: !currentlyEnabled);
      return;
    }
    if (sensor == 'clipboard') {
      c.setPrivacyControls(clipboard: !currentlyEnabled);
      return;
    }

    // Webcam hardware check before enabling (Spec §7.3)
    if (sensor == 'webcam' && !currentlyEnabled && !c.hasCameraHardware) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: p.amber,
            content: Text(
              s.t('privacy_no_camera'),
              style: const TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12.5,
                color: Colors.black87,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      return;
    }

    // Turning OFF is instant; turning ON Microphone or Webcam requires explicit confirmation
    if (currentlyEnabled) {
      if (sensor == 'mic') c.setPrivacyControls(mic: false);
      if (sensor == 'webcam') c.setPrivacyControls(webcam: false);
      return;
    }

    final confirmMsg =
        sensor == 'mic' ? s.t('privacy_confirm_mic') : s.t('privacy_confirm_webcam');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: s.direction,
        child: AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: p.violet.withOpacity(0.4)),
          ),
          title: Row(
            children: [
              Icon(
                sensor == 'mic' ? Icons.mic_rounded : Icons.videocam_rounded,
                color: p.violet,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.t('privacy_confirm_title'),
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: p.fg,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            confirmMsg,
            style: TextStyle(
              fontFamily: InjaTheme.fontFamilyFa,
              fontSize: 13,
              color: p.fgSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(isFa ? 'انصراف' : 'Cancel'),
            ),
            FilledButton(
              key: ValueKey('privacy_confirm_${sensor}_yes'),
              style: FilledButton.styleFrom(backgroundColor: p.violet),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(isFa ? 'بله، فعال شود' : 'Enable'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      if (sensor == 'mic') c.setPrivacyControls(mic: true);
      if (sensor == 'webcam') c.setPrivacyControls(webcam: true);
    }
  }

  Future<void> _showFavoriteDialog(BuildContext context, InjaPeerItem peer) async {
    final s = c.strings;
    final p = InjaTheme.paletteOf(context);
    final result = await showDialog<({String name, bool createShortcut})>(
      context: context,
      builder: (_) => _FavoritePeerDialog(
        peer: peer,
        strings: s,
        palette: p,
        isFa: c.lang == InjaLang.fa,
      ),
    );
    if (result != null) {
      c.addOrUpdateFavorite(
        peer,
        customName: result.name.isNotEmpty ? result.name : peer.smartTitle,
        createDesktopShortcut: result.createShortcut,
      );
    }
  }

  void _openQuickShareDialog(BuildContext context) {
    if (c.isGeneratingId) return;
    showDialog<void>(
      context: context,
      builder: (_) => InjaQuickShareDialog(
        controller: c,
        onRequestLogin: widget.onOpenLoginModal,
      ),
    );
  }

  void _openPasswordLockDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => InjaPasswordLockDialog(controller: c),
    );
  }

  Future<void> _pasteTargetFromClipboard(BuildContext context) async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final raw = data?.text?.trim() ?? '';
      if (raw.isEmpty) return;
      final pasted = InjaFeatures.phraseAliasEnabled
          ? raw
          : formatCappedTenDigitPairs(raw);
      if (pasted.isEmpty) return;
      _targetCtrl.text = pasted;
      _targetCtrl.selection = TextSelection.collapsed(offset: pasted.length);
      c.onTargetInputChanged(pasted);
    } catch (_) {}
  }

  void _showChangelogDialog(BuildContext context) {
    final s = c.strings;
    final p = InjaTheme.paletteOf(context);
    final isFa = c.lang == InjaLang.fa;
    final info = c.updateInfo;
    final hasUpdate = c.hasUpdateAvailable;

    if (hasUpdate && info != null) {
      if (widget.onStartAutoUpdate != null) {
        widget.onStartAutoUpdate!.call(info);
        return;
      }
      showDialog<void>(
        context: context,
        builder: (_) => InjaUpdateDialog(
          updateInfo: info,
          api: c.api,
          lang: c.lang,
          isDark: c.isDark,
          isPortable: c.isPortable,
          onFallbackOpenUrl: (url) async => await c.onOpenExternalUrl?.call(url),
        ),
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: s.direction,
        child: AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(Icons.verified_rounded, color: p.emerald),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isFa
                      ? 'اینجادسک شما کاملاً به‌روز است (نسخه $kInjaDeskDisplayVersion)'
                      : 'inJaDesk is up to date (Version $kInjaDeskDisplayVersion)',
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: p.fg,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: Text(
              isFa
                  ? 'نسخه داخلی: $kInjaDeskBinaryVersion\nتمامی سرویس‌های امنیتی و شبکه اختصاصی ایران فعال هستند.'
                  : 'Build: $kInjaDeskBinaryVersion\nAll security and high-speed relay optimizations are active.',
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12.5,
                height: 1.7,
                color: p.fgSecondary,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isFa ? 'بستن' : 'Close'),
            ),
          ],
        ),
      ),
    );
  }

  void _triggerConnect() {
    final v = c.target;
    if (!v.canConnect) return;
    final targetId = v.resolvedNumericId ?? normalizeNumericId(v.rawInput);
    if (targetId.isEmpty) return;
    c.onConnectPeer?.call(
      targetId,
      displayTitle: v.resolvedDisplayHint ?? v.rawInput.trim(),
      viewOnly: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final s = c.strings;
        final p = c.isDark ? InjaPalette.dark : InjaPalette.light;
        return AnimatedTheme(
          duration: InjaTheme.themeTransitionDuration,
          data: InjaTheme.build(c.isDark ? Brightness.dark : Brightness.light),
          child: Directionality(
            textDirection: s.direction,
            child: Container(
              decoration: BoxDecoration(
                gradient: p.canvasGradient,
                border: Border.all(color: p.border, width: 1),
              ),
              child: Column(
                children: [
                  _buildHeaderBar(context, p, s),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: c.viewMode == InjaMainViewMode.settings
                            ? InjaSettingsView(
                                key: const ValueKey('view_settings'),
                                controller: c,
                                onBack: () => c.setViewMode(InjaMainViewMode.home),
                                onPickDirectory: widget.onPickDirectory,
                                onOpenLegacyExpertSettings:
                                    widget.onOpenLegacyExpertSettings,
                                onOpenLoginModal: widget.onOpenLoginModal,
                                onApplyLocalPermanentPassword:
                                    widget.onApplyLocalPermanentPassword,
                                onClearLocalPermanentPassword:
                                    widget.onClearLocalPermanentPassword,
                              )
                            : _buildHomeBody(context, p, s),
                      ),
                    ),
                  ),
                  _buildFooterBar(context, p, s),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderBar(BuildContext context, InjaPalette p, InjaStrings s) {
    final isFa = c.lang == InjaLang.fa;
    final bar = Directionality(
      // Header layout stays permanently fixed across FA/EN switches:
      // Left: Brand Logo + Name + Auth Button | Right: Lang + Theme + Settings + Window Controls
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: Row(
          children: [
            // Clickable brand logo -> opens https://injadesk.com (Spec §7.1)
            InkWell(
              key: const ValueKey('brand_logo_link'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => c.onOpenExternalUrl?.call(kInjaDeskWebUrl),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.borderStrong),
                    ),
                    child: Image.asset(
                      'assets/injadesk/app_icon.png',
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (_, __, ___) =>
                          Icon(Icons.desktop_windows_rounded, size: 20, color: p.violet),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isFa)
                        ShaderMask(
                          blendMode: BlendMode.srcIn,
                          shaderCallback: (bounds) => LinearGradient(
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                            colors: [p.cyan, p.indigo, p.violet],
                          ).createShader(
                            Rect.fromLTWH(0, 0, bounds.width, bounds.height),
                          ),
                          child: const Text(
                            kInjaDeskAppNameFa,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: InjaTheme.fontFamilyFa,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        )
                      else
                        RichText(
                          textDirection: TextDirection.ltr,
                          text: TextSpan(
                            style: const TextStyle(
                              fontFamily: InjaTheme.fontFamilyFa,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                            children: [
                              TextSpan(text: 'in', style: TextStyle(color: p.cyan)),
                              TextSpan(text: 'Ja', style: TextStyle(color: p.violet)),
                              TextSpan(text: 'Desk', style: TextStyle(color: p.fg)),
                            ],
                          ),
                        ),
                      if (c.isPortable) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: p.amberSoft,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: p.amber.withOpacity(0.5)),
                          ),
                          child: Text(
                            isFa ? 'پرتابل' : 'Portable',
                            style: TextStyle(
                              fontFamily: InjaTheme.fontFamilyFa,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: p.amber,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // Unified Auth / Profile Menu always anchored next to brand name on the left
            if (!c.isPortable) ...[
              const SizedBox(width: 14),
              _buildAuthButton(context, p, s),
            ],

            const Spacer(),

            // Language Switch (FA / EN)
            Tooltip(
              message: isFa ? 'Switch to English' : 'تغییر به فارسی',
              child: OutlinedButton(
                key: const ValueKey('header_lang_toggle'),
                onPressed: c.toggleLang,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  side: BorderSide(color: p.borderStrong),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(
                  isFa ? 'EN' : 'FA',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: p.fg,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),

            // Light / Dark Theme Toggle
            Tooltip(
              message: c.isDark
                  ? (isFa ? 'تم روشن' : 'Light Mode')
                  : (isFa ? 'تم تیره' : 'Dark Mode'),
              child: IconButton(
                key: const ValueKey('header_theme_toggle'),
                onPressed: c.toggleTheme,
                constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  backgroundColor: p.surfaceGlass,
                  side: BorderSide(color: p.border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: Icon(
                  c.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                  size: 16,
                  color: c.isDark ? p.amber : p.indigo,
                ),
              ),
            ),
            const SizedBox(width: 6),

            // In-Window Settings Gear
            Tooltip(
              message: isFa ? 'تنظیمات' : 'Settings',
              child: IconButton(
                key: const ValueKey('header_settings_btn'),
                onPressed: () => c.setViewMode(
                  c.viewMode == InjaMainViewMode.settings
                      ? InjaMainViewMode.home
                      : InjaMainViewMode.settings,
                ),
                constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  backgroundColor: c.viewMode == InjaMainViewMode.settings
                      ? p.violetSoft
                      : p.surfaceGlass,
                  side: BorderSide(
                    color: c.viewMode == InjaMainViewMode.settings ? p.violet : p.border,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: Icon(
                  Icons.settings_rounded,
                  size: 17,
                  color: c.viewMode == InjaMainViewMode.settings ? p.violet : p.fgSecondary,
                ),
              ),
            ),

            if (widget.showWindowControls) ...[
              const SizedBox(width: 10),
              Container(width: 1, height: 22, color: p.border),
              const SizedBox(width: 10),
              InjaWindowControlsBar(
                strings: s,
                palette: p,
                onCloseToTray: () => c.onHideToTray?.call(),
                onMinimize: () => c.onMinimizeWindow?.call(),
                onFullExitConfirmed: () async => await c.onFullExit?.call(),
                onCleanRestart: () async => await c.onCleanRestart?.call(),
              ),
            ],
          ],
        ),
      ),
    );
    return (widget.titleBarWrapper ?? (Widget w) => w)(bar);
  }

  Widget _buildAuthButton(BuildContext context, InjaPalette p, InjaStrings s) {
    if (!c.isLoggedIn) {
      return Directionality(
        textDirection: s.direction,
        child: FilledButton.icon(
          key: const ValueKey('header_login_btn'),
          onPressed: widget.onOpenLoginModal,
          style: FilledButton.styleFrom(
            backgroundColor: p.violetSoft,
            foregroundColor: p.violet,
            elevation: 0,
            minimumSize: const Size(0, 32),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: p.violet.withOpacity(0.35)),
            ),
          ),
          icon: const Icon(Icons.person_outline_rounded, size: 16),
          label: Text(
            s.t('login_register'),
            style: const TextStyle(
              fontFamily: InjaTheme.fontFamilyFa,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    return Directionality(
      textDirection: s.direction,
      child: PopupMenuButton<String>(
        key: const ValueKey('header_profile_menu'),
        offset: const Offset(0, 38),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        color: p.surface,
        onSelected: (value) async {
        if (value == 'panel') {
          await widget.onOpenMyPanelSso?.call();
        } else if (value == 'logout') {
          await widget.onClearLocalPermanentPassword?.call();
          c.signOut();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          value: 'panel',
          child: Row(
            children: [
              Icon(Icons.open_in_new_rounded, size: 16, color: p.violet),
              const SizedBox(width: 8),
              Text(s.t('my_panel')),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            children: [
              Icon(Icons.logout_rounded, size: 16, color: p.coral),
              const SizedBox(width: 8),
              Text(s.t('logout'), style: TextStyle(color: p.coral)),
            ],
          ),
        ),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: p.emeraldSoft,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: p.emerald.withOpacity(0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified_user_rounded, size: 15, color: p.emerald),
            const SizedBox(width: 6),
            Text(
              (c.userName != null && c.userName!.isNotEmpty)
                  ? c.userName!
                  : (c.userEmail ?? s.t('my_panel')),
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.fg,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.arrow_drop_down_rounded, size: 18, color: p.fgMuted),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildHomeBody(BuildContext context, InjaPalette p, InjaStrings s) {
    return Column(
      key: const ValueKey('view_home'),
      children: [
        // TOP ROW: Dual-tone symmetric v2.2 layout — Indigo-Violet Identity Card (48%) vs Sky-Cyan Target Card (52%)
        SizedBox(
          height: InjaFeatures.phraseAliasEnabled ? 256 : 236,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 48, child: _buildMyIdentityCard(context, p, s)),
              const SizedBox(width: 14),
              Expanded(flex: 52, child: _buildTargetConnectCard(context, p, s)),
            ],
          ),
        ),
        const SizedBox(height: 11),

        // MIDDLE STRIP: 4 Prominent Privacy-by-Default Toggles + Security Shield Button
        _buildPrivacyAndShieldStrip(context, p, s),
        const SizedBox(height: 11),

        // BOTTOM AREA: 4 Tabs (Recent, Favorites, My Devices, LAN Discovery)
        Expanded(child: _buildBottomTabsCard(context, p, s)),
      ],
    );
  }

  /// My Device ID Card — Approved Design #3 (v2.0):
  /// - Soft 1-step-deeper Indigo-Violet gradient container
  /// - Header with green status indicator, bold title, and Quick Share button
  /// - Shared white Identity Box combining 10-digit ID + +2 larger dashed 3-word Persian phrase
  /// - Matching white Password strip with Timed Password Lock + locked-aware Refresh + Copy
  Widget _buildMyIdentityCard(BuildContext context, InjaPalette p, InjaStrings s) {
    final isFa = c.lang == InjaLang.fa;
    final isDark = c.isDark;
    final isGenerating = c.isGeneratingId;
    final formattedId = c.myFormattedId;
    final visibleAlias = c.myVisibleAliasPhrase;
    final pwLocked = c.isPasswordLocked;

    final cardBgGradient = isDark
        ? const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF161E38), Color(0xFF1C1938)],
          )
        : const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFFECEFFA), Color(0xFFEDE7FB)],
          );
    final cardBorder = isDark ? const Color(0xFF354574) : const Color(0xFFB9C4EC);
    final wellBg = isDark ? const Color(0xFF0E162B) : Colors.white;
    final wellBorder = isDark ? const Color(0xFF2B3B66) : const Color(0xFFC9D4F1);
    final tileBg = isDark ? const Color(0xFF162040) : const Color(0xFFF3F5FF);
    final tileBorder = isDark ? const Color(0xFF2B3C6D) : const Color(0xFFDCE3FA);
    final dividerColor = isDark ? const Color(0xFF233258) : const Color(0xFFE3E9FA);
    final badgeBg = isDark ? const Color(0xFF1A2547) : const Color(0xFFEEF2FF);
    final badgeBorder = isDark ? const Color(0xFF33477B) : const Color(0xFFD5DDF7);
    final idPairs = formattedId
        .split(' ')
        .where((seg) => seg.isNotEmpty)
        .toList(growable: false);

    return Container(
      key: const ValueKey('my_identity_card_v2'),
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
      decoration: BoxDecoration(
        gradient: cardBgGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder, width: 1.3),
        boxShadow: [
          BoxShadow(
            color: p.violet.withOpacity(isDark ? 0.22 : 0.11),
            blurRadius: 20,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: InjaFeatures.phraseAliasEnabled
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.start,
        children: [
          // Header (UNTOUCHED layout, exact 34px height aligned with Target Card header):
          // status dot + Estedad Bold title + Quick Share pill button
          SizedBox(
            height: 34,
            child: Row(
              children: [
                Container(
                  key: const ValueKey('my_service_online_dot'),
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: c.serviceReady ? p.emerald : p.coral,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (c.serviceReady ? p.emerald : p.coral).withOpacity(0.48),
                        blurRadius: 7,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.t('my_id_card_title'),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyHeadingFa,
                      fontSize: 16.0,
                      fontWeight: FontWeight.w700,
                      color: p.fg,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Material(
                  color: wellBg,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    key: const ValueKey('quick_share_btn'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: isGenerating ? null : () => _openQuickShareDialog(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: p.violet.withOpacity(isDark ? 0.55 : 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.qr_code_2_rounded, size: 15, color: p.violet),
                          const SizedBox(width: 4),
                          Text(
                            s.t('quick_share_btn'),
                            style: TextStyle(
                              fontFamily: InjaTheme.fontFamilyFa,
                              fontSize: 11.2,
                              fontWeight: FontWeight.w800,
                              color: p.violet,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (!InjaFeatures.phraseAliasEnabled) const SizedBox(height: 12),

          // Identity Box:
          // - v2.2 Approved Design #3 (Segmented Pair Tiles): 58px capsule horizontally aligned 1:1
          //   with Target Input Capsule, JetBrains Mono Bold 21.5px digits equal across both cards.
          // - Future re-enabled mode (SUSPENDED_PHRASE_ALIAS): 10-digit ID + 3-word Persian phrase.
          if (!InjaFeatures.phraseAliasEnabled)
            Container(
              key: const ValueKey('my_id_design_3_well'),
              height: 58,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: wellBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: wellBorder, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: p.indigo.withOpacity(isDark ? 0.14 : 0.06),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: isGenerating
                        ? Align(
                            alignment: isFa ? Alignment.centerRight : Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: p.indigo,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      s.t('generating_id'),
                                      key: const ValueKey('my_id_value'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textDirection: s.direction,
                                      textAlign: isFa ? TextAlign.right : TextAlign.left,
                                      style: TextStyle(
                                        fontFamily: InjaTheme.fontFamilyFa,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.indigo,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : Semantics(
                            label: formattedId,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => _copyWithSnack(
                                context,
                                formattedId,
                                isFa ? 'کد ۱۰ رقمی کپی شد' : '10-digit ID copied',
                              ),
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Row(
                                      key: const ValueKey('my_id_value'),
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (var i = 0; i < idPairs.length; i++) ...[
                                          if (i > 0) const SizedBox(width: 5.5),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7.5,
                                              vertical: 4.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: tileBg,
                                              borderRadius: BorderRadius.circular(8.5),
                                              border: Border.all(
                                                color: tileBorder,
                                                width: 1.0,
                                              ),
                                            ),
                                            child: Text(
                                              idPairs[i],
                                              style: TextStyle(
                                                fontFamily: InjaTheme.fontFamilyCode,
                                                fontSize: 21.5,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.4,
                                                height: 1.1,
                                                color: p.fg,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 6),
                  Material(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(11),
                    child: InkWell(
                      key: const ValueKey('copy_my_id_btn'),
                      borderRadius: BorderRadius.circular(11),
                      onTap: isGenerating
                          ? null
                          : () => _copyWithSnack(
                                context,
                                formattedId,
                                isFa ? 'کد ۱۰ رقمی کپی شد' : '10-digit ID copied',
                              ),
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: badgeBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.copy_rounded, size: 15.5, color: p.indigo),
                            const SizedBox(width: 4.5),
                            Text(
                              isFa ? 'کپی' : 'Copy',
                              style: TextStyle(
                                fontFamily: InjaTheme.fontFamilyFa,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: p.indigo,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            // SUSPENDED_PHRASE_ALIAS: Unified White Identity Box (10-digit ID + 3-word phrase)
            Container(
              decoration: BoxDecoration(
                color: wellBg,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: wellBorder, width: 1.15),
                boxShadow: [
                  BoxShadow(
                    color: p.indigo.withOpacity(isDark ? 0.12 : 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // 10-Digit ID Band
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(color: badgeBorder),
                          ),
                          child: Text(
                            isFa ? 'کد ۱۰ رقمی' : '10-Digit ID',
                            style: TextStyle(
                              fontFamily: InjaTheme.fontFamilyFa,
                              fontSize: 10.2,
                              fontWeight: FontWeight.w800,
                              color: p.indigo,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: isGenerating
                              ? Align(
                                  alignment: isFa ? Alignment.centerRight : Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 13,
                                        height: 13,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: p.indigo,
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      Flexible(
                                        child: Text(
                                          s.t('generating_id'),
                                          key: const ValueKey('my_id_value'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textDirection: s.direction,
                                          textAlign: isFa ? TextAlign.right : TextAlign.left,
                                          style: TextStyle(
                                            fontFamily: InjaTheme.fontFamilyFa,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: p.indigo,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: SelectableText(
                                        formattedId,
                                        key: const ValueKey('my_id_value'),
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 23.5,
                                          letterSpacing: 1.0,
                                          fontWeight: FontWeight.w900,
                                          color: p.fg,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          key: const ValueKey('copy_my_id_btn'),
                          tooltip: s.t('copy_code'),
                          onPressed: isGenerating
                              ? null
                              : () => _copyWithSnack(
                                    context,
                                    formattedId,
                                    isFa ? 'کد ۱۰ رقمی کپی شد' : '10-digit ID copied',
                                  ),
                          constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                          padding: EdgeInsets.zero,
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            backgroundColor: badgeBg,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          icon: Icon(Icons.copy_rounded, size: 15.5, color: p.indigo),
                        ),
                      ],
                    ),
                  ),

                  Container(height: 1, color: dividerColor),

                  // 3-Word Persian Phrase Band (+2 sizes larger, dashed in free tier) OR Guest login prompt
                  if (visibleAlias != null && visibleAlias.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                      decoration: BoxDecoration(
                        color: isDark
                            ? p.violet.withOpacity(0.10)
                            : const Color(0xFFF6F2FF),
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(14),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: p.violetSoft,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(color: p.violet.withOpacity(0.32)),
                            ),
                            child: Text(
                              isFa ? 'عبارت فارسی' : 'Phrase',
                              style: TextStyle(
                                fontFamily: InjaTheme.fontFamilyFa,
                                fontSize: 10.2,
                                fontWeight: FontWeight.w800,
                                color: p.violet,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SelectableText(
                                  visibleAlias,
                                  key: const ValueKey('my_alias_value'),
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                    fontFamily: InjaTheme.fontFamilyFa,
                                    fontSize: 17.5,
                                    fontWeight: FontWeight.w900,
                                    color: p.violet,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            key: const ValueKey('copy_my_alias_btn'),
                            tooltip: s.t('copy_alias'),
                            onPressed: () => _copyWithSnack(
                              context,
                              visibleAlias,
                              isFa ? 'عبارت سه‌کلمه‌ای کپی شد' : '3-word phrase copied',
                            ),
                            constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                            padding: EdgeInsets.zero,
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              backgroundColor: p.violetSoft,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: Icon(Icons.copy_all_rounded, size: 16, color: p.violet),
                          ),
                        ],
                      ),
                    )
                  else
                    InkWell(
                      key: const ValueKey('guest_alias_login_prompt'),
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(14),
                      ),
                      onTap: c.isPortable ? null : widget.onOpenLoginModal,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF131D36) : const Color(0xFFF6F8FE),
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(14),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 15,
                              color: c.isPortable ? p.fgMuted : p.indigo,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                c.isPortable
                                    ? (isFa
                                        ? 'حالت پرتابل: شناسه موقت بدون عبارت کلمه‌ای'
                                        : 'Portable mode: ephemeral ID only')
                                    : s.t('login_to_view_alias'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: InjaTheme.fontFamilyFa,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: c.isPortable ? p.fgMuted : p.indigo,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

          if (!InjaFeatures.phraseAliasEnabled) const SizedBox(height: 12),

          // Matching White Password Strip (UNTOUCHED internal layout, raised snugly below ID capsule)
          // Aligned horizontally 1:1 with Target Validation Row 1 (height: 40).
          Container(
            height: 40,
            padding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
            decoration: BoxDecoration(
              color: wellBg,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: pwLocked ? p.amber.withOpacity(0.65) : wellBorder,
                width: pwLocked ? 1.3 : 1.1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  pwLocked ? Icons.lock_clock_rounded : Icons.key_rounded,
                  size: 17,
                  color: pwLocked ? p.amber : p.indigo,
                ),
                const SizedBox(width: 6),
                Text(
                  pwLocked
                      ? (isFa ? 'رمز قفل‌شده' : 'Locked')
                      : (isFa ? 'رمز موقت' : 'Password'),
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: pwLocked ? p.amber : p.fgMuted,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: SelectableText(
                          c.myTempPassword,
                          key: const ValueKey('my_password_value'),
                          style: TextStyle(
                            fontFamily: InjaTheme.fontFamilyCode,
                            fontSize: 16.0,
                            letterSpacing: 0.6,
                            fontWeight: FontWeight.w700,
                            color: p.fg,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Timed Password Lock button
                IconButton(
                  key: const ValueKey('lock_password_btn'),
                  tooltip: s.t('pw_lock_tooltip'),
                  onPressed: () => _openPasswordLockDialog(context),
                  constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    backgroundColor: pwLocked ? p.amberSoft : badgeBg,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: Icon(
                    pwLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                    size: 15.5,
                    color: pwLocked ? p.amber : p.indigo,
                  ),
                ),
                const SizedBox(width: 4),
                // Refresh Password button (DISABLED when timed password lock is active)
                IconButton(
                  key: const ValueKey('refresh_password_btn'),
                  tooltip: pwLocked
                      ? s.t('pw_lock_disabled_refresh')
                      : (isFa ? 'تولید رمز جدید' : 'Regenerate password'),
                  onPressed: pwLocked ? null : () => c.refreshTempPassword(),
                  constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    backgroundColor: pwLocked ? p.bgSubtle : badgeBg,
                    disabledBackgroundColor: p.bgSubtle.withOpacity(0.55),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: Icon(
                    Icons.autorenew_rounded,
                    size: 16.5,
                    color: pwLocked ? p.fgMuted.withOpacity(0.38) : p.fgSecondary,
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: const ValueKey('copy_my_password_btn'),
                  tooltip: s.t('copy_password'),
                  onPressed: () => _copyWithSnack(
                    context,
                    c.myTempPassword,
                    isFa ? 'رمز اتصال کپی شد' : 'Password copied',
                  ),
                  constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    backgroundColor: badgeBg,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: Icon(Icons.copy_rounded, size: 15.5, color: p.fgSecondary),
                ),
              ],
            ),
          ),

          if (!InjaFeatures.phraseAliasEnabled) ...[
            const SizedBox(height: 8),
            // Compact Readiness Strip aligned horizontally 1:1 with Target Status Row 2 (height: 38)
            Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: c.serviceReady ? p.emeraldSoft : p.coralSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (c.serviceReady ? p.emerald : p.coral).withOpacity(0.55),
                  width: 1.15,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    c.serviceReady
                        ? Icons.verified_user_rounded
                        : Icons.wifi_off_rounded,
                    size: 16.5,
                    color: c.serviceReady ? p.emerald : p.coral,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      c.isPortable
                          ? (isFa ? 'شناسه موقت پرتابل' : 'Ephemeral Portable')
                          : (c.serviceReady
                              ? (isFa ? 'آماده دریافت ریموت' : 'Ready for remote')
                              : (isFa ? 'آفلاین — در حال اتصال...' : 'Offline — Reconnecting...')),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12.0,
                        fontWeight: FontWeight.w800,
                        color: c.serviceReady ? p.emerald : p.coral,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    pwLocked
                        ? (isFa ? 'قفل زمان‌دار فعال' : 'Timed lock active')
                        : (c.customPasswordEnabled
                            ? (isFa ? 'رمز موقت + رمز اختصاصی فعال' : 'Temp + Custom password active')
                            : (isFa ? 'محافظت‌شده با رمز موقت' : 'Temp-password protected')),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 10.8,
                      fontWeight: FontWeight.w700,
                      color: (c.serviceReady ? p.emerald : p.coral).withOpacity(0.85),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Target Connection Box — v2.1 Redesigned Layout:
  /// - Clean Sky-Cyan / Ocean-Blue header (without ticks at top)
  /// - Higher White Command Capsule with strict 10-digit LTR left-aligned pair-grouped input (`36 12 48 75 70`)
  /// - Two dedicated status rows directly below the input box:
  ///   Row 1: "صحت سنجی کد" (? gray) -> "کد معتبر است" (green check) / "کد صحیح نمیباشد" (red cross)
  ///   Row 2: Online / Offline status of remote user with dedicated icon & emoji
  /// - Bottom hint / P2P badge removed for clean visual focus
  Widget _buildTargetConnectCard(BuildContext context, InjaPalette p, InjaStrings s) {
    final v = c.target;
    final isFa = c.lang == InjaLang.fa;
    final isDark = c.isDark;
    final phraseMode = InjaFeatures.phraseAliasEnabled;
    final inputDir = phraseMode
        ? detectSmartInputDirection(_targetCtrl.text, defaultIsRtl: isFa)
        : TextDirection.ltr;

    final skyGradient = isDark
        ? const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF0E2334), Color(0xFF102038)],
          )
        : const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFFE4F5FB), Color(0xFFE8F2FC)],
          );
    final skyBorder = isDark ? const Color(0xFF1E4A68) : const Color(0xFF9FD7EC);
    final capsuleBg = isDark ? const Color(0xFF0B1826) : Colors.white;
    final capsuleBorder = isDark ? const Color(0xFF235275) : const Color(0xFF94D0E8);
    const ctaGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF06B6D4), Color(0xFF2563EB)],
    );

    final isCodeInvalid = v.isCodeInvalid;
    final capsuleStrokeColor = v.tick1ValidStructure
        ? p.emerald.withOpacity(0.75)
        : isCodeInvalid
            ? p.coral.withOpacity(0.75)
            : v.tick1NetworkError
                ? p.amber.withOpacity(0.75)
                : v.tick1CheckingServer
                    ? p.cyan.withOpacity(0.75)
                    : capsuleBorder;

    return Container(
      key: const ValueKey('target_connect_card_v2'),
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
      decoration: BoxDecoration(
        gradient: skyGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: skyBorder, width: 1.3),
        boxShadow: [
          BoxShadow(
            color: p.cyan.withOpacity(isDark ? 0.18 : 0.12),
            blurRadius: 20,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          // Header: exact 34px height aligned with My Device ID card + crisp Estedad Bold font
          SizedBox(
            height: 34,
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: ctaGradient,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF06B6D4).withOpacity(0.32),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.rocket_launch_rounded,
                    size: 19,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.t('target_input_hint'),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyHeadingFa,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: p.fg,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Integrated White Command Capsule: exact 58px height & 21.5px JetBrains Mono Bold
          // matching the My Device ID capsule horizontally and typographically 1:1
          Container(
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(
              color: capsuleBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: capsuleStrokeColor, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0284C7).withOpacity(isDark ? 0.16 : 0.08),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Directionality(
                    textDirection: phraseMode ? inputDir : TextDirection.ltr,
                    child: Row(
                      children: [
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final maxW = constraints.maxWidth.isFinite
                                  ? constraints.maxWidth
                                  : 220.0;
                              var fittedFont = phraseMode ? 18.5 : 21.5;
                              var fittedSpacing = phraseMode ? 0.0 : 0.6;
                              if (!phraseMode && maxW > 60) {
                                final usable = (maxW - 12.0).clamp(60.0, 280.0);
                                final tp = TextPainter(
                                  text: const TextSpan(
                                    text: '88 88 88 88 88',
                                    style: TextStyle(
                                      fontFamily: InjaTheme.fontFamilyCode,
                                      fontSize: 21.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  textDirection: TextDirection.ltr,
                                  maxLines: 1,
                                )..layout();
                                final baseW = tp.width;
                                tp.dispose();
                                if (baseW > 0) {
                                  if (baseW > usable) {
                                    fittedFont = (21.5 * (usable / baseW))
                                        .clamp(13.0, 21.5);
                                    fittedSpacing = 0.0;
                                  } else {
                                    fittedSpacing =
                                        ((usable - baseW) / 14.0).clamp(0.4, 1.4);
                                  }
                                }
                              }
                              return TextField(
                                key: const ValueKey('target_peer_input'),
                                controller: _targetCtrl,
                                onChanged: c.onTargetInputChanged,
                                onSubmitted: (_) => _triggerConnect(),
                                keyboardType: phraseMode
                                    ? TextInputType.text
                                    : TextInputType.number,
                                inputFormatters: phraseMode
                                    ? null
                                    : const [InjaTenDigitIdFormatter()],
                                textAlign: phraseMode
                                    ? TextAlign.start
                                    : TextAlign.left,
                                cursorColor: const Color(0xFF0284C7),
                                cursorWidth: 2.4,
                                style: TextStyle(
                                  fontFamily: phraseMode
                                      ? InjaTheme.fontFamilyFa
                                      : InjaTheme.fontFamilyCode,
                                  fontSize: fittedFont,
                                  letterSpacing: fittedSpacing,
                                  fontWeight: FontWeight.w700,
                                  color: p.fg,
                                ),
                                decoration: InputDecoration(
                                  hintText: s.t('target_input_placeholder'),
                                  hintTextDirection: phraseMode
                                      ? s.direction
                                      : TextDirection.ltr,
                                  hintStyle: TextStyle(
                                    fontFamily: phraseMode
                                        ? InjaTheme.fontFamilyFa
                                        : InjaTheme.fontFamilyCode,
                                    fontSize: phraseMode ? 14 : fittedFont,
                                    letterSpacing:
                                        phraseMode ? 0.0 : fittedSpacing,
                                    fontWeight: FontWeight.w700,
                                    color: p.fgMuted.withOpacity(0.42),
                                  ),
                                  filled: false,
                                  isDense: true,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 10,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        // Trailing fixed Clear slot at the right end of LTR digits (zero width jump)
                        SizedBox(
                          width: 24,
                          height: 28,
                          child: _targetCtrl.text.isNotEmpty
                              ? IconButton(
                                  key: const ValueKey('target_clear_btn'),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 24,
                                    height: 28,
                                  ),
                                  onPressed: () {
                                    _targetCtrl.clear();
                                    c.onTargetInputChanged('');
                                  },
                                  icon: Icon(
                                    Icons.clear_rounded,
                                    size: 16,
                                    color: p.fgMuted,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                // Paste from Clipboard button
                Tooltip(
                  message: s.t('paste_clipboard_tooltip'),
                  child: IconButton(
                    key: const ValueKey('target_paste_btn'),
                    onPressed: () => _pasteTargetFromClipboard(context),
                    constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(
                      backgroundColor: isDark
                          ? const Color(0xFF143149)
                          : const Color(0xFFEAF7FC),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: Icon(
                      Icons.content_paste_rounded,
                      size: 17,
                      color: isDark ? p.cyan : const Color(0xFF0284C7),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // Cyan-Blue Gradient Connect CTA
                SizedBox(
                  height: 42,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: v.canConnect ? ctaGradient : null,
                      color: v.canConnect ? null : p.bgSubtle,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: v.canConnect
                          ? [
                              BoxShadow(
                                color: const Color(0xFF0284C7).withOpacity(0.32),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: ElevatedButton.icon(
                      key: const ValueKey('target_connect_btn'),
                      onPressed: v.canConnect ? _triggerConnect : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        disabledBackgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        disabledForegroundColor: p.fgMuted,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(
                        s.t('connect_btn'),
                        style: const TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Row 1 below input (height: 40, aligned 1:1 with Password Strip)
          _buildTargetCodeValidationRow(p, s, v, capsuleBg, skyBorder),

          const SizedBox(height: 8),

          // Row 2 below input (height: 38, aligned 1:1 with Ready Strip)
          _buildTargetOnlineStatusRow(p, s, v, capsuleBg, skyBorder),
        ],
      ),
    );
  }

  Widget _buildTargetCodeValidationRow(
    InjaPalette p,
    InjaStrings s,
    InjaTargetVerification v,
    Color baseBg,
    Color baseBorder,
  ) {
    final isChecking = v.tick1CheckingServer;
    final isValid = v.tick1ValidStructure;
    final isInvalid = v.isCodeInvalid;
    final isNetError = v.tick1NetworkError;

    final Color bg = isValid
        ? p.emeraldSoft
        : isInvalid
            ? p.coralSoft
            : isNetError
                ? p.amberSoft
                : baseBg.withOpacity(0.86);
    final Color border = isValid
        ? p.emerald.withOpacity(0.55)
        : isInvalid
            ? p.coral.withOpacity(0.55)
            : isNetError
                ? p.amber.withOpacity(0.55)
                : isChecking
                    ? p.cyan.withOpacity(0.55)
                    : baseBorder.withOpacity(0.85);
    final Color textColor = isValid
        ? p.emerald
        : isInvalid
            ? p.coral
            : isNetError
                ? p.amber
                : isChecking
                    ? p.cyan
                    : p.fgMuted;
    final String label = isChecking
        ? s.t('code_verify_checking')
        : isValid
            ? s.t('code_verify_valid')
            : isInvalid
                ? s.t('code_verify_invalid')
                : isNetError
                    ? s.t('code_verify_network_error')
                    : s.t('code_verify_idle');

    return AnimatedContainer(
      key: const ValueKey('target_verify_row_1'),
      duration: const Duration(milliseconds: 180),
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: 1.15),
      ),
      child: Row(
        children: [
          if (isChecking)
            SizedBox(
              key: const ValueKey('target_tick_1'),
              width: 17,
              height: 17,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: p.cyan,
              ),
            )
          else
            Icon(
              isValid
                  ? Icons.check_circle_rounded
                  : isInvalid
                      ? Icons.cancel_rounded
                      : isNetError
                          ? Icons.wifi_off_rounded
                          : Icons.help_outline_rounded,
              key: const ValueKey('target_tick_1'),
              size: 19,
              color: isValid
                  ? p.emerald
                  : isInvalid
                      ? p.coral
                      : isNetError
                          ? p.amber
                          : p.fgMuted.withOpacity(0.75),
            ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTargetOnlineStatusRow(
    InjaPalette p,
    InjaStrings s,
    InjaTargetVerification v,
    Color baseBg,
    Color baseBorder,
  ) {
    final isChecking = v.tick1ValidStructure && v.tick2CheckingOnline;
    final isOnline = v.tick1ValidStructure && !isChecking && v.tick2Online;
    final isOffline =
        v.tick1ValidStructure && !isChecking && v.tick2Checked && !v.tick2Online;

    final Color bg = isOnline
        ? p.emeraldSoft
        : isOffline
            ? p.coralSoft
            : baseBg.withOpacity(0.86);
    final Color border = isOnline
        ? p.emerald.withOpacity(0.55)
        : isOffline
            ? p.coral.withOpacity(0.55)
            : baseBorder.withOpacity(0.85);
    final Color textColor = isOnline
        ? p.emerald
        : isOffline
            ? p.coral
            : isChecking
                ? p.cyan
                : p.fgMuted;

    final String emoji = isOnline
        ? '🟢'
        : isOffline
            ? '🔴'
            : '⚪';

    final String label = isChecking
        ? s.t('peer_status_checking')
        : isOnline
            ? s.t('peer_status_online')
            : isOffline
                ? s.t('peer_status_offline')
                : s.t('peer_status_idle');

    return AnimatedContainer(
      key: const ValueKey('target_verify_row_2'),
      duration: const Duration(milliseconds: 180),
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: 1.15),
      ),
      child: Row(
        children: [
          if (isChecking)
            SizedBox(
              width: 17,
              height: 17,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: p.cyan,
              ),
            )
          else
            Icon(
              isOnline
                  ? Icons.sensors_rounded
                  : isOffline
                      ? Icons.cloud_off_rounded
                      : Icons.wifi_tethering_off_rounded,
              key: const ValueKey('target_tick_2'),
              size: 19,
              color: isOnline
                  ? p.emerald
                  : isOffline
                      ? p.coral
                      : p.fgMuted.withOpacity(0.75),
            ),
          const SizedBox(width: 8),
          Text(emoji, style: const TextStyle(fontSize: 12.5)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 4 Prominent Privacy-by-Default Toggles + Security Shield Button (Spec §7.3).
  Widget _buildPrivacyAndShieldStrip(
    BuildContext context,
    InjaPalette p,
    InjaStrings s,
  ) {
    Widget togglePill({
      required Key key,
      required IconData onIcon,
      required IconData offIcon,
      required String label,
      required bool active,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: Material(
          color: active ? p.emeraldSoft : p.surfaceGlass,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: active ? p.emerald.withOpacity(0.55) : p.border,
                  width: active ? 1.3 : 1.0,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    active ? onIcon : offIcon,
                    size: 18,
                    color: active ? p.emerald : p.fgMuted,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        color: active ? p.fg : p.fgMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        togglePill(
          key: const ValueKey('privacy_speaker_btn'),
          onIcon: Icons.volume_up_rounded,
          offIcon: Icons.volume_off_rounded,
          label: s.t('privacy_speaker'),
          active: c.speakerEnabled,
          onTap: () => _handlePrivacyToggle(
            context,
            sensor: 'speaker',
            currentlyEnabled: c.speakerEnabled,
          ),
        ),
        const SizedBox(width: 8),
        togglePill(
          key: const ValueKey('privacy_mic_btn'),
          onIcon: Icons.mic_rounded,
          offIcon: Icons.mic_off_rounded,
          label: s.t('privacy_mic'),
          active: c.micEnabled,
          onTap: () => _handlePrivacyToggle(
            context,
            sensor: 'mic',
            currentlyEnabled: c.micEnabled,
          ),
        ),
        const SizedBox(width: 8),
        togglePill(
          key: const ValueKey('privacy_webcam_btn'),
          onIcon: Icons.videocam_rounded,
          offIcon: Icons.videocam_off_rounded,
          label: s.t('privacy_webcam'),
          active: c.webcamEnabled,
          onTap: () => _handlePrivacyToggle(
            context,
            sensor: 'webcam',
            currentlyEnabled: c.webcamEnabled,
          ),
        ),
        const SizedBox(width: 8),
        togglePill(
          key: const ValueKey('privacy_clipboard_btn'),
          onIcon: Icons.content_paste_rounded,
          offIcon: Icons.content_paste_off_rounded,
          label: s.t('privacy_clipboard'),
          active: c.clipboardEnabled,
          onTap: () => _handlePrivacyToggle(
            context,
            sensor: 'clipboard',
            currentlyEnabled: c.clipboardEnabled,
          ),
        ),
        const SizedBox(width: 10),
        // Prominent "Security & Privacy Shield" button (Spec §7.3)
        FilledButton.icon(
          key: const ValueKey('privacy_shield_btn'),
          onPressed: () => c.onOpenExternalUrl?.call(kInjaDeskSecurityUrl),
          style: FilledButton.styleFrom(
            backgroundColor: p.violetSoft,
            foregroundColor: p.violet,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: p.violet.withOpacity(0.4)),
            ),
          ),
          icon: const Icon(Icons.verified_user_rounded, size: 17),
          label: Text(
            s.t('privacy_shield_btn'),
            style: const TextStyle(
              fontFamily: InjaTheme.fontFamilyFa,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  /// 4 Bottom Tabs: Recent, Favorites, My Devices, LAN Discovery (Spec §7.4).
  Widget _buildBottomTabsCard(BuildContext context, InjaPalette p, InjaStrings s) {
    final isFa = c.lang == InjaLang.fa;
    final tabs = [
      (InjaBottomTab.recent, Icons.history_rounded, s.t('tab_recent')),
      (InjaBottomTab.favorites, Icons.star_rounded, s.t('tab_favorites')),
      (InjaBottomTab.myDevices, Icons.devices_rounded, s.t('tab_my_devices')),
      (InjaBottomTab.lan, Icons.lan_rounded, s.t('tab_lan')),
    ];

    List<InjaPeerItem> activeList;
    switch (c.activeTab) {
      case InjaBottomTab.recent:
        activeList = c.recentPeers;
        break;
      case InjaBottomTab.favorites:
        activeList = c.favoritePeers;
        break;
      case InjaBottomTab.myDevices:
        activeList = c.accountDevices;
        break;
      case InjaBottomTab.lan:
        activeList = c.lanPeers;
        break;
    }

    return InjaTheme.glassCard(
      palette: p,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        children: [
          Row(
            children: tabs.map((t) {
              final selected = c.activeTab == t.$1;
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: InkWell(
                  key: ValueKey('bottom_tab_${t.$1.name}'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => c.setActiveTab(t.$1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: selected ? p.violetSoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected ? p.violet.withOpacity(0.45) : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          t.$2,
                          size: 15,
                          color: selected ? p.violet : p.fgMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          t.$3,
                          style: TextStyle(
                            fontFamily: InjaTheme.fontFamilyFa,
                            fontSize: 12,
                            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                            color: selected ? p.violet : p.fgMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          Divider(height: 14, color: p.border),
          Expanded(
            child: activeList.isEmpty
                ? Center(
                    child: Text(
                      c.activeTab == InjaBottomTab.myDevices && !c.isLoggedIn
                          ? (isFa
                              ? 'برای مشاهده دستگاه‌های متصل به اکانت، وارد حساب کاربری خود شوید.'
                              : 'Sign in to view devices linked to your account.')
                          : (isFa
                              ? 'هنوز دستگاهی در این بخش ثبت نشده است.'
                              : 'No devices listed here yet.'),
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12.5,
                        color: p.fgMuted,
                      ),
                    ),
                  )
                : GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 3.15,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: activeList.length,
                    itemBuilder: (ctx, i) => _buildPeerTile(ctx, p, s, activeList[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeerTile(
    BuildContext context,
    InjaPalette p,
    InjaStrings s,
    InjaPeerItem peer,
  ) {
    final isFa = c.lang == InjaLang.fa;
    // Strict guest-alias masking in Recent & LAN tabs (Spec §4.3 & §7.4)
    final aliasToShow = peer.visibleAliasOrNull;

    return Material(
      color: p.bgSubtle,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: ValueKey('peer_tile_${peer.numericId}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => c.onConnectPeer?.call(
          peer.numericId,
          displayTitle: peer.smartTitle,
          viewOnly: false,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              // Online / Offline indicator dot (live green/red from hbbs)
              Container(
                key: ValueKey('peer_online_dot_${peer.numericId}'),
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: peer.isOnline ? p.emerald : p.coral,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: (peer.isOnline ? p.emerald : p.coral).withOpacity(0.45),
                      blurRadius: 5,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      peer.smartTitle,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: p.fg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      aliasToShow != null && aliasToShow != peer.smartTitle
                          ? '${peer.formattedId} • $aliasToShow'
                          : peer.formattedId,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 10.5,
                        color: p.fgMuted,
                      ),
                    ),
                  ],
                ),
              ),
              // Star button -> opens Favorite dialog (custom name + desktop shortcut checkbox)
              IconButton(
                key: ValueKey('peer_star_${peer.numericId}'),
                tooltip: isFa ? 'افزودن به فهرست ذخیره من' : 'Save to Favorites',
                constraints: const BoxConstraints.tightFor(width: 26, height: 26),
                padding: EdgeInsets.zero,
                onPressed: () => _showFavoriteDialog(context, peer),
                icon: Icon(
                  peer.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 16,
                  color: peer.isFavorite ? p.amber : p.fgMuted,
                ),
              ),
              // `...` context menu (Desktop Shortcut, Rename, Remove)
              PopupMenuButton<String>(
                key: ValueKey('peer_menu_${peer.numericId}'),
                padding: EdgeInsets.zero,
                icon: Icon(Icons.more_vert_rounded, size: 16, color: p.fgMuted),
                onSelected: (action) {
                  if (action == 'shortcut') {
                    c.onCreateDesktopShortcut?.call(peer);
                  } else if (action == 'edit') {
                    _showFavoriteDialog(context, peer);
                  } else if (action == 'remove') {
                    c.removeFavorite(peer.numericId);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem<String>(
                    value: 'shortcut',
                    child: Row(
                      children: [
                        Icon(Icons.shortcut_rounded, size: 16, color: p.violet),
                        const SizedBox(width: 8),
                        Text(s.t('create_desktop_shortcut')),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 16, color: p.indigo),
                        const SizedBox(width: 8),
                        Text(isFa ? 'ویرایش نام' : 'Rename'),
                      ],
                    ),
                  ),
                  if (peer.isFavorite)
                    PopupMenuItem<String>(
                      value: 'remove',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded, size: 16, color: p.coral),
                          const SizedBox(width: 8),
                          Text(isFa ? 'حذف از ذخیره من' : 'Remove favorite',
                              style: TextStyle(color: p.coral)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Bottom status bar with Iran network indicator and bottom-right Version/Updater badge (Spec §7.5).
  Widget _buildFooterBar(BuildContext context, InjaPalette p, InjaStrings s) {
    final isFa = c.lang == InjaLang.fa;
    final hasUpdate = c.hasUpdateAvailable;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
      decoration: BoxDecoration(
        color: p.surface.withOpacity(0.72),
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: c.serviceReady ? p.emerald : p.coral,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            c.serviceReady
                ? (isFa ? 'آماده اتصال • شبکه اختصاصی اینجادسک' : 'Ready • inJaDesk Dedicated Network')
                : (isFa ? 'در حال اتصال به شبکه اینجادسک...' : 'Connecting to inJaDesk network...'),
            style: TextStyle(
              fontFamily: InjaTheme.fontFamilyFa,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: p.fgMuted,
            ),
          ),
          const Spacer(),
          // Version Badge with green checkmark or pulsing yellow dot (Spec §7.5)
          InkWell(
            key: const ValueKey('footer_version_badge'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => _showChangelogDialog(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: hasUpdate ? p.amberSoft : p.emeraldSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: hasUpdate
                      ? p.amber.withOpacity(0.55)
                      : p.emerald.withOpacity(0.45),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasUpdate)
                    FadeTransition(
                      opacity: Tween<double>(begin: 0.25, end: 1.0).animate(_pulseCtrl),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: p.amber,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  else
                    Icon(Icons.check_circle_rounded, size: 14, color: p.emerald),
                  const SizedBox(width: 6),
                  Text(
                    hasUpdate
                        ? '${s.t('version_prefix')} $kInjaDeskDisplayVersion • ${s.t('update_available')}'
                        : '${s.t('version_prefix')} $kInjaDeskDisplayVersion',
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: hasUpdate ? p.amber : p.emerald,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FavoritePeerDialog extends StatefulWidget {
  final InjaPeerItem peer;
  final InjaStrings strings;
  final InjaPalette palette;
  final bool isFa;

  const _FavoritePeerDialog({
    required this.peer,
    required this.strings,
    required this.palette,
    required this.isFa,
  });

  @override
  State<_FavoritePeerDialog> createState() => _FavoritePeerDialogState();
}

class _FavoritePeerDialogState extends State<_FavoritePeerDialog> {
  late final TextEditingController _nameCtrl;
  bool _createShortcut = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.peer.customName ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final s = widget.strings;
    final isFa = widget.isFa;

    return Directionality(
      textDirection: s.direction,
      child: AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.star_rounded, color: p.amber),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isFa ? 'ذخیره در فهرست من' : 'Save to My Favorites',
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: p.fg,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 390,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isFa
                    ? 'یک نام دلخواه برای دستگاه ${widget.peer.formattedId} انتخاب کنید:'
                    : 'Choose a custom name for ${widget.peer.formattedId}:',
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 12.5,
                  color: p.fgSecondary,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('favorite_name_input'),
                controller: _nameCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: isFa ? 'مثلاً سیستم دفتر یا سرور شرکت' : 'e.g. Office PC',
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _createShortcut = !_createShortcut),
                child: Row(
                  children: [
                    Checkbox(
                      key: const ValueKey('favorite_shortcut_checkbox'),
                      value: _createShortcut,
                      activeColor: p.violet,
                      onChanged: (v) =>
                          setState(() => _createShortcut = v ?? false),
                    ),
                    Expanded(
                      child: Text(
                        s.t('create_desktop_shortcut'),
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: p.fg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(isFa ? 'انصراف' : 'Cancel'),
          ),
          FilledButton(
            key: const ValueKey('favorite_save_btn'),
            style: FilledButton.styleFrom(backgroundColor: p.violet),
            onPressed: () => Navigator.of(context).pop((
              name: _nameCtrl.text.trim(),
              createShortcut: _createShortcut,
            )),
            child: Text(isFa ? 'ذخیره' : 'Save'),
          ),
        ],
      ),
    );
  }
}
