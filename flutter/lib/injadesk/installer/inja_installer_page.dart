import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/installer/inja_legal_texts.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/version.dart';

enum InjaInstallPhase { ready, installing, completed, error }

/// Modern single-window InjaDesk Installer UI (Spec §3):
/// - Zero tedious Next > Next steps and never silent
/// - Top Iran / UK flag language switcher (defaults to Persian RTL; flips full UI + agreement to EN LTR)
/// - Official large logo, full Agreement/Privacy modal, and prominent "Install & Launch" CTA
/// - Fixed path `C:\Program Files\inJaDesk`, auto Windows Firewall & service setup
/// - Smooth minimal progress view -> 3-second completion screen -> auto launch
class InjaInstallerView extends StatefulWidget {
  final Future<void> Function(InjaLang selectedLang, String installPath) onPerformInstall;
  final VoidCallback onClose;
  final Duration completionDelay;
  final Widget Function(Widget child)? titleBarWrapper;

  const InjaInstallerView({
    super.key,
    required this.onPerformInstall,
    required this.onClose,
    this.completionDelay = const Duration(seconds: 3),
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
  Timer? _progressTimer;
  Timer? _finishTimer;

  InjaStrings get _s => InjaStrings(_lang);

  List<String> get _steps => _lang == InjaLang.fa
      ? const [
          'آماده‌سازی مسیر امن C:\\Program Files\\inJaDesk',
          'ثبت سرویس پس‌زمینه و قوانین Windows Firewall',
          'ایجاد میانبر دسکتاپ و پیکربندی شبکه اختصاصی ایران',
        ]
      : const [
          'Preparing C:\\Program Files\\inJaDesk',
          'Registering background service & Windows Firewall rules',
          'Creating desktop shortcut & finalizing secure network config',
        ];

  @override
  void dispose() {
    _progressTimer?.cancel();
    _finishTimer?.cancel();
    super.dispose();
  }

  Future<void> _startInstall() async {
    if (_phase == InjaInstallPhase.installing) return;
    setState(() {
      _phase = InjaInstallPhase.installing;
      _activeStepIndex = 0;
      _progress = 0.12;
      _errorMessage = null;
    });

    // Lightweight visual step progression without bloating the binary
    _progressTimer = Timer.periodic(const Duration(milliseconds: 550), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        if (_progress < 0.88) {
          _progress = (_progress + 0.18).clamp(0.0, 0.92);
          _activeStepIndex = (_progress * _steps.length).floor().clamp(0, _steps.length - 1);
        }
      });
    });

    try {
      await widget.onPerformInstall(_lang, _fixedInstallPath);
      _progressTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _progress = 1.0;
        _activeStepIndex = _steps.length - 1;
        _phase = InjaInstallPhase.completed;
      });
      _finishTimer = Timer(widget.completionDelay, () {
        if (mounted) widget.onClose();
      });
    } catch (e) {
      _progressTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _phase = InjaInstallPhase.error;
        _errorMessage = e.toString();
      });
    }
  }

  void _openLegalDialog() {
    final palette = InjaPalette.light;
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: _s.direction,
        child: AlertDialog(
          backgroundColor: palette.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(Icons.verified_user_rounded, color: palette.violet, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  InjaLegalTexts.title(_lang),
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.fg,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 520,
            height: 340,
            child: SingleChildScrollView(
              child: SelectableText(
                InjaLegalTexts.fullText(_lang),
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 12.5,
                  height: 1.75,
                  color: palette.fgSecondary,
                ),
              ),
            ),
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: palette.violet,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(_lang == InjaLang.fa ? 'مطالعه کردم و بستم' : 'Close'),
            ),
          ],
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
          color: selected ? p.violetSoft : p.surface.withOpacity(0.8),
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

  /// Crisp lightweight vector-drawn Iran flag badge (works identically on all Windows fonts).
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

  @override
  Widget build(BuildContext context) {
    const p = InjaPalette.light;
    return Directionality(
      textDirection: _s.direction,
      child: Container(
        decoration: BoxDecoration(gradient: p.canvasGradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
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
                          onPressed: widget.onClose,
                          icon: Icon(Icons.close_rounded, color: p.fgMuted),
                        ),
                    ],
                  ),
                ),

                const Spacer(),

                // Center Glass Card switching seamlessly across Ready -> Installing -> Done
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: InjaTheme.glassCard(
                    palette: p,
                    highlighted: true,
                    padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 28),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      child: _buildPhaseContent(p),
                    ),
                  ),
                ),

                const Spacer(),

                // Footer version tag (Display Version only: e.g. نسخه 1 / Version 1)
                Text(
                  '${_s.t('version_prefix')} $kInjaDeskDisplayVersion • C:\\Program Files\\inJaDesk',
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 11,
                    color: p.fgMuted,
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
            // Large official logo
            Container(
              width: 84,
              height: 84,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: p.border),
                boxShadow: [
                  BoxShadow(
                    color: p.violet.withOpacity(0.14),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Image.asset(
                'assets/injadesk/app_icon.png',
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    Icon(Icons.desktop_windows_rounded, size: 46, color: p.violet),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _lang == InjaLang.fa ? kInjaDeskAppNameFa : kInjaDeskAppNameEn,
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: p.fg,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _s.t('app_subtitle'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 13,
                color: p.fgMuted,
              ),
            ),
            const SizedBox(height: 20),
            if (_errorMessage != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: p.coralSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.coral.withOpacity(0.5)),
                ),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(fontSize: 12, color: p.coral),
                ),
              ),
            ],
            // Legal Agreement Link
            TextButton.icon(
              key: const ValueKey('installer_legal_btn'),
              onPressed: _openLegalDialog,
              icon: Icon(Icons.description_outlined, size: 17, color: p.indigo),
              label: Text(
                _s.t('installer_terms_link'),
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: p.indigo,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _s.t('installer_accept_note'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12,
                color: p.fgMuted,
              ),
            ),
            const SizedBox(height: 20),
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
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );

      case InjaInstallPhase.installing:
        return Column(
          key: const ValueKey('phase_installing'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: p.brandGradient,
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: SizedBox(
                  width: 30,
                  height: 30,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              _s.t('installer_installing_title'),
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: p.fg,
              ),
            ),
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _progress,
                minHeight: 8,
                backgroundColor: p.bgSubtle,
                valueColor: AlwaysStoppedAnimation<Color>(p.violet),
              ),
            ),
            const SizedBox(height: 18),
            ...List.generate(_steps.length, (idx) {
              final done = idx < _activeStepIndex;
              final active = idx == _activeStepIndex;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      done
                          ? Icons.check_circle_rounded
                          : active
                              ? Icons.radio_button_checked_rounded
                              : Icons.circle_outlined,
                      size: 16,
                      color: done
                          ? p.emerald
                          : active
                              ? p.violet
                              : p.borderStrong,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _steps[idx],
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 12.5,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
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
        return Column(
          key: const ValueKey('phase_completed'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: p.emeraldSoft,
                shape: BoxShape.circle,
                border: Border.all(color: p.emerald, width: 2),
              ),
              child: Icon(Icons.check_rounded, size: 42, color: p.emerald),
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
            const SizedBox(height: 12),
            Text(
              _lang == InjaLang.fa
                  ? 'در حال باز کردن پنجره اصلی اینجادسک...'
                  : 'Launching inJaDesk...',
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12.5,
                color: p.emerald,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        );
    }
  }
}
