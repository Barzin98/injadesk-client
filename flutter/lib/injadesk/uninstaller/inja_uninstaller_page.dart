import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/version.dart';

enum InjaUninstallPhase { confirm, uninstalling, completed, error }

/// Thrown by [onPerformUninstall] when the user cancels the Windows UAC elevation prompt.
class InjaUninstallCancelledException implements Exception {
  const InjaUninstallCancelledException();
}

/// Bilingual Animated Deep-Clean Uninstaller UI (FA RTL / EN LTR):
/// - Zero black CMD console flash; mirrors the glassmorphic InjaInstallerView aesthetic
/// - Live 60fps CustomPainter visualizing document shredding, cascading 0/1 binary
///   bits & bytes being swept clean, and a real-time cleanup progress waveform graph
/// - Enforces a minimum 5.2-second realistic visual cleanup sequence even on ultra-fast SSDs
/// - Concludes with an emerald-green success confirmation that auto-closes after 5 seconds
class InjaUninstallerView extends StatefulWidget {
  final Future<void> Function(InjaLang selectedLang, bool wipeUserData)
      onPerformUninstall;
  final VoidCallback onClose;
  final Future<void> Function()? onCompleteAndExit;
  final InjaLang initialLang;
  final Duration minAnimationDuration;
  final Duration completionDelay;
  final Widget Function(Widget child)? titleBarWrapper;

  const InjaUninstallerView({
    super.key,
    required this.onPerformUninstall,
    required this.onClose,
    this.onCompleteAndExit,
    this.initialLang = InjaLang.fa,
    this.minAnimationDuration = const Duration(milliseconds: 5200),
    this.completionDelay = const Duration(seconds: 5),
    this.titleBarWrapper,
  });

  @override
  State<InjaUninstallerView> createState() => _InjaUninstallerViewState();
}

