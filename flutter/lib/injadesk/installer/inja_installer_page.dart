import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/installer/inja_legal_texts.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/version.dart';

enum InjaInstallPhase { ready, installing, completed, error }

/// Thrown by [onPerformInstall] when the user cancels the Windows UAC elevation prompt.
class InjaInstallCancelledException implements Exception {
  const InjaInstallCancelledException();
}

/// Modern single-window InjaDesk Installer UI (Spec §3):
/// - Zero tedious Next > Next steps and never silent
/// - Top Iran / UK flag language switcher (defaults to Persian RTL; flips full UI + agreement to EN LTR)
/// - Official brand logo + brand-themed "اینجادسک" / "inJaDesk" wordmark
/// - Comprehensive offline Legal Agreement modal with "مطالعه کردم ؛ موافقم" confirmation button
/// - Prominent Install CTA + elevated default install path section + corner Version badge
/// - Distinctive animated installation progress screen -> 10-second completion screen with live countdown button
class InjaInstallerView extends StatefulWidget {
  final Future<void> Function(InjaLang selectedLang, String installPath)
      onPerformInstall;
  final VoidCallback onClose;
  final Future<void> Function(String installPath)? onCompleteAndLaunch;
  final Duration completionDelay;
  final Widget Function(Widget child)? titleBarWrapper;

  const InjaInstallerView({
    super.key,
    required this.onPerformInstall,
    required this.onClose,
    this.onCompleteAndLaunch,
    this.completionDelay = const Duration(seconds: 10),
    this.titleBarWrapper,
  });

  @override
  State<InjaInstallerView> createState() => _InjaInstallerViewState();
}

