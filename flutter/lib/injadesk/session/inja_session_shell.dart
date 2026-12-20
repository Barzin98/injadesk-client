import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/session/inja_session_models.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/version.dart';

/// Unified Single-Window Remote Desktop Shell (INJADESK-SPEC-V1 §9):
/// - Ultra-slim titlebar + thin purple window frame in windowed mode
/// - Left layout: Logo + `inJaDesk`, Fullscreen toggle, smart-titled tabs with `×`, `+` button
///   (Guest: 1 tab with friendly non-disruptive login prompt; Logged-In: 3 tabs)
/// - True Fullscreen: 2px Purple Breathing Border (`100% <-> 20%`, 3-second cycle) +
///   top-center floating hover bar with numbered `1`, `2`, `3` tabs (1s hover tooltip) & big `×` Close All
/// - Pro Remote Toolbar: REC (blinking red + Pause/Resume + yellow mouse halo & red click halo),
///   Screenshot, Support Chat (docked right drawer + destination bubble), Voice Call, View Camera,
///   Lock Remote Input, One-Button Privacy Mode, Clipboard Sync, Switch Sides, Lightning Quick Actions,
///   Drag & Drop file zone, Ping + P2P/Relay badge, and Auto-Reconnect overlay!
class InjaSessionShell extends StatefulWidget {
  final InjaSessionController sessionController;
  final InjaLang lang;
  final bool isLoggedIn;
  final bool isPortable;
  final Widget Function(BuildContext context, InjaRemoteTab tab)? remoteCanvasBuilder;
  final VoidCallback? onRequestLoginNonDisruptive;
  final VoidCallback? onRequestNewTabPeerPicker;
  final Future<void> Function(InjaRemoteTab tab)? onTakeScreenshot;
  final Future<void> Function(InjaRemoteTab tab, bool recording, bool paused)?
      onRecordingChanged;
  final Future<void> Function(InjaRemoteTab tab, bool enabled)? onPrivacyModeChanged;
  final Future<void> Function(InjaRemoteTab tab, bool locked)? onRemoteInputLockChanged;
  final Future<void> Function(InjaRemoteTab tab)? onSwitchSides;
  final Future<void> Function(InjaRemoteTab tab)? onSendCtrlAltDel;
  final Future<void> Function(InjaRemoteTab tab)? onRequestUacElevation;
  final Future<void> Function(InjaRemoteTab tab, List<String> filePaths)? onFilesDropped;
  final VoidCallback? onToggleFullscreenOs;
  final Widget Function(Widget child)? titleBarWrapper;

  const InjaSessionShell({
    super.key,
    required this.sessionController,
    required this.lang,
    required this.isLoggedIn,
    this.isPortable = false,
    this.remoteCanvasBuilder,
    this.onRequestLoginNonDisruptive,
    this.onRequestNewTabPeerPicker,
    this.onTakeScreenshot,
    this.onRecordingChanged,
    this.onPrivacyModeChanged,
    this.onRemoteInputLockChanged,
    this.onSwitchSides,
    this.onSendCtrlAltDel,
    this.onRequestUacElevation,
    this.onFilesDropped,
    this.onToggleFullscreenOs,
    this.titleBarWrapper,
  });

  @override
  State<InjaSessionShell> createState() => _InjaSessionShellState();
}

