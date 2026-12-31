import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/version.dart';
import 'package:flutter_hbb/injadesk/widgets/inja_custom_password_dialog.dart';

/// In-Window Settings page (v2.1 — Two-Column Desktop Grid + High-Contrast Switches):
/// - Opens smoothly inside the exact same Main Window (zero separate popup windows)
/// - Displays 2 options per row on desktop (>= 640px) and adapts to 1 column on narrow/mobile screens
/// - Crisp high-contrast OFF switches clearly distinguishable from truly disabled options
class InjaSettingsView extends StatelessWidget {
  final InjaAppController controller;
  final VoidCallback onBack;
  final Future<String?> Function(String currentDir)? onPickDirectory;
  final VoidCallback? onOpenLegacyExpertSettings;
  final VoidCallback? onOpenLoginModal;
  final Future<bool> Function(String password)? onApplyLocalPermanentPassword;
  final Future<void> Function()? onClearLocalPermanentPassword;

  const InjaSettingsView({
    super.key,
    required this.controller,
    required this.onBack,
    this.onPickDirectory,
    this.onOpenLegacyExpertSettings,
    this.onOpenLoginModal,
    this.onApplyLocalPermanentPassword,
    this.onClearLocalPermanentPassword,
  });

  Future<void> _handleCustomPasswordToggle(
    BuildContext context,
    bool desired,
  ) async {
    if (controller.isPortable) return;
    if (!controller.isLoggedIn) {
      await showDialog<bool>(
        context: context,
        builder: (_) => InjaCustomPasswordLoginRequiredDialog(
          lang: controller.lang,
          onOpenLoginModal: onOpenLoginModal,
        ),
      );
      return;
    }

    final mode = desired
        ? InjaCustomPasswordDialogMode.enable
        : InjaCustomPasswordDialogMode.disable;
    await _openCustomPasswordDialog(context, mode);
  }