class _InjaInstallerViewState extends State<InjaInstallerView>
    with SingleTickerProviderStateMixin {
  static const String _fixedInstallPath = r'C:\Program Files\inJaDesk';

  InjaLang _lang = InjaLang.fa;
  InjaInstallPhase _phase = InjaInstallPhase.ready;
  int _activeStepIndex = 0;
  double _progress = 0.0;
  String? _errorMessage;
  int _remainingSeconds = 10;
  bool _launching = false;
  Timer? _progressTimer;
  Timer? _countdownTimer;
  late final AnimationController _haloController;

  InjaStrings get _s => InjaStrings(_lang);

  List<String> get _steps => _lang == InjaLang.fa
      ? const [
          'آماده‌سازی و انتقال فایل‌ها به C:\\Program Files\\inJaDesk',
          'ثبت سرویس پس‌زمینه و پیکربندی فایروال ویندوز',
          'ایجاد میانبر دسکتاپ و پیکربندی شبکه اختصاصی ایران',
        ]
      : const [
          'Preparing & copying files to C:\\Program Files\\inJaDesk',
          'Registering background service & Windows Firewall rules',
          'Creating desktop shortcut & finalizing secure network config',
        ];

  @override
  void initState() {
    super.initState();
    _remainingSeconds = math.max(1, widget.completionDelay.inSeconds);
    _haloController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    _countdownTimer?.cancel();
    _haloController.dispose();
    super.dispose();
  }

  String _formatDigits(int value) {
    final s = value.toString();
    if (_lang != InjaLang.fa) return s;
    const faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    return s.split('').map((ch) {
      final code = ch.codeUnitAt(0) - 48;
      return (code >= 0 && code <= 9) ? faDigits[code] : ch;
    }).join();
  }

  Future<void> _finishAndLaunch() async {
    if (_launching) return;
    _launching = true;
    _countdownTimer?.cancel();
    if (widget.onCompleteAndLaunch != null) {
      await widget.onCompleteAndLaunch!(_fixedInstallPath);
    } else {
      widget.onClose();
    }
  }

  void _startCompletionCountdown() {
    _countdownTimer?.cancel();
    final totalSecs = widget.completionDelay.inSeconds;
    if (totalSecs <= 0) {
      _countdownTimer = Timer(widget.completionDelay, () {
        if (mounted) {
          _finishAndLaunch();
        }
      });
      return;
    }
    setState(() {
      _remainingSeconds = totalSecs;
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
        _finishAndLaunch();
      } else {
        setState(() => _remainingSeconds -= 1);
      }
    });
  }

  Future<void> _startInstall() async {
    if (_phase == InjaInstallPhase.installing) return;
    _countdownTimer?.cancel();
    _launching = false;
    setState(() {
      _phase = InjaInstallPhase.installing;
      _activeStepIndex = 0;
      _progress = 0.10;
      _errorMessage = null;
    });
    _haloController.repeat();

    // Smooth distinctive step progression while real Windows elevation + copy runs
    _progressTimer = Timer.periodic(const Duration(milliseconds: 220), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        if (_progress < 0.92) {
          final delta = _progress < 0.55
              ? 0.055
              : _progress < 0.80
                  ? 0.032
                  : 0.012;
          _progress = (_progress + delta).clamp(0.0, 0.94);
          _activeStepIndex = (_progress * _steps.length)
              .floor()
              .clamp(0, _steps.length - 1);
        }
      });
    });

    try {
      await widget.onPerformInstall(_lang, _fixedInstallPath);
      _progressTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _progress = 1.0;
        _activeStepIndex = _steps.length;
      });
      await Future<void>.delayed(const Duration(milliseconds: 360));
      if (!mounted) return;
      _haloController.stop();
      setState(() {
        _phase = InjaInstallPhase.completed;
      });
      _startCompletionCountdown();
    } on InjaInstallCancelledException {
      _progressTimer?.cancel();
      _haloController.stop();
      if (!mounted) return;
      setState(() {
        _phase = InjaInstallPhase.ready;
        _progress = 0.0;
        _errorMessage = _lang == InjaLang.fa
            ? 'مجوز دسترسی مدیر (UAC) لغو شد. برای ادامه نصب، مجدداً دکمه نصب را بزنید.'
            : 'Administrator permission (UAC) was cancelled. Click Install to try again.';
      });
    } catch (e) {
      _progressTimer?.cancel();
      _haloController.stop();
      if (!mounted) return;
      setState(() {
        _phase = InjaInstallPhase.error;
        _errorMessage = e.toString();
      });
    }
  }

  void _openLegalDialog() {
    const palette = InjaPalette.light;
    final scrollCtrl = ScrollController();
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: _s.direction,
        child: AlertDialog(
          backgroundColor: palette.surface,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: palette.borderStrong),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
          contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          actionsPadding: const EdgeInsets.fromLTRB(24, 4, 24, 18),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: palette.violetSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.verified_user_rounded,
                  color: palette.violet,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  InjaLegalTexts.title(_lang),
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: palette.fg,
                  ),
                ),
              ),
            ],
          ),
          content: Container(
            width: 560,
            height: 365,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: palette.bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
            ),
            child: Scrollbar(
              controller: scrollCtrl,
              thumbVisibility: true,
              radius: const Radius.circular(6),
              child: SingleChildScrollView(
                controller: scrollCtrl,
                padding: const EdgeInsetsDirectional.only(end: 10),
                child: SelectableText(
                  InjaLegalTexts.fullText(_lang),
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 14.0,
                    height: 1.85,
                    fontWeight: FontWeight.w400,
                    color: palette.fgSecondary,
                  ),
                ),
              ),
            ),
          ),
          actions: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: palette.brandGradient,
                borderRadius: BorderRadius.circular(13),
                boxShadow: [
                  BoxShadow(
                    color: palette.violet.withOpacity(0.24),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                key: const ValueKey('installer_legal_agree_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
                label: Text(
                  _lang == InjaLang.fa
                      ? 'مطالعه کردم ؛ موافقم'
                      : 'I Have Read & Agree',
                  style: const TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ).whenComplete(scrollCtrl.dispose);
  }

  Widget _buildBrandTitle(InjaPalette p) {
    if (_lang == InjaLang.fa) {
      return ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
          colors: [p.cyan, p.indigo, p.violet],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, bounds.width, bounds.height)),
        child: const Text(
          kInjaDeskAppNameFa,
          key: ValueKey('installer_brand_title_fa'),
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 31,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1.25,
          ),
        ),
      );
    }

    // English brand wordmark mirrors the official logo palette:
    // `in` (Electric Cyan) + `Ja` (Signature Violet) + `Desk` (Deep Navy)
    return RichText(
      key: const ValueKey('installer_brand_title_en'),
      textDirection: TextDirection.ltr,
      text: TextSpan(
        style: const TextStyle(
          fontFamily: InjaTheme.fontFamilyFa,
          fontSize: 30,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          height: 1.2,
        ),
        children: [
          TextSpan(text: 'in', style: TextStyle(color: p.cyan)),
          TextSpan(text: 'Ja', style: TextStyle(color: p.violet)),
          TextSpan(text: 'Desk', style: TextStyle(color: p.fg)),
        ],
      ),
    );
  }

  Widget _buildBrandLogoBadge(InjaPalette p, {double size = 90}) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.12),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: p.borderStrong.withOpacity(0.85), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: p.violet.withOpacity(0.18),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: p.cyan.withOpacity(0.12),
            blurRadius: 16,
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
          errorBuilder: (_, __, ___) =>
              Icon(Icons.desktop_windows_rounded, size: size * 0.5, color: p.violet),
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
      key: ValueKey('installer_lang_${lang.name}'),
      borderRadius: BorderRadius.circular(12),
      onTap: _phase == InjaInstallPhase.installing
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

  /// Crisp lightweight vector-drawn Iran flag badge.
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

  /// Crisp lightweight vector-drawn UK flag badge.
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

  Widget _buildElevatedInstallPathCard(InjaPalette p) {
    return Container(
      key: const ValueKey('installer_default_path_box'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: p.bgSubtle.withOpacity(0.9),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: p.borderStrong.withOpacity(0.75)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.folder_special_rounded, size: 16, color: p.indigo),
              const SizedBox(width: 6),
              Text(
                _lang == InjaLang.fa
                    ? 'مسیر نصب پیش فرض برنامه :'
                    : 'Default installation path:',
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.fgSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Directionality(
            textDirection: TextDirection.ltr,
            child: SelectableText(
              _fixedInstallPath,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.fg,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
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
                // Top Bar: Language Flags (IR / UK) + Close button (draggable on desktop)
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
                      if (_phase != InjaInstallPhase.installing)
                        IconButton(
                          tooltip: _lang == InjaLang.fa ? 'بستن' : 'Close',
                          onPressed: _phase == InjaInstallPhase.completed
                              ? _finishAndLaunch
                              : widget.onClose,
                          icon: Icon(Icons.close_rounded, color: p.fgMuted),
                        ),
                    ],
                  ),
                ),

                const Spacer(),

                // Center Glass Card switching seamlessly across Ready -> Installing -> Done
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: InjaTheme.glassCard(
                    palette: p,
                    highlighted: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 24,
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      child: _buildPhaseContent(p),
                    ),
                  ),
                ),

                const Spacer(),

                // Footer: Version badge anchored bottom-right in Persian (RTL) and bottom-left in English (LTR)
                Align(
                  key: const ValueKey('installer_version_corner'),
                  alignment: AlignmentDirectional.bottomStart,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: p.border),
                    ),
                    child: Text(
                      '${_s.t('version_prefix')} $kInjaDeskDisplayVersion',
                      key: const ValueKey('installer_version_text'),
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12,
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
      case InjaInstallPhase.ready:
      case InjaInstallPhase.error:
        return Column(
          key: const ValueKey('phase_ready'),
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildBrandLogoBadge(p, size: 90),
            const SizedBox(height: 14),
            _buildBrandTitle(p),
            const SizedBox(height: 5),
            Text(
              _s.t('app_subtitle'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: p.fgMuted,
              ),
            ),
            const SizedBox(height: 16),
            if (_errorMessage != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: p.coralSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.coral.withOpacity(0.5)),
                ),
                child: Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: p.coral,
                  ),
                ),
              ),
            ],
            // Legal Agreement Link
            TextButton.icon(
              key: const ValueKey('installer_legal_btn'),
              onPressed: _openLegalDialog,
              icon: Icon(Icons.description_outlined, size: 18, color: p.indigo),
              label: Text(
                _s.t('installer_terms_link'),
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.indigo,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            const SizedBox(height: 6),
            // Clear, bold, larger terms acceptance notice
            Text(
              _s.t('installer_accept_note'),
              key: const ValueKey('installer_accept_note'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 14.0,
                fontWeight: FontWeight.w700,
                color: p.fg,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            // Large Prominent Install & Launch CTA Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: p.brandGradient,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: p.violet.withOpacity(0.30),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  key: const ValueKey('installer_start_btn'),
                  onPressed: _startInstall,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.bolt_rounded, size: 22),
                  label: Text(
                    _s.t('installer_install_btn'),
                    style: const TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Elevated, larger default installation path with clear label
            _buildElevatedInstallPathCard(p),
          ],
        );

      case InjaInstallPhase.installing:
        final pct = (_progress * 100).round().clamp(0, 100);
        return Column(
          key: const ValueKey('phase_installing'),
          mainAxisSize: MainAxisSize.min,
          children: [
            // Distinctive animated rotating brand halo around the official logo
            SizedBox(
              width: 102,
              height: 102,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _haloController,
                    builder: (_, __) {
                      final pulse = 0.94 +
                          0.06 *
                              math.sin(_haloController.value * 2 * math.pi);
                      return Transform.scale(
                        scale: pulse,
                        child: Transform.rotate(
                          angle: _haloController.value * 2 * math.pi,
                          child: Container(
                            width: 100,
                            height: 100,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: SweepGradient(
                                colors: [
                                  p.cyan,
                                  p.indigo,
                                  p.violet,
                                  p.cyan.withOpacity(0.15),
                                  p.cyan,
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Container(
                    width: 88,
                    height: 88,
                    padding: const EdgeInsets.all(11),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Image.asset(
                      'assets/injadesk/app_icon.png',
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          Icon(Icons.bolt_rounded, size: 42, color: p.violet),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _s.t('installer_installing_title'),
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: p.fg,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _lang == InjaLang.fa
                  ? '${_formatDigits(pct)}٪ تکمیل شده'
                  : '$pct% completed',
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.violet,
              ),
            ),
            const SizedBox(height: 14),
            // Smooth animated gradient progress track
            Container(
              height: 11,
              width: double.infinity,
              decoration: BoxDecoration(
                color: p.bgSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.border),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    widthFactor: _progress.clamp(0.05, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: p.brandGradient,
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            // Step-by-step live installation checklist
            ...List.generate(_steps.length, (idx) {
              final done = idx < _activeStepIndex;
              final active = idx == _activeStepIndex;
              return Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: active
                      ? p.violetSoft.withOpacity(0.55)
                      : done
                          ? p.emeraldSoft.withOpacity(0.45)
                          : p.bgSubtle.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: active
                        ? p.violet.withOpacity(0.45)
                        : done
                            ? p.emerald.withOpacity(0.35)
                            : p.border,
                  ),
                ),
                child: Row(
                  children: [
                    if (done)
                      Icon(Icons.check_circle_rounded,
                          size: 18, color: p.emerald)
                    else if (active)
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: p.violet,
                        ),
                      )
                    else
                      Icon(Icons.circle_outlined,
                          size: 17, color: p.borderStrong),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _steps[idx],
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 13,
                          fontWeight:
                              active || done ? FontWeight.w700 : FontWeight.w500,
                          color: done || active ? p.fg : p.fgMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        );

      case InjaInstallPhase.completed:
        final secDisplay = _formatDigits(_remainingSeconds);
        return Column(
          key: const ValueKey('phase_completed'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: p.emeraldSoft,
                shape: BoxShape.circle,
                border: Border.all(color: p.emerald, width: 2.2),
                boxShadow: [
                  BoxShadow(
                    color: p.emerald.withOpacity(0.22),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(Icons.check_rounded, size: 46, color: p.emerald),
            ),
            const SizedBox(height: 18),
            Text(
              _s.t('installer_done_title'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 17,
                height: 1.65,
                fontWeight: FontWeight.w800,
                color: p.fg,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: p.brandGradient,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: p.violet.withOpacity(0.24),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  key: const ValueKey('installer_done_close_btn'),
                  onPressed: _finishAndLaunch,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.launch_rounded, size: 19),
                  label: Text(
                    _lang == InjaLang.fa
                        ? 'بستن و اجرای برنامه ($secDisplay)'
                        : 'Close & Launch ($secDisplay)',
                    style: const TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _lang == InjaLang.fa
                  ? 'در صورت نبستن پنجره، پس از $secDisplay ثانیه به‌صورت خودکار بسته شده و اینجادسک اجرا می‌شود.'
                  : 'If not closed manually, this window will auto-close and launch inJaDesk in $secDisplay seconds.',
              key: const ValueKey('installer_auto_close_hint'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12.5,
                color: p.fgSecondary,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ],
        );
    }
  }
}