class _InjaSessionShellState extends State<InjaSessionShell>
    with TickerProviderStateMixin {
  late final AnimationController _breathingCtrl;
  late final AnimationController _recBlinkCtrl;
  final TextEditingController _chatCtrl = TextEditingController();
  Offset? _cursorPos;
  bool _clickHaloActive = false;
  Timer? _clickHaloTimer;

  InjaSessionController get sc => widget.sessionController;
  bool get _isFa => widget.lang == InjaLang.fa;
  InjaStrings get _s => InjaStrings(widget.lang);

  @override
  void initState() {
    super.initState();
    // Spec §9.1: 3-second purple breathing border cycle (100% <-> 20%)
    _breathingCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _recBlinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _syncAnimations();
    sc.addListener(_syncAnimations);
  }

  void _syncAnimations() {
    if (sc.isFullscreen) {
      if (!_breathingCtrl.isAnimating) {
        _breathingCtrl.repeat(reverse: true);
      }
    } else if (_breathingCtrl.isAnimating) {
      _breathingCtrl.stop();
    }

    final tab = sc.activeTab;
    final recActive = tab != null && tab.isRecording && !tab.isRecordingPaused;
    if (recActive) {
      if (!_recBlinkCtrl.isAnimating) {
        _recBlinkCtrl.repeat(reverse: true);
      }
    } else if (_recBlinkCtrl.isAnimating) {
      _recBlinkCtrl.stop();
    }
  }

  @override
  void dispose() {
    _clickHaloTimer?.cancel();
    sc.removeListener(_syncAnimations);
    _breathingCtrl.dispose();
    _recBlinkCtrl.dispose();
    _chatCtrl.dispose();
    super.dispose();
  }

  void _handleAddTabPressed(BuildContext context) {
    final p = InjaTheme.paletteOf(context);
    if (!widget.isLoggedIn && sc.tabs.isNotEmpty) {
      // Spec §9.1: friendly non-disruptive guest prompt to sign in for 3 simultaneous tabs
      showDialog<void>(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: _s.direction,
          child: AlertDialog(
            backgroundColor: p.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Icon(Icons.tab_rounded, color: p.violet),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _s.t('guest_multi_tab_title'),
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
            content: Text(
              _s.t('guest_multi_tab_body'),
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 13,
                height: 1.65,
                color: p.fgSecondary,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(_isFa ? 'فعلاً نه' : 'Not now'),
              ),
              FilledButton.icon(
                key: const ValueKey('guest_multitab_login_btn'),
                style: FilledButton.styleFrom(backgroundColor: p.violet),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  widget.onRequestLoginNonDisruptive?.call();
                },
                icon: const Icon(Icons.login_rounded, size: 17),
                label: Text(_s.t('login_register')),
              ),
            ],
          ),
        ),
      );
      return;
    }

    if (widget.isLoggedIn && sc.tabs.length >= 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            _isFa
                ? 'حداکثر ۳ نشست ریموت هم‌زمان در پلن فعلی باز است.'
                : 'Maximum of 3 concurrent remote tabs reached.',
          ),
        ),
      );
      return;
    }

    widget.onRequestNewTabPeerPicker?.call();
  }

  Future<void> _confirmCloseAllSessions(BuildContext context) async {
    final p = InjaTheme.paletteOf(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: _s.direction,
        child: AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: p.warningBorder, width: 1.8),
          ),
          title: Text(
            _isFa ? 'بستن تمامی نشست‌های ریموت' : 'Close All Remote Sessions',
            style: TextStyle(
              fontFamily: InjaTheme.fontFamilyFa,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: p.fg,
            ),
          ),
          content: Text(
            _isFa
                ? 'آیا مطمئن هستید که می‌خواهید تمامی ${sc.tabs.length} نشست فعال را ببندید؟'
                : 'Close all ${sc.tabs.length} active remote sessions?',
            style: TextStyle(fontSize: 13, color: p.fgSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(_isFa ? 'انصراف' : 'Cancel'),
            ),
            FilledButton(
              key: const ValueKey('confirm_close_all_sessions_btn'),
              style: FilledButton.styleFrom(backgroundColor: p.coral),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(_isFa ? 'بله، همه را ببند' : 'Close All'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      sc.closeAllTabs();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: sc,
      builder: (context, _) {
        final p = InjaTheme.paletteOf(context);
        final tab = sc.activeTab;
        if (tab == null) return const SizedBox.shrink();

        final shellContent = Column(
          children: [
            if (!sc.isFullscreen) _buildSlimWindowedTabBar(context, p, tab),
            if (!sc.isFullscreen) _buildProToolsBar(context, p, tab),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        // Main Remote Desktop Canvas + Mouse Recording Halo overlay
                        Positioned.fill(
                          child: Listener(
                            onPointerHover: (ev) {
                              if (tab.isRecording && !tab.isRecordingPaused) {
                                setState(() => _cursorPos = ev.localPosition);
                              }
                            },
                            onPointerDown: (ev) {
                              if (tab.isRecording && !tab.isRecordingPaused) {
                                _clickHaloTimer?.cancel();
                                setState(() {
                                  _cursorPos = ev.localPosition;
                                  _clickHaloActive = true;
                                });
                                _clickHaloTimer = Timer(
                                  const Duration(milliseconds: 260),
                                  () {
                                    if (mounted) {
                                      setState(() => _clickHaloActive = false);
                                    }
                                  },
                                );
                              }
                            },
                            child: widget.remoteCanvasBuilder?.call(context, tab) ??
                                Container(
                                  color: const Color(0xFF0A0F1D),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '${tab.displayTitle} (${tab.peerId})',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                          ),
                        ),

                        // Yellow Mouse Halo & Red Click Halo during active REC (Spec §9.2)
                        if (tab.isRecording &&
                            !tab.isRecordingPaused &&
                            _cursorPos != null)
                          Positioned(
                            left: _cursorPos!.dx - 20,
                            top: _cursorPos!.dy - 20,
                            child: IgnorePointer(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 110),
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _clickHaloActive
                                      ? Colors.redAccent.withOpacity(0.38)
                                      : Colors.amberAccent.withOpacity(0.32),
                                  border: Border.all(
                                    color: _clickHaloActive
                                        ? Colors.redAccent
                                        : Colors.amber,
                                    width: 2.2,
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // Portable Mode UAC Admin Elevation Banner (Approved Engineering Suggestion #2)
                        if (widget.isPortable)
                          Positioned(
                            top: 10,
                            left: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.75),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: p.amber.withOpacity(0.7)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.admin_panel_settings_rounded,
                                      size: 15, color: p.amber),
                                  const SizedBox(width: 6),
                                  Text(
                                    _isFa
                                        ? 'نسخه پرتابل — برای کنترل پنجره‌های UAC:'
                                        : 'Portable — for UAC windows:',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    key: const ValueKey('portable_uac_elevate_btn'),
                                    onTap: () =>
                                        widget.onRequestUacElevation?.call(tab),
                                    child: Text(
                                      _isFa ? 'درخواست دسترسی ادمین' : 'Request Admin',
                                      style: TextStyle(
                                        color: p.amber,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        // Fullscreen Top-Center Floating Bar (Spec §9.1: numbered tabs 1, 2, 3 + big Close All ×)
                        if (sc.isFullscreen)
                          Positioned(
                            top: 8,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: _buildFullscreenFloatingBar(context, p, tab),
                            ),
                          ),

                        // Destination Bottom-Right Floating Chat Bubble (Spec §9.2)
                        if (!sc.isChatDrawerOpen && sc.isDestinationChatBubble)
                          Positioned(
                            right: 16,
                            bottom: 16,
                            child: FloatingActionButton.small(
                              key: const ValueKey('session_chat_bubble_btn'),
                              backgroundColor: p.violet,
                              onPressed: sc.toggleChatDrawer,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  const Icon(Icons.chat_rounded, color: Colors.white),
                                  if (sc.unreadCount > 0)
                                    Positioned(
                                      right: -6,
                                      top: -6,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: p.coral,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          '${sc.unreadCount}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),

                        // Auto-Reconnect translucent overlay (Differentiator #3)
                        if (tab.isReconnecting)
                          Positioned.fill(
                            child: Container(
                              color: Colors.black.withOpacity(0.55),
                              alignment: Alignment.center,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: p.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: p.violet),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                        color: p.violet,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      _isFa
                                          ? 'اتصال لحظه‌ای قطع شد — در حال اتصال مجدد خودکار...'
                                          : 'Connection dropped — auto-reconnecting...',
                                      style: TextStyle(
                                        fontFamily: InjaTheme.fontFamilyFa,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.fg,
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

                  // Docked Collapsible Support Chat Side Panel (Spec §9.2)
                  if (sc.isChatDrawerOpen) _buildDockedChatPanel(context, p),
                ],
              ),
            ),
          ],
        );

        // Fullscreen 2px Purple Breathing Border (100% <-> 20%, 3s cycle) vs Windowed Thin Purple Frame
        if (sc.isFullscreen) {
          return AnimatedBuilder(
            animation: _breathingCtrl,
            builder: (ctx, child) {
              final opacity = 0.20 + (_breathingCtrl.value * 0.80);
              return Container(
                key: const ValueKey('fullscreen_breathing_frame'),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: p.sessionBorderPurple.withOpacity(opacity),
                    width: 2.0,
                  ),
                ),
                child: child,
              );
            },
            child: shellContent,
          );
        }

        return Container(
          key: const ValueKey('windowed_purple_frame'),
          decoration: BoxDecoration(
            color: p.bg,
            border: Border.all(
              color: p.sessionBorderPurple.withOpacity(0.75),
              width: 1.5,
            ),
          ),
          child: shellContent,
        );
      },
    );
  }

  /// Ultra-slim Windowed Titlebar with Left-aligned Logo, Fullscreen icon, Tabs + `×`, and `+` button.
  Widget _buildSlimWindowedTabBar(
    BuildContext context,
    InjaPalette p,
    InjaRemoteTab active,
  ) {
    final bar = Directionality(
      // Spec §9.1: Left layout with logo, fullscreen icon, tabs, and `+` button
      textDirection: TextDirection.ltr,
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: p.surface,
          border: Border(bottom: BorderSide(color: p.border)),
        ),
        child: Row(
          children: [
            // Logo + Latin brand name
            Image.asset(
              'assets/injadesk/app_icon.png',
              width: 18,
              height: 18,
              errorBuilder: (_, __, ___) =>
                  Icon(Icons.desktop_windows_rounded, size: 17, color: p.violet),
            ),
            const SizedBox(width: 6),
            Text(
              kInjaDeskAppNameEn,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: p.fg,
              ),
            ),
            const SizedBox(width: 10),

            // Fullscreen toggle icon
            IconButton(
              key: const ValueKey('session_fullscreen_btn'),
              tooltip: _isFa ? 'تمام‌صفحه واقعی' : 'True Fullscreen',
              onPressed: () {
                sc.setFullscreen(true);
                widget.onToggleFullscreenOs?.call();
              },
              constraints: const BoxConstraints.tightFor(width: 28, height: 28),
              padding: EdgeInsets.zero,
              icon: Icon(Icons.fullscreen_rounded, size: 18, color: p.violet),
            ),
            const SizedBox(width: 6),

            // Distinct Session Tabs
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: sc.tabs.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 5),
                itemBuilder: (ctx, i) {
                  if (i == sc.tabs.length) {
                    return Center(
                      child: InkWell(
                        key: const ValueKey('session_add_tab_btn'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _handleAddTabPressed(context),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: p.violetSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(Icons.add_rounded, size: 16, color: p.violet),
                        ),
                      ),
                    );
                  }
                  final t = sc.tabs[i];
                  final selected = i == sc.activeIndex;
                  return Center(
                    child: InkWell(
                      key: ValueKey('session_tab_$i'),
                      borderRadius: BorderRadius.circular(9),
                      onTap: () => sc.selectTab(i),
                      child: Container(
                        height: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: selected ? p.violet : p.bgSubtle,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: selected ? p.violet : p.border,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (t.viewOnly)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: Icon(
                                  Icons.visibility_rounded,
                                  size: 13,
                                  color: selected ? Colors.white : p.fgMuted,
                                ),
                              ),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 160),
                              child: Text(
                                t.displayTitle,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: InjaTheme.fontFamilyFa,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : p.fg,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            InkWell(
                              key: ValueKey('session_tab_close_$i'),
                              onTap: () => sc.closeTab(i),
                              child: Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: selected ? Colors.white70 : p.fgMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Mini Ping + P2P/Relay indicator (Differentiator #3)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: p.emeraldSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${active.pingMs}ms • ${active.relayBadge == InjaRelayBadge.directP2p ? 'P2P' : 'IR Relay'}',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: p.emerald,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return (widget.titleBarWrapper ?? (Widget w) => w)(bar);
  }

  /// Pro Remote Toolbar (REC + Pause/Stop, Screenshot, Chat, Voice, Camera, Lock, Privacy, Clipboard, Switch Sides, Lightning).
  Widget _buildProToolsBar(
    BuildContext context,
    InjaPalette p,
    InjaRemoteTab tab,
  ) {
    Widget toolBtn({
      required Key key,
      required IconData icon,
      required String tooltip,
      bool active = false,
      Color? activeColor,
      required VoidCallback onTap,
    }) {
      final col = activeColor ?? p.violet;
      return Tooltip(
        message: tooltip,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: active ? col.withOpacity(0.16) : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: active ? col.withOpacity(0.55) : Colors.transparent,
              ),
            ),
            child: Icon(icon, size: 16, color: active ? col : p.fgSecondary),
          ),
        ),
      );
    }

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: p.bgSubtle,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          // REC button with blinking red dot + Pause/Resume when recording
          InkWell(
            key: const ValueKey('tool_rec_btn'),
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              final nextRec = !tab.isRecording;
              sc.updateActiveTab(
                (t) => t.copyWith(isRecording: nextRec, isRecordingPaused: false),
              );
              widget.onRecordingChanged?.call(tab, nextRec, false);
            },
            child: Container(
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: tab.isRecording ? p.coralSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: tab.isRecording ? p.coral : p.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (tab.isRecording && !tab.isRecordingPaused)
                    FadeTransition(
                      opacity: Tween<double>(begin: 0.2, end: 1.0).animate(_recBlinkCtrl),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: p.coral,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  else
                    Icon(Icons.fiber_manual_record_rounded,
                        size: 13, color: tab.isRecording ? p.amber : p.coral),
                  const SizedBox(width: 5),
                  Text(
                    tab.isRecording
                        ? (tab.isRecordingPaused ? 'PAUSED' : 'REC')
                        : 'REC',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: tab.isRecording ? p.coral : p.fgSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (tab.isRecording) ...[
            const SizedBox(width: 4),
            toolBtn(
              key: const ValueKey('tool_rec_pause_btn'),
              icon: tab.isRecordingPaused
                  ? Icons.play_arrow_rounded
                  : Icons.pause_rounded,
              tooltip: tab.isRecordingPaused
                  ? (_isFa ? 'ادامه ضبط' : 'Resume Recording')
                  : (_isFa ? 'مکث ضبط' : 'Pause Recording'),
              active: tab.isRecordingPaused,
              activeColor: p.amber,
              onTap: () {
                final nextPaused = !tab.isRecordingPaused;
                sc.updateActiveTab((t) => t.copyWith(isRecordingPaused: nextPaused));
                widget.onRecordingChanged?.call(tab, true, nextPaused);
              },
            ),
          ],
          const SizedBox(width: 6),

          // Screenshot -> inJa Screen
          toolBtn(
            key: const ValueKey('tool_screenshot_btn'),
            icon: Icons.camera_alt_outlined,
            tooltip: _isFa ? 'اسکرین‌شات (inJa Screen)' : 'Screenshot (inJa Screen)',
            onTap: () => widget.onTakeScreenshot?.call(tab),
          ),
          // Support Chat
          toolBtn(
            key: const ValueKey('tool_chat_btn'),
            icon: Icons.chat_bubble_outline_rounded,
            tooltip: _isFa ? 'چت پشتیبان‌محور' : 'Support Chat',
            active: sc.isChatDrawerOpen,
            onTap: sc.toggleChatDrawer,
          ),
          // Two-way Voice Call
          toolBtn(
            key: const ValueKey('tool_voice_btn'),
            icon: Icons.call_rounded,
            tooltip: _isFa ? 'تماس صوتی دوطرفه' : 'Two-Way Voice Call',
            active: tab.isVoiceCallActive,
            activeColor: p.emerald,
            onTap: () => sc.updateActiveTab(
              (t) => t.copyWith(isVoiceCallActive: !t.isVoiceCallActive),
            ),
          ),
          // One-way View Camera
          toolBtn(
            key: const ValueKey('tool_camera_btn'),
            icon: Icons.videocam_outlined,
            tooltip: _isFa ? 'مشاهده دوربین مقصد' : 'View Remote Camera',
            active: tab.isViewCameraActive,
            onTap: () => sc.updateActiveTab(
              (t) => t.copyWith(isViewCameraActive: !t.isViewCameraActive),
            ),
          ),
          const VerticalDivider(width: 14, indent: 6, endIndent: 6),

          // Lock Remote Input
          toolBtn(
            key: const ValueKey('tool_lock_input_btn'),
            icon: Icons.mouse_rounded,
            tooltip: _s.t('lock_remote_input'),
            active: tab.isRemoteInputLocked,
            activeColor: p.amber,
            onTap: () {
              final next = !tab.isRemoteInputLocked;
              sc.updateActiveTab((t) => t.copyWith(isRemoteInputLocked: next));
              widget.onRemoteInputLockChanged?.call(tab, next);
            },
          ),
          // One-Button Privacy Mode (IDD -> Magnification fallback + mandatory LockWorkStation)
          toolBtn(
            key: const ValueKey('tool_privacy_mode_btn'),
            icon: Icons.visibility_off_rounded,
            tooltip: _s.t('privacy_mode'),
            active: tab.isPrivacyMode,
            activeColor: p.violet,
            onTap: () {
              final next = !tab.isPrivacyMode;
              sc.updateActiveTab((t) => t.copyWith(isPrivacyMode: next));
              widget.onPrivacyModeChanged?.call(tab, next);
            },
          ),
          // Global Clipboard Sync
          toolBtn(
            key: const ValueKey('tool_clipboard_btn'),
            icon: Icons.content_paste_rounded,
            tooltip: _s.t('privacy_clipboard'),
            active: tab.isClipboardEnabled,
            activeColor: p.emerald,
            onTap: () => sc.updateActiveTab(
              (t) => t.copyWith(isClipboardEnabled: !t.isClipboardEnabled),
            ),
          ),
          // Switch Sides
          toolBtn(
            key: const ValueKey('tool_switch_sides_btn'),
            icon: Icons.swap_horiz_rounded,
            tooltip: _isFa ? 'جابه‌جایی طرفین (Switch Sides)' : 'Switch Sides',
            onTap: () => widget.onSwitchSides?.call(tab),
          ),

          // Lightning Quick Actions (Ctrl+Alt+Del, Multi-Monitor, View-Only)
          PopupMenuButton<String>(
            key: const ValueKey('tool_lightning_menu'),
            tooltip: _isFa ? 'دستورهای سریع' : 'Quick Actions',
            icon: Icon(Icons.bolt_rounded, size: 18, color: p.amber),
            onSelected: (action) {
              if (action == 'cad') {
                widget.onSendCtrlAltDel?.call(tab);
              } else if (action == 'view_only') {
                sc.updateActiveTab((t) => t.copyWith(viewOnly: !t.viewOnly));
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                value: 'cad',
                child: Text(_isFa ? 'ارسال Ctrl + Alt + Del' : 'Send Ctrl + Alt + Del'),
              ),
              PopupMenuItem<String>(
                value: 'view_only',
                child: Text(
                  tab.viewOnly
                      ? (_isFa ? 'خروج از حالت فقط مشاهده' : 'Exit View-Only Mode')
                      : (_isFa ? 'حالت فقط مشاهده (View-Only)' : 'View-Only Mode'),
                ),
              ),
            ],
          ),

          const Spacer(),
          Text(
            _isFa ? 'انتقال فایل: Drag & Drop فعال' : 'Drag & Drop files ready',
            style: TextStyle(fontSize: 10.5, color: p.fgMuted),
          ),
        ],
      ),
    );
  }

  /// Fullscreen Top-Center Floating Bar (Spec §9.1): numbered tabs `1`, `2`, `3` (1s hover tooltip) + big Close All `×`.
  Widget _buildFullscreenFloatingBar(
    BuildContext context,
    InjaPalette p,
    InjaRemoteTab active,
  ) {
    return Container(
      key: const ValueKey('fullscreen_floating_bar'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: p.surface.withOpacity(0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.sessionBorderPurple, width: 1.3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Exit fullscreen
            IconButton(
              key: const ValueKey('fs_exit_btn'),
              tooltip: _isFa ? 'خروج از تمام‌صفحه' : 'Exit Fullscreen',
              constraints: const BoxConstraints.tightFor(width: 28, height: 28),
              padding: EdgeInsets.zero,
              onPressed: () {
                sc.setFullscreen(false);
                widget.onToggleFullscreenOs?.call();
              },
              icon: Icon(Icons.fullscreen_exit_rounded, size: 18, color: p.violet),
            ),
            const SizedBox(width: 6),

            // Numbered square tabs 1, 2, 3 with 1-second hover tooltip (Spec §9.1)
            ...List.generate(sc.tabs.length, (i) {
              final t = sc.tabs[i];
              final selected = i == sc.activeIndex;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Tooltip(
                  waitDuration: const Duration(seconds: 1),
                  message: t.displayTitle,
                  child: InkWell(
                    key: ValueKey('fs_tab_num_${i + 1}'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => sc.selectTab(i),
                    child: Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? p.violet : p.bgSubtle,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selected ? p.violet : p.borderStrong,
                        ),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: selected ? Colors.white : p.fg,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),

            const SizedBox(width: 8),
            // Big Close-All `×` button with confirmation (Spec §9.1)
            InkWell(
              key: const ValueKey('fs_close_all_btn'),
              borderRadius: BorderRadius.circular(8),
              onTap: () => _confirmCloseAllSessions(context),
              child: Container(
                width: 30,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.coralSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.coral),
                ),
                child: Icon(Icons.close_rounded, size: 18, color: p.coral),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Collapsible Support-Focused Chat Side Panel (Spec §9.2).
  Widget _buildDockedChatPanel(BuildContext context, InjaPalette p) {
    return Container(
      key: const ValueKey('session_chat_drawer'),
      width: 280,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(left: BorderSide(color: p.border)),
      ),
      child: Directionality(
        textDirection: _s.direction,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.border)),
              ),
              child: Row(
                children: [
                  Icon(Icons.support_agent_rounded, size: 17, color: p.violet),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _isFa ? 'چت نشست فعال' : 'Session Chat',
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: p.fg,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('chat_minimize_bubble_btn'),
                    tooltip: _isFa ? 'تبدیل به حباب شناور' : 'Minimize to bubble',
                    constraints: const BoxConstraints.tightFor(width: 26, height: 26),
                    padding: EdgeInsets.zero,
                    onPressed: sc.minimizeChatToBubble,
                    icon: Icon(Icons.minimize_rounded, size: 16, color: p.fgMuted),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(10),
                itemCount: sc.messages.length,
                itemBuilder: (_, i) {
                  final m = sc.messages[i];
                  return Align(
                    alignment:
                        m.fromMe ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: m.fromMe ? p.violetSoft : p.bgSubtle,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        m.text,
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 12,
                          color: p.fg,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('session_chat_input'),
                      controller: _chatCtrl,
                      onSubmitted: (val) {
                        sc.sendChatMessage(val);
                        _chatCtrl.clear();
                      },
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: _isFa ? 'پیام خود را بنویسید...' : 'Type a message...',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    key: const ValueKey('session_chat_send_btn'),
                    onPressed: () {
                      sc.sendChatMessage(_chatCtrl.text);
                      _chatCtrl.clear();
                    },
                    icon: Icon(Icons.send_rounded, size: 18, color: p.violet),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