  Future<void> _openCustomPasswordDialog(
    BuildContext context,
    InjaCustomPasswordDialogMode mode,
  ) async {
    if (!controller.isLoggedIn) {
      await showDialog<bool>(
        context: context,
        builder: (_) => InjaCustomPasswordLoginRequiredDialog(
          lang: controller.lang,
          onOpenLoginModal: onOpenLoginModal,
        ),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => InjaCustomPasswordDialog(
        controller: controller,
        initialMode: mode,
        onApplyLocalPermanentPassword: onApplyLocalPermanentPassword,
        onClearLocalPermanentPassword: onClearLocalPermanentPassword,
      ),
    );
    if (ok == true && context.mounted) {
      final isFa = controller.lang == InjaLang.fa;
      final p = InjaTheme.paletteOf(context);
      final msg = controller.customPasswordEnabled
          ? (isFa
              ? 'پسورد اختصاصی شما با موفقیت رمزنگاری و در کنار رمز موقت فعال شد.'
              : 'Your custom password was encrypted and activated alongside the temporary password.')
          : (isFa
              ? 'پسورد اختصاصی با موفقیت غیرفعال شد.'
              : 'Custom password disabled successfully.');
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: controller.customPasswordEnabled ? p.emerald : p.indigo,
            content: Text(
              msg,
              style: const TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12.5,
                color: Colors.white,
              ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final s = controller.strings;
        final isFa = controller.lang == InjaLang.fa;
        final p = InjaTheme.paletteOf(context);
        final st = controller.settings;

        return Column(
          children: [
            // Sub-header with Back button (responsive across Desktop & Mobile)
            Align(
              alignment: isFa ? Alignment.centerRight : Alignment.centerLeft,
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('settings_back_btn'),
                    onPressed: onBack,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: p.borderStrong),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    icon: Icon(
                      isFa ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
                      size: 16,
                      color: p.fg,
                    ),
                    label: Text(
                      isFa ? 'بازگشت به صفحه اصلی' : 'Back to Home',
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.fg,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.tune_rounded, color: p.violet, size: 20),
                      const SizedBox(width: 6),
                      Text(
                        isFa ? 'تنظیمات اینجادسک' : 'inJaDesk Settings',
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: p.fg,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${s.t('version_prefix')} $kInjaDeskDisplayVersion ($kInjaDeskBinaryVersion)',
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 11.5,
                      color: p.fgMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Scrollable Two-Column Simple + Advanced Settings
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final twoCols = constraints.maxWidth >= 620;
                  return ListView(
                    key: const ValueKey('settings_list_view'),
                    padding: const EdgeInsets.only(bottom: 12),
                    children: [
                      // 0. Account Custom Remote Password (Exclusive to registered users; runs alongside temp password)
                      _sectionCard(
                        p: p,
                        icon: Icons.vpn_key_rounded,
                        title: isFa
                            ? 'امنیت اتصال و پسورد اختصاصی حساب'
                            : 'Connection Security & Personal Custom Password',
                        child: _buildCustomPasswordSection(
                          context: context,
                          p: p,
                          isFa: isFa,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 1. General, Startup & Recording
                      _sectionCard(
                        p: p,
                        icon: Icons.bolt_rounded,
                        title: isFa
                            ? 'تنظیمات پایه، اجرای روزمره و ضبط جلسه'
                            : 'Everyday Basics, Startup & Recording',
                        child: _twoColumnGrid(
                          twoCols: twoCols,
                          items: [
                            _switchTile(
                              p: p,
                              title: isFa
                                  ? 'اجرای خودکار همراه با روشن شدن ویندوز'
                                  : 'Start automatically with Windows',
                              subtitle: isFa
                                  ? 'آماده بودن سرویس پس‌زمینه برای اتصال سریع'
                                  : 'Keep background service ready on boot',
                              value: st.startWithWindows,
                              enabled: !controller.isPortable,
                              onChanged: (v) => controller.updateSettings(
                                st.copyWith(startWithWindows: v),
                              ),
                            ),
                            _switchTile(
                              p: p,
                              title: isFa
                                  ? 'انتقال به سیستم‌تری هنگام بستن پنجره'
                                  : 'Minimize to System Tray on close',
                              subtitle: isFa
                                  ? 'مخفی شدن پنجره بدون قطع شدن نشست ریموت'
                                  : 'Keep running quietly in background',
                              value: st.closeToTray,
                              onChanged: (v) => controller.updateSettings(
                                st.copyWith(closeToTray: v),
                              ),
                            ),
                            _switchTile(
                              p: p,
                              title: isFa
                                  ? 'قفل خودکار ویندوز پس از قطع اتصال'
                                  : 'Lock Windows when remote ends',
                              subtitle: isFa
                                  ? 'افزایش امنیت سیستم در محیط‌های کاری'
                                  : 'Engage Windows lock screen on disconnect',
                              value: st.lockWindowsOnDisconnect,
                              onChanged: (v) => controller.updateSettings(
                                st.copyWith(lockWindowsOnDisconnect: v),
                              ),
                            ),
                            _switchTile(
                              p: p,
                              title: isFa
                                  ? 'ضبط خودکار همه نشست‌های ریموت'
                                  : 'Auto-record all remote sessions',
                              subtitle: isFa
                                  ? 'ذخیره خودکار ویدیو با هاله موس و کلیک'
                                  : 'Save MP4 recordings with cursor halo',
                              value: st.autoRecordSessions,
                              onChanged: (v) => controller.updateSettings(
                                st.copyWith(autoRecordSessions: v),
                              ),
                            ),
                            _pathTile(
                              p: p,
                              isFa: isFa,
                              label: isFa
                                  ? 'مسیر ذخیره ضبط‌ها (inJa Record)'
                                  : 'Recordings Folder (inJa Record)',
                              path: st.recordDirectory,
                              onPick: () async {
                                final picked =
                                    await onPickDirectory?.call(st.recordDirectory);
                                if (picked != null && picked.isNotEmpty) {
                                  controller.updateSettings(
                                    st.copyWith(recordDirectory: picked),
                                  );
                                }
                              },
                            ),
                            _pathTile(
                              p: p,
                              isFa: isFa,
                              label: isFa
                                  ? 'مسیر ذخیره اسکرین‌شات‌ها (inJa Screen)'
                                  : 'Screenshots Folder (inJa Screen)',
                              path: st.screenshotDirectory,
                              onPick: () async {
                                final picked = await onPickDirectory
                                    ?.call(st.screenshotDirectory);
                                if (picked != null && picked.isNotEmpty) {
                                  controller.updateSettings(
                                    st.copyWith(screenshotDirectory: picked),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 2. Privacy-by-Default Overrides
                      _sectionCard(
                        p: p,
                        icon: Icons.shield_outlined,
                        title: isFa
                            ? 'سیاست پیش‌فرض صدا، میکروفون و وبکم'
                            : 'Default Audio, Microphone & Webcam Policy',
                        child: _twoColumnGrid(
                          twoCols: twoCols,
                          items: [
                            _switchTile(
                              p: p,
                              title: isFa
                                  ? 'همیشه اجازه صدای خروجی (اسپیکر)'
                                  : 'Always allow speaker output',
                              subtitle: isFa
                                  ? 'پیش‌فرض امن: خاموش در هر نشست جدید'
                                  : 'Safe default: OFF on every new session',
                              value: st.alwaysAllowSpeaker,
                              onChanged: (v) => controller.updateSettings(
                                st.copyWith(alwaysAllowSpeaker: v),
                              ),
                            ),
                            _switchTile(
                              p: p,
                              title: isFa
                                  ? 'همیشه اجازه میکروفون'
                                  : 'Always allow microphone',
                              subtitle: isFa
                                  ? 'پیش‌فرض امن: خاموش همراه با تایید کاربر'
                                  : 'Safe default: OFF with confirmation',
                              value: st.alwaysAllowMic,
                              onChanged: (v) => controller.updateSettings(
                                st.copyWith(alwaysAllowMic: v),
                              ),
                            ),
                            _switchTile(
                              p: p,
                              title: isFa
                                  ? 'همیشه اجازه وبکم'
                                  : 'Always allow webcam',
                              subtitle: isFa
                                  ? 'پیش‌فرض امن: خاموش و بازگشت پس از پایان نشست'
                                  : 'Safe default: OFF and auto-reset on end',
                              value: st.alwaysAllowWebcam,
                              onChanged: (v) => controller.updateSettings(
                                st.copyWith(alwaysAllowWebcam: v),
                              ),
                            ),
                            _privacyInfoTile(p: p, isFa: isFa),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 3. Advanced Settings Toggle (Spec §8 & §10.2)
                      InjaTheme.glassCard(
                        palette: p,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        child: Column(
                          children: [
                            InkWell(
                              key: const ValueKey('settings_advanced_toggle'),
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => controller.updateSettings(
                                st.copyWith(showAdvanced: !st.showAdvanced),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.engineering_rounded,
                                      color: p.indigo, size: 19),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      isFa
                                          ? 'تنظیمات پیشرفته'
                                          : 'Advanced Settings',
                                      style: TextStyle(
                                        fontFamily: InjaTheme.fontFamilyFa,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: p.fg,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    st.showAdvanced
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    color: p.fgMuted,
                                  ),
                                ],
                              ),
                            ),
                            if (st.showAdvanced) ...[
                              const SizedBox(height: 10),
                              _twoColumnGrid(
                                twoCols: twoCols,
                                items: [
                                  _switchTile(
                                    p: p,
                                    key: const ValueKey('adv_crash_telemetry_switch'),
                                    title: isFa
                                        ? 'ارسال خودکار گزارش خطاهای فنی'
                                        : 'Send anonymous crash reports',
                                    subtitle: isFa
                                        ? 'صرفاً Stack Trace و نسخه — بدون داده شخصی یا رمز'
                                        : 'Stack trace & version only — zero personal data',
                                    value: st.crashTelemetryEnabled,
                                    onChanged: (v) => controller.updateSettings(
                                      st.copyWith(crashTelemetryEnabled: v),
                                    ),
                                  ),
                                  _switchTile(
                                    p: p,
                                    title: isFa
                                        ? 'بایپس هوشمند شبکه ایران هنگام VPN'
                                        : 'Smart Iran route bypass with VPN',
                                    subtitle: isFa
                                        ? 'کاهش چشمگیر پینگ بین سیستم‌های داخل ایران'
                                        : 'Reduces latency for domestic peer links',
                                    value: st.iranVpnBypassEnabled,
                                    onChanged: (v) => controller.updateSettings(
                                      st.copyWith(iranVpnBypassEnabled: v),
                                    ),
                                  ),
                                ],
                              ),
                              if (onOpenLegacyExpertSettings != null) ...[
                                const SizedBox(height: 8),
                                Align(
                                  alignment: isFa
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: onOpenLegacyExpertSettings,
                                    icon: Icon(
                                      Icons.settings_applications_outlined,
                                      size: 16,
                                      color: p.indigo,
                                    ),
                                    label: Text(
                                      isFa
                                          ? 'تنظیمات تخصصی کدک، شبکه و پروکسی'
                                          : 'Expert Codec, Network & Proxy Options',
                                      style: TextStyle(
                                        fontFamily: InjaTheme.fontFamilyFa,
                                        fontSize: 12,
                                        color: p.indigo,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  /// Arranges [items] in clean 2-per-row pairs on desktop and 1-per-row on narrow screens.
  Widget _twoColumnGrid({
    required bool twoCols,
    required List<Widget> items,
  }) {
    if (!twoCols) {
      return Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            items[i],
          ],
        ],
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      final hasRight = i + 1 < items.length;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: items[i]),
              const SizedBox(width: 10),
              Expanded(child: hasRight ? items[i + 1] : const SizedBox.shrink()),
            ],
          ),
        ),
      );
      if (i + 2 < items.length) {
        rows.add(const SizedBox(height: 8));
      }
    }
    return Column(children: rows);
  }

  Widget _sectionCard({
    required InjaPalette p,
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return InjaTheme.glassCard(
      palette: p,
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: p.violet, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: p.fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          child,
        ],
      ),
    );
  }

  /// High-contrast interactive toggle pill that stays unmistakably interactive when OFF
  /// (clear medium-slate track + visible border + crisp white thumb with subtle indicator)
  /// vs clearly faded when truly disabled.
  Widget _buildClearSwitch({
    Key? key,
    required InjaPalette p,
    required bool value,
    required bool enabled,
    required ValueChanged<bool> onChanged,
  }) {
    final isDark = p.brightness == Brightness.dark;
    final trackColor = value
        ? p.violet
        : (isDark ? const Color(0xFF475569) : const Color(0xFF94A3B8));
    final trackBorder = value
        ? p.violet
        : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B));
    final thumbColor = Colors.white;

    final toggle = Semantics(
      toggled: value,
      enabled: enabled,
      child: GestureDetector(
        key: key,
        onTap: enabled ? () => onChanged(!value) : null,
        child: MouseRegion(
          cursor: enabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.forbidden,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            width: 48,
            height: 26,
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: trackBorder, width: 1.4),
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 19,
                height: 19,
                decoration: BoxDecoration(
                  color: thumbColor,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.42 : 0.24),
                      blurRadius: 4,
                      offset: const Offset(0, 1.5),
                    ),
                  ],
                ),
                child: Icon(
                  value ? Icons.check_rounded : Icons.remove_rounded,
                  size: 12,
                  color: value ? p.violet : const Color(0xFF64748B),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return enabled ? toggle : Opacity(opacity: 0.42, child: toggle);
  }

  Widget _switchTile({
    Key? key,
    required InjaPalette p,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    bool enabled = true,
  }) {
    final isDark = p.brightness == Brightness.dark;
    return Material(
      color: isDark ? p.bgSubtle.withOpacity(0.85) : p.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? () => onChanged(!value) : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: value
                  ? p.violet.withOpacity(isDark ? 0.55 : 0.35)
                  : p.borderStrong.withOpacity(isDark ? 0.7 : 0.85),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12.2,
                        fontWeight: FontWeight.w800,
                        color: enabled ? p.fg : p.fgMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 10.6,
                        color: p.fgMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _buildClearSwitch(
                key: key,
                p: p,
                value: value,
                enabled: enabled,
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pathTile({
    required InjaPalette p,
    required bool isFa,
    required String label,
    required String path,
    required VoidCallback onPick,
  }) {
    final isDark = p.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: isDark ? p.bgSubtle.withOpacity(0.85) : p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.borderStrong.withOpacity(isDark ? 0.7 : 0.85)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: p.fg,
                  ),
                ),
                const SizedBox(height: 3),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.8,
                      color: p.fgMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: onPick,
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: p.borderStrong),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(Icons.folder_open_rounded, size: 14, color: p.violet),
            label: Text(
              isFa ? 'تغییر' : 'Browse',
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: p.fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomPasswordSection({
    required BuildContext context,
    required InjaPalette p,
    required bool isFa,
  }) {
    final isDark = p.brightness == Brightness.dark;
    final enabled = controller.customPasswordEnabled;
    final isPortable = controller.isPortable;
    final isLoggedIn = controller.isLoggedIn;

    final subtitle = isPortable
        ? (isFa
            ? 'در نسخه پرتابل بدون اکانت، پسورد اختصاصی قابل ذخیره در حساب کاربری نیست.'
            : 'Portable mode does not store an account-bound custom password.')
        : !isLoggedIn
            ? (isFa
                ? 'مخصوص کاربران ثبت‌نامی — پس از ورود، در کنار رمز موقت فعال می‌شود و به شکل کاملاً رمزی و غیرقابل‌مشاهده روی سرور ذخیره می‌گردد.'
                : 'Registered accounts only — active alongside temporary password with irreversible server encryption.')
            : enabled
                ? (isFa
                    ? 'فعال در کنار رمز موقت • ذخیره یک‌طرفه و محرمانه بدون امکان مشاهده روی سرور • فراموشی فقط با ریست ایمیلی'
                    : 'Active alongside temporary password • One-way encrypted with zero server visibility • Reset via email if forgotten')
                : (isFa
                    ? 'در کنار رمز موقت فعال می‌شود (حداقل ۱۰ کاراکتر شامل حرف انگلیسی، عدد و یک کاراکتر ویژه مثل alireza@9090)'
                    : 'Works alongside your temporary password (min 10 chars: letter + digit + symbol, e.g. alireza@9090)');

    return Container(
      key: const ValueKey('settings_custom_password_card'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: enabled
            ? p.violetSoft.withOpacity(isDark ? 0.35 : 0.65)
            : (isDark ? p.bgSubtle.withOpacity(0.85) : p.surface),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: enabled
              ? p.violet.withOpacity(isDark ? 0.65 : 0.45)
              : p.borderStrong.withOpacity(isDark ? 0.7 : 0.85),
          width: enabled ? 1.3 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('settings_custom_password_tile'),
            borderRadius: BorderRadius.circular(10),
            onTap: isPortable
                ? null
                : () => _handleCustomPasswordToggle(context, !enabled),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 7,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            isFa
                                ? 'فعال‌سازی پسورد اختصاصی خودم'
                                : 'Enable my personal custom password',
                            style: TextStyle(
                              fontFamily: InjaTheme.fontFamilyFa,
                              fontSize: 12.8,
                              fontWeight: FontWeight.w800,
                              color: isPortable ? p.fgMuted : p.fg,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: enabled
                                  ? p.emeraldSoft
                                  : (!isLoggedIn ? p.amberSoft : p.violetSoft),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: (enabled
                                        ? p.emerald
                                        : (!isLoggedIn ? p.amber : p.violet))
                                    .withOpacity(0.4),
                              ),
                            ),
                            child: Text(
                              enabled
                                  ? (isFa ? 'فعال • رمزی' : 'Active • Encrypted')
                                  : (!isLoggedIn
                                      ? (isFa ? 'ویژه کاربران ثبت‌نامی' : 'Registered users')
                                      : (isFa ? 'غیرفعال' : 'Off')),
                              style: TextStyle(
                                fontFamily: InjaTheme.fontFamilyFa,
                                fontSize: 10.2,
                                fontWeight: FontWeight.w700,
                                color: enabled
                                    ? p.emerald
                                    : (!isLoggedIn ? p.amber : p.violet),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 10.9,
                          height: 1.45,
                          color: p.fgSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _buildClearSwitch(
                  key: const ValueKey('settings_custom_password_switch'),
                  p: p,
                  value: enabled,
                  enabled: !isPortable,
                  onChanged: (next) => _handleCustomPasswordToggle(context, next),
                ),
              ],
            ),
          ),
          if (enabled && isLoggedIn && !isPortable) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('settings_custom_password_change_btn'),
                  onPressed: () => _openCustomPasswordDialog(
                    context,
                    InjaCustomPasswordDialogMode.change,
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: p.violet.withOpacity(0.55)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(Icons.edit_rounded, size: 14, color: p.violet),
                  label: Text(
                    isFa ? 'تغییر پسورد اختصاصی' : 'Change Custom Password',
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 11.3,
                      fontWeight: FontWeight.w700,
                      color: p.violet,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('settings_custom_password_reset_btn'),
                  onPressed: () => _openCustomPasswordDialog(
                    context,
                    InjaCustomPasswordDialogMode.emailReset,
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: p.borderStrong),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    Icons.mark_email_read_outlined,
                    size: 14,
                    color: p.indigo,
                  ),
                  label: Text(
                    isFa ? 'فراموشی / ریست با ایمیل' : 'Forgot / Reset via Email',
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 11.3,
                      fontWeight: FontWeight.w700,
                      color: p.indigo,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _privacyInfoTile({required InjaPalette p, required bool isFa}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: p.emeraldSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.emerald.withOpacity(0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_rounded, size: 18, color: p.emerald),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isFa
                  ? 'حریم خصوصی پیش‌فرض: در پایان هر نشست ریموت، صدا، میکروفون و وبکم خودکار خاموش می‌شوند.'
                  : 'Privacy by Default: speaker, mic & webcam auto-reset to OFF when every session ends.',
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 10.8,
                fontWeight: FontWeight.w600,
                color: p.fgSecondary,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
