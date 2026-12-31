import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/injadesk/features.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/settings/inja_settings_view.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:flutter_hbb/injadesk/version.dart';
import 'package:flutter_hbb/injadesk/widgets/inja_password_lock_dialog.dart';
import 'package:flutter_hbb/injadesk/widgets/inja_quick_share_dialog.dart';

/// Unified Cross-Platform Touch Shell for Android & iOS (Sub-Phase 4.6).
/// Shares 100% of [InjaAppController], [InjaTheme], [InjaStrings], Damm checksums,
/// Dual Checkmarks, Smart RTL/LTR Caret, Privacy-by-Default, and Settings with Windows!
class InjaMobileShell extends StatefulWidget {
  final InjaAppController controller;
  final VoidCallback? onOpenLoginModal;
  final VoidCallback? onOpenAndroidServiceControl;

  const InjaMobileShell({
    super.key,
    required this.controller,
    this.onOpenLoginModal,
    this.onOpenAndroidServiceControl,
  });

  @override
  State<InjaMobileShell> createState() => _InjaMobileShellState();
}

class _InjaMobileShellState extends State<InjaMobileShell> {
  int _navIndex = 0;
  final TextEditingController _targetCtrl = TextEditingController();

  InjaAppController get c => widget.controller;

  @override
  void dispose() {
    _targetCtrl.dispose();
    super.dispose();
  }

