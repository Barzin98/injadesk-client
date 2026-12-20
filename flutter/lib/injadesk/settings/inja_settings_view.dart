import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/version.dart';

/// In-Window Settings page (Spec §8):
/// - Opens smoothly inside the exact same Main Window (zero separate popup windows)
/// - Default Simple view shows the 8 essential everyday settings
/// - Expandable "Advanced Settings" exposes Crash Telemetry opt-out, Iran VPN Bypass,
///   Smart Relay (ADR-013) status, and optional deep engine preferences.
class InjaSettingsView extends StatelessWidget {
  final InjaAppController controller;
  final VoidCallback onBack;
  final Future<String?> Function(String currentDir)? onPickDirectory;
  final VoidCallback? onOpenLegacyExpertSettings;

  const InjaSettingsView({
    super.key,
    required this.controller,
    required this.onBack,
    this.onPickDirectory,
    this.onOpenLegacyExpertSettings,
  });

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
            const SizedBox(height: 12),

            // Scrollable Simple + Advanced Settings cards
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  // 1. General & Startup
                  _sectionCard(
                    p: p,
                    icon: Icons.bolt_rounded,
                    title: isFa ? 'تنظیمات پایه و اجرای روزمره' : 'Everyday Basics & Startup',
                    children: [
                      _switchTile(
                        p: p,
                        title: isFa
                            ? 'اجرای خودکار همراه با روشن شدن ویندوز'
                            : 'Start automatically with Windows',
                        subtitle: isFa
                            ? 'آماده بودن سرویس پس‌زمینه برای اتصال سریع'
                            : 'Keep background service ready on system boot',
                        value: st.startWithWindows,
                        enabled: !controller.isPortable,
                        onChanged: (v) => controller.updateSettings(
                          st.copyWith(startWithWindows: v),
                        ),
                      ),
                      _divider(p),
                      _switchTile(
                        p: p,
                        title: isFa
                            ? 'انتقال به سیستم‌تری هنگام بستن پنجره'
                            : 'Minimize to System Tray on close',
                        subtitle: isFa
                            ? 'کلیک روی ضربدر پنجره را مخفی می‌کند تا ریموت قطع نشود'
                            : 'Keep inJaDesk running quietly in background',
                        value: st.closeToTray,
                        onChanged: (v) => controller.updateSettings(
                          st.copyWith(closeToTray: v),
                        ),
                      ),
                      _divider(p),
                      _switchTile(
                        p: p,
                        title: isFa
                            ? 'قفل خودکار ویندوز پس از قطع اتصال ریموت'
                            : 'Lock Windows automatically when remote session ends',
                        subtitle: isFa
                            ? 'افزایش امنیت سیستم در محیط‌های کاری و اداری'
                            : 'Automatically engage Windows lock screen after disconnect',
                        value: st.lockWindowsOnDisconnect,
                        onChanged: (v) => controller.updateSettings(
                          st.copyWith(lockWindowsOnDisconnect: v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 2. Recording & Screenshots (inJa Record & inJa Screen)
                  _sectionCard(
                    p: p,
                    icon: Icons.videocam_outlined,
                    title: isFa ? 'ضبط جلسه و اسکرین‌شات' : 'Session Recording & Screenshots',
                    children: [
                      _switchTile(
                        p: p,
                        title: isFa
                            ? 'ضبط خودکار همه نشست‌های ریموت'
                            : 'Auto-record all remote sessions',
                        subtitle: isFa
                            ? 'ذخیره خودکار ویدیو با هاله زرد موس و کلیک قرمز'
                            : 'Automatically save MP4 recordings with cursor/click halo',
                        value: st.autoRecordSessions,
                        onChanged: (v) => controller.updateSettings(
                          st.copyWith(autoRecordSessions: v),
                        ),
                      ),
                      _divider(p),
                      _pathRow(
                        p: p,
                        isFa: isFa,
                        label: isFa ? 'مسیر ذخیره ضبط‌ها (inJa Record)' : 'Recordings Folder (inJa Record)',
                        path: st.recordDirectory,
                        onPick: () async {
                          final picked = await onPickDirectory?.call(st.recordDirectory);
                          if (picked != null && picked.isNotEmpty) {
                            controller.updateSettings(st.copyWith(recordDirectory: picked));
                          }
                        },
                      ),
                      _divider(p),
                      _pathRow(
                        p: p,
                        isFa: isFa,
                        label: isFa ? 'مسیر ذخیره اسکرین‌شات‌ها (inJa Screen)' : 'Screenshots Folder (inJa Screen)',
                        path: st.screenshotDirectory,
                        onPick: () async {
                          final picked = await onPickDirectory?.call(st.screenshotDirectory);
                          if (picked != null && picked.isNotEmpty) {
                            controller.updateSettings(st.copyWith(screenshotDirectory: picked));
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 3. Privacy-by-Default Overrides
                  _sectionCard(
                    p: p,
                    icon: Icons.shield_outlined,
                    title: isFa
                        ? 'سیاست پیش‌فرض صدا، میکروفون و وبکم'
                        : 'Default Audio, Microphone & Webcam Policy',
                    children: [
                      _switchTile(
                        p: p,
                        title: isFa ? 'همیشه اجازه صدای خروجی (اسپیکر)' : 'Always allow speaker output',
                        subtitle: isFa
                            ? 'پیش‌فرض امن: خاموش در هر نشست جدید'
                            : 'Safe default: OFF on every new session',
                        value: st.alwaysAllowSpeaker,
                        onChanged: (v) => controller.updateSettings(
                          st.copyWith(alwaysAllowSpeaker: v),
                        ),
                      ),
                      _divider(p),
                      _switchTile(
                        p: p,
                        title: isFa ? 'همیشه اجازه میکروفون' : 'Always allow microphone',
                        subtitle: isFa
                            ? 'پیش‌فرض امن: خاموش همراه با تایید کاربر'
                            : 'Safe default: OFF with confirmation dialog',
                        value: st.alwaysAllowMic,
                        onChanged: (v) => controller.updateSettings(
                          st.copyWith(alwaysAllowMic: v),
                        ),
                      ),
                      _divider(p),
                      _switchTile(
                        p: p,
                        title: isFa ? 'همیشه اجازه وبکم' : 'Always allow webcam',
                        subtitle: isFa
                            ? 'پیش‌فرض امن: خاموش و بازگشت خودکار پس از پایان نشست'
                            : 'Safe default: OFF and auto-reset on session end',
                        value: st.alwaysAllowWebcam,
                        onChanged: (v) => controller.updateSettings(
                          st.copyWith(alwaysAllowWebcam: v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 4. Advanced Settings Toggle (Spec §8 & §10.2)
                  InjaTheme.glassCard(
                    palette: p,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                              Icon(Icons.engineering_rounded, color: p.indigo, size: 19),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isFa ? 'تنظیمات پیشرفته' : 'Advanced Settings',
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
                          _divider(p),
                          _switchTile(
                            p: p,
                            key: const ValueKey('adv_crash_telemetry_switch'),
                            title: isFa
                                ? 'ارسال خودکار گزارش خطاهای فنی (Crash Telemetry)'
                                : 'Send anonymous technical crash reports',
                            subtitle: isFa
                                ? 'صرفاً شامل Stack Trace و نسخه برنامه — بدون هیچ داده شخصی یا رمز'
                                : 'Stack trace & version only — strictly zero personal data or passwords',
                            value: st.crashTelemetryEnabled,
                            onChanged: (v) => controller.updateSettings(
                              st.copyWith(crashTelemetryEnabled: v),
                            ),
                          ),
                          _divider(p),
                          _switchTile(
                            p: p,
                            title: isFa
                                ? 'بایپس هوشمند شبکه ایران هنگام روشن بودن VPN'
                                : 'Smart Iran direct route bypass when VPN is active',
                            subtitle: isFa
                                ? 'کاهش چشمگیر پینگ بین سیستم‌های داخل ایران (ADR-016)'
                                : 'Reduces latency dramatically for domestic peer connections',
                            value: st.iranVpnBypassEnabled,
                            onChanged: (v) => controller.updateSettings(
                              st.copyWith(iranVpnBypassEnabled: v),
                            ),
                          ),
                          if (onOpenLegacyExpertSettings != null) ...[
                            _divider(p),
                            Align(
                              alignment: isFa ? Alignment.centerRight : Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: onOpenLegacyExpertSettings,
                                icon: Icon(Icons.settings_applications_outlined,
                                    size: 16, color: p.indigo),
                                label: Text(
                                  isFa
                                      ? 'تنظیمات تخصصی کدک، شبکه و پروکسی'
                                      : 'Expert Codec, Network & Proxy Options',
                                  style: TextStyle(
                                    fontFamily: InjaTheme.fontFamilyFa,
                                    fontSize: 12,
                                    color: p.indigo,
                                    fontWeight: FontWeight.w600,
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
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _sectionCard({
    required InjaPalette p,
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return InjaTheme.glassCard(
      palette: p,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: enabled ? p.fg : p.fgMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 11,
                    color: p.fgMuted,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            key: key,
            value: value,
            activeColor: p.violet,
            onChanged: enabled ? onChanged : null,
          ),
        ],
      ),
    );
  }

  Widget _pathRow({
    required InjaPalette p,
    required bool isFa,
    required String label,
    required String path,
    required VoidCallback onPick,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: p.fg,
                  ),
                ),
                const SizedBox(height: 3),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    path,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            icon: Icon(Icons.folder_open_rounded, size: 15, color: p.violet),
            label: Text(
              isFa ? 'تغییر مسیر' : 'Browse',
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 11.5,
                color: p.fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(InjaPalette p) => Divider(height: 12, color: p.border);
}