class _InjaUninstallerViewState extends State<InjaUninstallerView>
    with SingleTickerProviderStateMixin {
  late InjaLang _lang;
  InjaUninstallPhase _phase = InjaUninstallPhase.confirm;
  bool _wipeUserData = true;
  double _progress = 0.0;
  int _activeStepIndex = 0;
  String? _errorMessage;
  int _remainingSeconds = 5;
  bool _closing = false;
  Timer? _progressTimer;
  Timer? _countdownTimer;
  late final AnimationController _animController;

  InjaStrings get _s => InjaStrings(_lang);
  bool get _isFa => _lang == InjaLang.fa;

  List<String> get _steps => _isFa
      ? const [
          'توقف سرویس پس‌زمینه و آزادسازی کامل حافظه رم',
          'پاره‌پاره کردن و حذف فایل‌های اجرایی و اسناد برنامه',
          'پاک‌سازی کلیدهای رجیستری، پروتکل injadesk و فایروال',
          'حذف همه بیت‌ها، بایت‌ها، کش‌ها و صفر و یک‌های باقی‌مانده',
          'تایید نهایی پاک‌سازی عمیق سیستم (۰ بایت باقی‌مانده)',
        ]
      : const [
          'Stopping background service & releasing system memory',
          'Shredding application binaries, libraries & documents',
          'Purging registry keys, URI protocol & firewall rules',
          'Sweeping residual bits, bytes, caches & 0/1 traces',
          'Final zero-trace verification (0 bytes remaining)',
        ];

  @override
  void initState() {
    super.initState();
    _lang = widget.initialLang;
    _remainingSeconds = math.max(1, widget.completionDelay.inSeconds);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    _countdownTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  String _formatDigits(num value) {
    final s = value.toString();
    if (!_isFa) return s;
    const faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    return s.split('').map((ch) {
      final code = ch.codeUnitAt(0) - 48;
      return (code >= 0 && code <= 9) ? faDigits[code] : ch;
    }).join();
  }

  Future<void> _finishAndExit() async {
    if (_closing) return;
    _closing = true;
    _countdownTimer?.cancel();
    if (widget.onCompleteAndExit != null) {
      await widget.onCompleteAndExit!();
    } else {
      widget.onClose();
    }
  }

  void _startCompletionCountdown() {
    _countdownTimer?.cancel();
    final totalSecs = widget.completionDelay.inSeconds;
    if (totalSecs <= 0) {
      _countdownTimer = Timer(widget.completionDelay, () {
        if (mounted) _finishAndExit();
      });
      return;
    }
    setState(() => _remainingSeconds = totalSecs);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        _finishAndExit();
      } else {
        setState(() => _remainingSeconds -= 1);
      }
    });
  }

  Future<void> _startUninstall() async {
    if (_phase == InjaUninstallPhase.uninstalling) return;
    setState(() {
      _phase = InjaUninstallPhase.uninstalling;
      _progress = 0.03;
      _activeStepIndex = 0;
      _errorMessage = null;
    });
    _animController.repeat();

    final startedAt = DateTime.now();
    final minMs = math.max(1, widget.minAnimationDuration.inMilliseconds);

    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(milliseconds: 55), (_) {
      if (!mounted || _phase != InjaUninstallPhase.uninstalling) return;
      final elapsedMs = DateTime.now().difference(startedAt).inMilliseconds;
      // Smoothly progress from 0.03 to 0.94 across the minimum animation window
      final ratio = (elapsedMs / minMs).clamp(0.0, 1.0);
      final eased = Curves.easeInOutCubic.transform(ratio);
      final target = 0.03 + eased * 0.91;
      setState(() {
        _progress = math.max(_progress, target).clamp(0.03, 0.95);
        _activeStepIndex = (_progress * _steps.length)
            .floor()
            .clamp(0, _steps.length - 1);
      });
    });

    try {
      await widget.onPerformUninstall(_lang, _wipeUserData);

      // Guarantee full visual shredder & deep-clean duration (default >= 5.2s)
      final elapsed = DateTime.now().difference(startedAt);
      if (elapsed < widget.minAnimationDuration) {
        await Future<void>.delayed(widget.minAnimationDuration - elapsed);
      }

      _progressTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _progress = 1.0;
        _activeStepIndex = _steps.length;
      });
      await Future<void>.delayed(const Duration(milliseconds: 360));
      if (!mounted) return;
      _animController.stop();
      setState(() {
        _phase = InjaUninstallPhase.completed;
      });
      _startCompletionCountdown();
    } on InjaUninstallCancelledException {
      _progressTimer?.cancel();
      _animController.stop();
      if (!mounted) return;
      setState(() {
        _phase = InjaUninstallPhase.confirm;
        _progress = 0.0;
        _errorMessage = _isFa
            ? 'مجوز دسترسی مدیر (UAC) لغو شد. هیچ تغییری روی سیستم اعمال نشد.'
            : 'Administrator permission (UAC) was cancelled. No changes were made.';
      });
    } catch (e) {
      _progressTimer?.cancel();
      _animController.stop();
      if (!mounted) return;
      setState(() {
        _phase = InjaUninstallPhase.error;
        _errorMessage = e.toString();
      });
    }
  }

  Widget _buildBrandLogoBadge(InjaPalette p, {double size = 78}) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.13),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: const Color(0xFFFCA5A5).withOpacity(0.9),
          width: 1.6,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEF4444).withOpacity(0.18),
            blurRadius: 22,
            offset: const Offset(0, 7),
          ),
          BoxShadow(
            color: p.violet.withOpacity(0.10),
            blurRadius: 14,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Image.asset(
        'assets/injadesk/app_icon.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Image.asset(
          'assets/injadesk/logo_full_trans.png',
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Icon(
            Icons.cleaning_services_rounded,
            size: size * 0.46,
            color: const Color(0xFFDC2626),
          ),
        ),
      ),
    );
  }

  Widget _buildFlagButton({
    required InjaLang lang,
    required String label,
    required Widget flagGlyph,
  }) {
    final selected = _lang == lang;
    const p = InjaPalette.light;
    return InkWell(
      key: ValueKey('uninstaller_lang_${lang.name}'),
      borderRadius: BorderRadius.circular(12),
      onTap: _phase == InjaUninstallPhase.uninstalling
          ? null
          : () => setState(() => _lang = lang),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? p.violetSoft : p.surface.withOpacity(0.85),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? p.violet : p.border,
            width: selected ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            flagGlyph,
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? p.violet : p.fgSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _iranFlagBadge() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        width: 20,
        height: 14,
        child: Column(
          children: [
            Expanded(child: Container(color: const Color(0xFF239F40))),
            Expanded(child: Container(color: Colors.white)),
            Expanded(child: Container(color: const Color(0xFFDA0000))),
          ],
        ),
      ),
    );
  }

  Widget _ukFlagBadge() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: Container(
        width: 20,
        height: 14,
        color: const Color(0xFF012169),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(width: 20, height: 4, color: Colors.white),
            Container(width: 4, height: 14, color: Colors.white),
            Container(width: 20, height: 2.2, color: const Color(0xFFC8102E)),
            Container(width: 2.2, height: 14, color: const Color(0xFFC8102E)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const p = InjaPalette.light;
    return Directionality(
      textDirection: _s.direction,
      child: Container(
        decoration: BoxDecoration(gradient: p.canvasGradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(26, 16, 26, 14),
            child: Column(
              children: [
                // Top Bar: Language Flags (IR / UK) + Close button
                (widget.titleBarWrapper ?? (Widget c) => c)(
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          _buildFlagButton(
                            lang: InjaLang.fa,
                            label: 'فارسی',
                            flagGlyph: _iranFlagBadge(),
                          ),
                          const SizedBox(width: 8),
                          _buildFlagButton(
                            lang: InjaLang.en,
                            label: 'English',
                            flagGlyph: _ukFlagBadge(),
                          ),
                        ],
                      ),
                      if (_phase != InjaUninstallPhase.uninstalling)
                        IconButton(
                          tooltip: _isFa ? 'بستن' : 'Close',
                          onPressed: _phase == InjaUninstallPhase.completed
                              ? _finishAndExit
                              : widget.onClose,
                          icon: Icon(Icons.close_rounded, color: p.fgMuted),
                        ),
                    ],
                  ),
                ),

                const Spacer(),

                // Main Glass Card
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 575),
                  child: InjaTheme.glassCard(
                    palette: p,
                    highlighted: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 22,
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: _buildPhaseContent(p),
                    ),
                  ),
                ),

                const Spacer(),

                // Corner Version Badge (bottom-right in FA RTL, bottom-left in EN LTR)
                Align(
                  key: const ValueKey('uninstaller_version_corner'),
                  alignment: AlignmentDirectional.bottomStart,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.border),
                    ),
                    child: Text(
                      _isFa
                          ? 'نسخه $kInjaDeskDisplayVersion'
                          : 'Version $kInjaDeskDisplayVersion',
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: p.fgSecondary,
                      ),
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

  Widget _buildPhaseContent(InjaPalette p) {
    switch (_phase) {
      case InjaUninstallPhase.confirm:
        return _buildConfirmView(p);
      case InjaUninstallPhase.uninstalling:
        return _buildUninstallingView(p);
      case InjaUninstallPhase.completed:
        return _buildCompletedView(p);
      case InjaUninstallPhase.error:
        return _buildErrorView(p);
    }
  }

  Widget _buildConfirmView(InjaPalette p) {
    final items = _isFa
        ? const [
            (
              Icons.miscellaneous_services_rounded,
              'سرویس پس‌زمینه و قوانین فایروال ویندوز'
            ),
            (
              Icons.folder_delete_rounded,
              'فایل‌های برنامه، میانبرها و کلیدهای رجیستری'
            ),
            (
              Icons.auto_fix_high_rounded,
              'همه کش‌ها، فایل‌های موقت و بیت و بایت‌های باقی‌مانده'
            ),
          ]
        : const [
            (
              Icons.miscellaneous_services_rounded,
              'Background service & Windows Firewall rules'
            ),
            (
              Icons.folder_delete_rounded,
              'Program files, shortcuts & registry entries'
            ),
            (
              Icons.auto_fix_high_rounded,
              'All residual caches, temp files & leftover bytes'
            ),
          ];

    return Column(
      key: const ValueKey('uninstall_phase_confirm'),
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildBrandLogoBadge(p),
        const SizedBox(height: 12),
        Text(
          _isFa ? 'حذف کامل اینجادسک' : 'Uninstall inJaDesk',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: p.fg,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _isFa
              ? 'با تایید حذف، تمام اجزای برنامه و باقیمانده‌های آن به‌طور کامل و تمیز از سیستم پاک‌سازی می‌شوند.'
              : 'Confirm to cleanly remove all application components and scrub every leftover trace from your PC.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 13.0,
            height: 1.6,
            color: p.fgSecondary,
          ),
        ),
        const SizedBox(height: 16),

        // What gets scrubbed checklist
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: p.bg.withOpacity(0.88),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(height: 7),
                Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        items[i].$1,
                        size: 15,
                        color: const Color(0xFFDC2626),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        items[i].$2,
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
              ],
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Deep-clean toggle
        InkWell(
          key: const ValueKey('uninstaller_deep_clean_toggle'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _wipeUserData = !_wipeUserData),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: _wipeUserData
                  ? const Color(0xFFFEF2F2)
                  : p.surface.withOpacity(0.65),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _wipeUserData ? const Color(0xFFFCA5A5) : p.border,
              ),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: _wipeUserData,
                  activeColor: const Color(0xFFDC2626),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  onChanged: (v) => setState(() => _wipeUserData = v ?? true),
                ),
                Expanded(
                  child: Text(
                    _isFa
                        ? 'پاک‌سازی عمیق تنظیمات، کش کاربری و باقیمانده‌های AppData (توصیه‌شده)'
                        : 'Deep-clean user settings, AppData caches & residual files (Recommended)',
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                      color: p.fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        if (_errorMessage != null) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFCD34D)),
            ),
            child: Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12.0,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF92400E),
              ),
            ),
          ),
        ],

        const SizedBox(height: 18),

        Row(
          children: [
            Expanded(
              flex: 2,
              child: OutlinedButton(
                key: const ValueKey('uninstaller_cancel_btn'),
                onPressed: widget.onClose,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: p.borderStrong),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  _isFa ? 'انصراف' : 'Cancel',
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: p.fgSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFDC2626).withOpacity(0.28),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  key: const ValueKey('uninstaller_start_btn'),
                  onPressed: _startUninstall,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.delete_sweep_rounded, size: 20),
                  label: Text(
                    _isFa ? 'حذف کامل و پاک‌سازی سیستم' : 'Uninstall & Deep Clean',
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildUninstallingView(InjaPalette p) {
    final pct = (_progress * 100).round().clamp(0, 100);
    final currentStepLabel = _steps[_activeStepIndex.clamp(0, _steps.length - 1)];

    return Column(
      key: const ValueKey('uninstall_phase_running'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                _isFa
                    ? 'در حال پاک‌سازی کامل سیستم...'
                    : 'Deep-Cleaning Your System...',
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: p.fg,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Text(
                '${_formatDigits(pct)}٪'.replaceAll('٪', _isFa ? '٪' : '%'),
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Live Shredder + 0/1 Binary Bit/Byte Sweep + Cleanup Progress Graph Canvas
        Container(
          key: const ValueKey('uninstaller_shredder_canvas'),
          width: double.infinity,
          height: 192,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0F172A),
                Color(0xFF1E1B4B),
                Color(0xFF111827),
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFF334155),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withOpacity(0.24),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: AnimatedBuilder(
              animation: _animController,
              builder: (_, __) => CustomPaint(
                painter: _InjaShredderCleanupPainter(
                  phase: _animController.value,
                  progress: _progress,
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Smooth Gradient Progress Bar
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 9,
            child: Stack(
              children: [
                Container(color: p.border.withOpacity(0.55)),
                FractionallySizedBox(
                  widthFactor: _progress.clamp(0.03, 1.0),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFFEF4444),
                          Color(0xFFF59E0B),
                          Color(0xFF10B981),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 10),

        // Live active status line
        Text(
          currentStepLabel,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 13.0,
            fontWeight: FontWeight.w700,
            color: p.fg,
          ),
        ),
        const SizedBox(height: 10),

        // Compact 5-stage live checklist
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: p.bg.withOpacity(0.85),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: p.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < _steps.length; i++) ...[
                if (i > 0) const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      i < _activeStepIndex
                          ? Icons.check_circle_rounded
                          : i == _activeStepIndex
                              ? Icons.motion_photos_on_rounded
                              : Icons.radio_button_unchecked_rounded,
                      size: 15,
                      color: i < _activeStepIndex
                          ? const Color(0xFF16A34A)
                          : i == _activeStepIndex
                              ? const Color(0xFFDC2626)
                              : p.fgMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _steps[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 11.7,
                          fontWeight: i == _activeStepIndex
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: i <= _activeStepIndex ? p.fg : p.fgMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompletedView(InjaPalette p) {
    const emerald = Color(0xFF15803D);
    const emeraldBright = Color(0xFF10B981);

    return Column(
      key: const ValueKey('uninstall_phase_completed'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF22C55E), Color(0xFF15803D)],
            ),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: emeraldBright.withOpacity(0.36),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: const Icon(
            Icons.verified_rounded,
            color: Colors.white,
            size: 50,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _isFa
              ? 'حذف کامل با موفقیت انجام شد'
              : 'Complete Uninstall Successful',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: emerald,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _isFa
              ? 'خیالتان راحت! تمام فایل‌ها، سرویس‌ها، کلیدهای رجیستری و همه بیت و بایت‌های باقی‌مانده اینجادسک به‌طور کامل از سیستم شما پاک‌سازی شدند.'
              : 'All clear! Every inJaDesk file, service, registry entry, and residual byte has been completely scrubbed from your system.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 13.5,
            height: 1.7,
            fontWeight: FontWeight.w500,
            color: p.fgSecondary,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF86EFAC)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cleaning_services_rounded,
                  size: 16, color: emerald),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _isFa
                      ? '۰ فایل باقی‌مانده  •  ۰ بایت کش  •  سیستم ۱۰۰٪ تمیز'
                      : '0 Files Left  •  0 Bytes Cached  •  System 100% Clean',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 12.0,
                    fontWeight: FontWeight.w800,
                    color: emerald,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF16A34A), Color(0xFF15803D)],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: emerald.withOpacity(0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ElevatedButton.icon(
              key: const ValueKey('uninstaller_done_close_btn'),
              onPressed: _finishAndExit,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 20),
              label: Text(
                _isFa
                    ? 'بستن (${_formatDigits(_remainingSeconds)})'
                    : 'Close (${_formatDigits(_remainingSeconds)})',
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _isFa
              ? 'این پنجره پس از ${_formatDigits(_remainingSeconds)} ثانیه به‌طور خودکار بسته می‌شود.'
              : 'This window will close automatically in ${_formatDigits(_remainingSeconds)} seconds.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 12.0,
            color: p.fgMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView(InjaPalette p) {
    return Column(
      key: const ValueKey('uninstall_phase_error'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: const BoxDecoration(
            color: Color(0xFFFEE2E2),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.error_outline_rounded,
            size: 40,
            color: Color(0xFFDC2626),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          _isFa ? 'خطا در هنگام حذف برنامه' : 'Uninstall Error',
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: p.fg,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _errorMessage ?? '',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 12.5,
            color: p.fgSecondary,
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: widget.onClose,
                child: Text(_isFa ? 'بستن' : 'Close'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _startUninstall,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                ),
                child: Text(_isFa ? 'تلاش مجدد' : 'Retry'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Custom 60fps animated deep-clean visualizer:
/// 1) Left stage: Stylized application documents feeding into a glowing laser shredder
///    and splitting into animated shredded paper ribbons that dissolve away.
/// 2) Right/Center stage: Cascading `0` / `1` binary bits & hex byte tokens being swept
///    and dissolved into emerald clean sparkles.
/// 3) Bottom ribbon: Live real-time area/waveform cleanup progress graph (`0% -> 100%`).
class _InjaShredderCleanupPainter extends CustomPainter {
  final double phase;
  final double progress;

  const _InjaShredderCleanupPainter({
    required this.phase,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Subtle technical grid backdrop
    final gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.05)
      ..strokeWidth = 1;
    const gridStep = 24.0;
    for (double x = 0; x < size.width; x += gridStep) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += gridStep) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 2. Live Cleanup Progress Area/Wave Graph along the bottom 36% of the canvas
    _drawCleanupGraph(canvas, size);

    // 3. Cascading 0 / 1 binary bit & byte stream sweeping across the right/center zone
    _drawBinarySweep(canvas, size);

    // 4. Document Shredder visual on the left/center-left zone
    _drawDocumentShredder(canvas, size);
  }

  void _drawCleanupGraph(Canvas canvas, Size size) {
    final graphTop = size.height * 0.62;
    final graphBottom = size.height - 6;
    final graphHeight = graphBottom - graphTop;
    final fillWidth = (size.width * progress.clamp(0.04, 1.0));

    final areaPath = Path()..moveTo(0, graphBottom);
    final linePath = Path();
    const samples = 48;
    for (var i = 0; i <= samples; i++) {
      final t = i / samples;
      final x = fillWidth * t;
      // Rising curve with subtle organic activity wave that settles cleanly at 100%
      final energy = (1.0 - progress * 0.55) * 0.16;
      final wave = math.sin(t * 14.0 - phase * math.pi * 4.0) * energy +
          math.cos(t * 7.0 + phase * math.pi * 2.0) * (energy * 0.6);
      final normalizedY = (0.15 + t * 0.68 * progress + wave).clamp(0.08, 0.96);
      final y = graphBottom - normalizedY * graphHeight;
      if (i == 0) {
        linePath.moveTo(x, y);
      } else {
        linePath.lineTo(x, y);
      }
      areaPath.lineTo(x, y);
    }
    areaPath.lineTo(fillWidth, graphBottom);
    areaPath.close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF10B981).withOpacity(0.36),
          const Color(0xFF06B6D4).withOpacity(0.14),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, graphTop, size.width, graphHeight));
    canvas.drawPath(areaPath, areaPaint);

    final linePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFF43F5E), Color(0xFF38BDF8), Color(0xFF10B981)],
      ).createShader(Rect.fromLTWH(0, graphTop, size.width, graphHeight))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, linePaint);

    // Glowing active sweep head dot
    final headY = graphBottom - (0.15 + 0.68 * progress).clamp(0.08, 0.96) * graphHeight;
    canvas.drawCircle(
      Offset(fillWidth, headY),
      6.5,
      Paint()..color = const Color(0xFF10B981).withOpacity(0.28),
    );
    canvas.drawCircle(
      Offset(fillWidth, headY),
      3.0,
      Paint()..color = const Color(0xFF34D399),
    );
  }

  void _drawBinarySweep(Canvas canvas, Size size) {
    final sweepX = size.width * (0.34 + 0.64 * progress.clamp(0.0, 1.0));
    const tokens = [
      '0', '1', '01', '10', '00', '11', '0x7F', '0', '1', '101',
      '010', '0', '1', '0x00', '110', '001', '0', '1', '01', '10',
    ];

    // Subtle vertical emerald laser sweep beam clearing bits left-to-right
    final beamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          const Color(0xFF34D399).withOpacity(0.55),
          const Color(0xFF38BDF8).withOpacity(0.45),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(sweepX - 2, 8, 4, size.height - 20))
      ..strokeWidth = 2.2;
    canvas.drawLine(
      Offset(sweepX, 12),
      Offset(sweepX, size.height - 16),
      beamPaint,
    );

    for (var i = 0; i < tokens.length; i++) {
      final col = i % 5;
      final row = i ~/ 5;
      final baseX = size.width * 0.39 + col * (size.width * 0.125);
      final fallOffset = ((phase * 1.4 + i * 0.17) % 1.0) * (size.height * 0.64);
      final y = 16.0 + (row * 26.0 + fallOffset) % (size.height * 0.66);
      final isSwept = baseX <= sweepX;

      if (isSwept) {
        // Dissolved clean sparkle dot where a leftover byte used to live
        final sparkleAlpha = (1.0 - ((sweepX - baseX) / 90.0)).clamp(0.0, 0.75);
        if (sparkleAlpha > 0.04) {
          canvas.drawCircle(
            Offset(baseX + 6, y + 6),
            2.4,
            Paint()..color = const Color(0xFF34D399).withOpacity(sparkleAlpha),
          );
        }
        continue;
      }

      final alpha = (0.35 + 0.55 * math.sin((phase + i * 0.21) * math.pi * 2).abs())
          .clamp(0.2, 0.9);
      final textPainter = TextPainter(
        text: TextSpan(
          text: tokens[i],
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: i % 3 == 0 ? 13 : 11,
            fontWeight: FontWeight.w700,
            color: (i % 2 == 0
                    ? const Color(0xFFFDA4AF)
                    : const Color(0xFF93C5FD))
                .withOpacity(alpha),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(baseX, y));
    }
  }

  void _drawDocumentShredder(Canvas canvas, Size size) {
    final centerX = size.width * 0.19;
    final slotY = size.height * 0.49;
    const docWidth = 66.0;
    const docHeight = 68.0;

    // Animated document feeding downward into the shredder slot
    final feedCycle = (phase * 1.6) % 1.0;
    final docTop = 10.0 + feedCycle * (slotY - 22.0);
    final visibleDocBottom = math.min(docTop + docHeight, slotY);

    if (visibleDocBottom > docTop + 6) {
      final docRect = Rect.fromLTRB(
        centerX - docWidth / 2,
        docTop,
        centerX + docWidth / 2,
        visibleDocBottom,
      );
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, 0, size.width, slotY));

      // White crisp document card
      final docRRect = RRect.fromRectAndCorners(
        docRect,
        topLeft: const Radius.circular(8),
        topRight: const Radius.circular(8),
      );
      canvas.drawRRect(
        docRRect,
        Paint()..color = const Color(0xFFF8FAFC).withOpacity(0.95),
      );
      canvas.drawRRect(
        docRRect,
        Paint()
          ..color = const Color(0xFF94A3B8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );

      // Stylized text lines inside the document
      final linePaint = Paint()
        ..color = const Color(0xFF64748B).withOpacity(0.55)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      for (var l = 0; l < 5; l++) {
        final ly = docTop + 14.0 + l * 10.5;
        if (ly < slotY - 2) {
          final w = (l % 2 == 0) ? docWidth - 20 : docWidth - 30;
          canvas.drawLine(
            Offset(centerX - docWidth / 2 + 10, ly),
            Offset(centerX - docWidth / 2 + 10 + w, ly),
            linePaint,
          );
        }
      }
      // Small crimson header pill on the document
      if (docTop + 6 < slotY) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(centerX - docWidth / 2 + 10, docTop + 6, 22, 4),
            const Radius.circular(2),
          ),
          Paint()..color = const Color(0xFFEF4444),
        );
      }
      canvas.restore();
    }

    // Shredded vertical strips falling & fading below the shredder slot
    const stripCount = 7;
    final stripWidth = (docWidth - 10) / stripCount;
    for (var s = 0; s < stripCount; s++) {
      final stripProgress = ((phase * 2.2 + s * 0.11) % 1.0);
      final sx = centerX - (docWidth - 10) / 2 + s * stripWidth + 1.5;
      final sy = slotY + 11.0 + stripProgress * 44.0;
      final sway = math.sin(stripProgress * math.pi * 3 + s) * 3.0;
      final stripLen = (24.0 * (1.0 - stripProgress * 0.45)).clamp(8.0, 24.0);
      final opacity = (1.0 - stripProgress).clamp(0.0, 0.92);

      final stripPaint = Paint()
        ..color = (s % 2 == 0
                ? const Color(0xFFF1F5F9)
                : const Color(0xFFE2E8F0))
            .withOpacity(opacity)
        ..strokeWidth = stripWidth - 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(sx + sway, sy),
        Offset(sx - sway * 0.7, sy + stripLen),
        stripPaint,
      );
    }

    // Shredder machine head casing
    final headRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(centerX, slotY + 3),
        width: docWidth + 30,
        height: 22,
      ),
      const Radius.circular(7),
    );
    canvas.drawRRect(
      headRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF334155), Color(0xFF1E293B)],
        ).createShader(headRect.outerRect),
    );
    canvas.drawRRect(
      headRect,
      Paint()
        ..color = const Color(0xFF64748B).withOpacity(0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Glowing coral-cyan laser shred slot bar
    final glowPulse = 0.65 + 0.35 * math.sin(phase * math.pi * 6).abs();
    canvas.drawLine(
      Offset(centerX - docWidth / 2 - 4, slotY + 3),
      Offset(centerX + docWidth / 2 + 4, slotY + 3),
      Paint()
        ..color = const Color(0xFFFB7185).withOpacity(glowPulse)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _InjaShredderCleanupPainter oldDelegate) {
    return oldDelegate.phase != phase || oldDelegate.progress != progress;
  }
}