  void _triggerConnect() {
    final v = c.target;
    if (!v.canConnect) return;
    final id = v.resolvedNumericId ?? normalizeNumericId(v.rawInput);
    if (id.isEmpty) return;
    c.onConnectPeer?.call(
      id,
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
        final isFa = c.lang == InjaLang.fa;
        final p = c.isDark ? InjaPalette.dark : InjaPalette.light;

        return AnimatedTheme(
          duration: InjaTheme.themeTransitionDuration,
          data: InjaTheme.build(c.isDark ? Brightness.dark : Brightness.light),
          child: Directionality(
            textDirection: s.direction,
            child: Scaffold(
              backgroundColor: p.bg,
              appBar: AppBar(
                backgroundColor: p.surface,
                elevation: 0,
                title: Row(
                  children: [
                    Image.asset(
                      'assets/injadesk/app_icon.png',
                      width: 26,
                      height: 26,
                      errorBuilder: (_, __, ___) =>
                          Icon(Icons.desktop_windows_rounded, color: p.violet, size: 22),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isFa ? kInjaDeskAppNameFa : kInjaDeskAppNameEn,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: p.fg,
                      ),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    key: const ValueKey('mobile_lang_toggle'),
                    onPressed: c.toggleLang,
                    child: Text(isFa ? 'EN' : 'FA',
                        style: TextStyle(fontWeight: FontWeight.w800, color: p.violet)),
                  ),
                  IconButton(
                    key: const ValueKey('mobile_theme_toggle'),
                    onPressed: c.toggleTheme,
                    icon: Icon(
                      c.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                      color: c.isDark ? p.amber : p.indigo,
                    ),
                  ),
                  if (!c.isLoggedIn)
                    IconButton(
                      key: const ValueKey('mobile_login_btn'),
                      tooltip: s.t('login_register'),
                      onPressed: widget.onOpenLoginModal,
                      icon: Icon(Icons.person_outline_rounded, color: p.violet),
                    ),
                ],
              ),
              body: Container(
                decoration: BoxDecoration(gradient: p.canvasGradient),
                child: _buildBody(context, p, s, isFa),
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: _navIndex,
                backgroundColor: p.surface,
                indicatorColor: p.violetSoft,
                onDestinationSelected: (idx) => setState(() => _navIndex = idx),
                destinations: [
                  NavigationDestination(
                    key: const ValueKey('mobile_nav_connect'),
                    icon: const Icon(Icons.rocket_launch_outlined),
                    selectedIcon: Icon(Icons.rocket_launch_rounded, color: p.violet),
                    label: isFa ? 'اتصال' : 'Connect',
                  ),
                  NavigationDestination(
                    key: const ValueKey('mobile_nav_share'),
                    icon: const Icon(Icons.screen_share_outlined),
                    selectedIcon: Icon(Icons.screen_share_rounded, color: p.violet),
                    label: isFa ? 'دستگاه من' : 'My Device',
                  ),
                  NavigationDestination(
                    key: const ValueKey('mobile_nav_devices'),
                    icon: const Icon(Icons.devices_outlined),
                    selectedIcon: Icon(Icons.devices_rounded, color: p.violet),
                    label: isFa ? 'دستگاه‌ها' : 'Devices',
                  ),
                  NavigationDestination(
                    key: const ValueKey('mobile_nav_settings'),
                    icon: const Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings_rounded, color: p.violet),
                    label: isFa ? 'تنظیمات' : 'Settings',
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    InjaPalette p,
    InjaStrings s,
    bool isFa,
  ) {
    if (_navIndex == 3) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: InjaSettingsView(
          controller: c,
          onBack: () => setState(() => _navIndex = 0),
          onOpenLoginModal: widget.onOpenLoginModal,
        ),
      );
    }

    if (_navIndex == 1) {
      final visibleAlias = c.myVisibleAliasPhrase;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InjaTheme.glassCard(
            palette: p,
            highlighted: true,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('my_id_card_title'),
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyHeadingFa,
                    fontSize: 16,
                    color: p.fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: c.isGeneratingId
                          ? Text(
                              s.t('generating_id'),
                              key: const ValueKey('mobile_my_id_text'),
                              textDirection: s.direction,
                              style: TextStyle(
                                fontFamily: InjaTheme.fontFamilyFa,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: p.indigo,
                              ),
                            )
                          : Align(
                              alignment: isFa ? Alignment.centerRight : Alignment.centerLeft,
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: SelectableText(
                                  c.myFormattedId,
                                  key: const ValueKey('mobile_my_id_text'),
                                  style: TextStyle(
                                    fontFamily: InjaTheme.fontFamilyCode,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w700,
                                    color: p.fg,
                                  ),
                                ),
                              ),
                            ),
                    ),
                    IconButton(
                      onPressed: c.isGeneratingId
                          ? null
                          : () => Clipboard.setData(ClipboardData(text: c.myFormattedId)),
                      icon: Icon(Icons.copy_rounded, color: p.violet),
                    ),
                  ],
                ),
                if (InjaFeatures.phraseAliasEnabled) ...[
                  const SizedBox(height: 8),
                  if (visibleAlias != null)
                    Chip(
                      backgroundColor: p.violetSoft,
                      label: Text(
                        visibleAlias,
                        style: TextStyle(color: p.violet, fontWeight: FontWeight.w700),
                      ),
                    )
                  else
                    TextButton.icon(
                      onPressed: widget.onOpenLoginModal,
                      icon: Icon(Icons.lock_outline_rounded, size: 16, color: p.indigo),
                      label: Text(s.t('login_to_view_alias')),
                    ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: isFa ? Alignment.centerRight : Alignment.centerLeft,
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            c.myTempPassword,
                            style: TextStyle(
                              fontFamily: InjaTheme.fontFamilyCode,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: p.fg,
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: s.t('pw_lock_tooltip'),
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => InjaPasswordLockDialog(controller: c),
                      ),
                      icon: Icon(
                        c.isPasswordLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                        color: c.isPasswordLocked ? p.amber : p.indigo,
                      ),
                    ),
                    IconButton(
                      tooltip: c.isPasswordLocked
                          ? s.t('pw_lock_disabled_refresh')
                          : (isFa ? 'تولید رمز جدید' : 'Regenerate password'),
                      onPressed: c.isPasswordLocked ? null : () => c.refreshTempPassword(),
                      icon: Icon(
                        Icons.autorenew_rounded,
                        color: c.isPasswordLocked ? p.fgMuted.withOpacity(0.4) : p.fgSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: c.isGeneratingId
                        ? null
                        : () => showDialog<void>(
                              context: context,
                              builder: (_) => InjaQuickShareDialog(
                                controller: c,
                                onRequestLogin: widget.onOpenLoginModal,
                              ),
                            ),
                    icon: Icon(Icons.qr_code_2_rounded, color: p.violet),
                    label: Text(
                      s.t('quick_share_btn'),
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontWeight: FontWeight.w800,
                        color: p.violet,
                      ),
                    ),
                  ),
                ),
                if (widget.onOpenAndroidServiceControl != null) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: p.violet),
                      onPressed: widget.onOpenAndroidServiceControl,
                      icon: const Icon(Icons.play_circle_outline_rounded),
                      label: Text(
                        isFa ? 'مدیریت سرویس اشتراک صفحه اندروید' : 'Android Screen Share Service',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    if (_navIndex == 2) {
      final list = [...c.favoritePeers, ...c.accountDevices, ...c.recentPeers];
      return ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: list.isEmpty ? 1 : list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  isFa ? 'هنوز دستگاهی ثبت نشده است.' : 'No saved or recent devices yet.',
                  style: TextStyle(color: p.fgMuted),
                ),
              ),
            );
          }
          final peer = list[i];
          return InjaTheme.glassCard(
            palette: p,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.circle,
                size: 12,
                color: peer.isOnline ? p.emerald : p.coral,
              ),
              title: Text(peer.smartTitle, style: TextStyle(fontWeight: FontWeight.w800, color: p.fg)),
              subtitle: Text(
                peer.visibleAliasOrNull != null
                    ? '${peer.formattedId} • ${peer.visibleAliasOrNull}'
                    : peer.formattedId,
                style: TextStyle(fontSize: 12, color: p.fgMuted),
              ),
              trailing: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: p.violet),
                onPressed: () => c.onConnectPeer?.call(
                  peer.numericId,
                  displayTitle: peer.smartTitle,
                  viewOnly: false,
                ),
                child: Text(isFa ? 'اتصال' : 'Connect'),
              ),
            ),
          );
        },
      );
    }

    // Tab 0: Connect Target + Privacy Strip
    final v = c.target;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        InjaTheme.glassCard(
          palette: p,
          highlighted: true,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.rocket_launch_rounded, color: p.violet, size: 19),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      s.t('target_input_hint'),
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyHeadingFa,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: p.fg,
                      ),
                    ),
                  ),
                  Icon(
                    v.isCodeInvalid
                        ? Icons.cancel_rounded
                        : Icons.check_circle_rounded,
                    key: const ValueKey('mobile_tick_1'),
                    size: 18,
                    color: v.tick1ValidStructure
                        ? p.emerald
                        : v.isCodeInvalid
                            ? p.coral
                            : v.tick1NetworkError
                                ? p.amber
                                : v.tick1CheckingServer
                                    ? p.cyan
                                    : p.borderStrong,
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.done_all_rounded,
                    key: const ValueKey('mobile_tick_2'),
                    size: 19,
                    color: v.tick2Online ? p.emerald : p.borderStrong,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Directionality(
                textDirection: InjaFeatures.phraseAliasEnabled
                    ? detectSmartInputDirection(
                        _targetCtrl.text,
                        defaultIsRtl: isFa,
                      )
                    : TextDirection.ltr,
                child: TextField(
                  key: const ValueKey('mobile_target_input'),
                  controller: _targetCtrl,
                  onChanged: c.onTargetInputChanged,
                  onSubmitted: (_) => _triggerConnect(),
                  keyboardType: InjaFeatures.phraseAliasEnabled
                      ? TextInputType.text
                      : TextInputType.number,
                  inputFormatters: InjaFeatures.phraseAliasEnabled
                      ? null
                      : const [InjaTenDigitIdFormatter()],
                  textAlign: InjaFeatures.phraseAliasEnabled
                      ? TextAlign.start
                      : TextAlign.left,
                  style: TextStyle(
                    fontFamily: InjaFeatures.phraseAliasEnabled
                        ? InjaTheme.fontFamilyFa
                        : InjaTheme.fontFamilyCode,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: p.fg,
                  ),
                  decoration: InputDecoration(
                    hintText: s.t('target_input_placeholder'),
                    hintTextDirection: InjaFeatures.phraseAliasEnabled
                        ? s.direction
                        : TextDirection.ltr,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: v.canConnect ? p.brandGradient : null,
                    color: v.canConnect ? null : p.bgSubtle,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ElevatedButton.icon(
                    key: const ValueKey('mobile_connect_btn'),
                    onPressed: v.canConnect ? _triggerConnect : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      disabledBackgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      s.t('connect_btn'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Privacy-by-Default compact mobile toggles
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              label: Text(s.t('privacy_speaker')),
              selected: c.speakerEnabled,
              onSelected: (val) => c.setPrivacyControls(speaker: val),
            ),
            FilterChip(
              label: Text(s.t('privacy_mic')),
              selected: c.micEnabled,
              onSelected: (val) => c.setPrivacyControls(mic: val),
            ),
            FilterChip(
              label: Text(s.t('privacy_clipboard')),
              selected: c.clipboardEnabled,
              onSelected: (val) => c.setPrivacyControls(clipboard: val),
            ),
          ],
        ),
      ],
    );
  }
}
