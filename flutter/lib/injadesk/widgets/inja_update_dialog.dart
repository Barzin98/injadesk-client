import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/version.dart';

enum _InjaUpdaterPhase { prompt, downloading, verifying, launching, error }

/// Transparent 0-to-100 In-App Auto-Updater Modal (v2.0 — ADR-024):
/// - Displays version jump + localized changelog bullet list
/// - Two crisp buttons: "دانلود و نصب اتوماتیک" and "بعداً"
/// - Clicking Auto-Install downloads the installer in-app with live MB/% progress,
///   verifies SHA-256 when provided, hands off cleanly with `--install --auto-upgrade`,
///   and restarts into the new version while the user sees every step transparently.
class InjaUpdateDialog extends StatefulWidget {
  final InjaUpdateInfo updateInfo;
  final InjaApiService api;
  final InjaLang lang;
  final bool isDark;
  final bool isPortable;
  final Future<void> Function(File downloadedFile)? onLaunchDownloadedInstaller;
  final Future<void> Function(String url)? onFallbackOpenUrl;

  const InjaUpdateDialog({
    super.key,
    required this.updateInfo,
    required this.api,
    required this.lang,
    this.isDark = false,
    this.isPortable = false,
    this.onLaunchDownloadedInstaller,
    this.onFallbackOpenUrl,
  });

  @override
  State<InjaUpdateDialog> createState() => _InjaUpdateDialogState();
}

class _InjaUpdateDialogState extends State<InjaUpdateDialog> {
  _InjaUpdaterPhase _phase = _InjaUpdaterPhase.prompt;
  int _receivedBytes = 0;
  int _totalBytes = -1;
  String? _errorMsg;

  InjaStrings get _s => InjaStrings(widget.lang);
  bool get _isFa => widget.lang == InjaLang.fa;

  String get _targetUrl {
    if (widget.isPortable && widget.updateInfo.portableDownloadUrl.isNotEmpty) {
      return widget.updateInfo.portableDownloadUrl;
    }
    return widget.updateInfo.downloadUrl;
  }

  String get _expectedSha256 {
    if (widget.isPortable && widget.updateInfo.portableSha256.isNotEmpty) {
      return widget.updateInfo.portableSha256;
    }
    return widget.updateInfo.sha256;
  }

  double get _progressRatio {
    if (_totalBytes <= 0) return 0.0;
    return (_receivedBytes / _totalBytes).clamp(0.0, 1.0);
  }

  String _formatMb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  Future<void> _startAutomaticUpdate() async {
    final url = _targetUrl;
    if (url.isEmpty) {
      setState(() {
        _phase = _InjaUpdaterPhase.error;
        _errorMsg = _isFa
            ? 'لینک دانلود نسخه جدید از سرور دریافت نشد.'
            : 'Download link was not provided by the update server.';
      });
      return;
    }

    setState(() {
      _phase = _InjaUpdaterPhase.downloading;
      _receivedBytes = 0;
      _totalBytes = -1;
      _errorMsg = null;
    });

    try {
      final safeVer = widget.updateInfo.displayVersion.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
      final ext = Platform.isAndroid ? 'apk' : 'exe';
      final dest = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}inJaDesk_Update_$safeVer.$ext',
      );
      if (await dest.exists()) {
        try {
          await dest.delete();
        } catch (_) {}
      }

      await widget.api.downloadFileWithProgress(
        url: url,
        destination: dest,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
      );

      if (!mounted) return;
      setState(() => _phase = _InjaUpdaterPhase.verifying);

      final okHash = await InjaApiService.verifyFileSha256(dest, _expectedSha256);
      if (!okHash) {
        try {
          await dest.delete();
        } catch (_) {}
        if (!mounted) return;
        setState(() {
          _phase = _InjaUpdaterPhase.error;
          _errorMsg = _isFa
              ? 'تایید اصالت (SHA-256) فایل دانلودشده ناموفق بود. لطفاً مجدداً تلاش کنید.'
              : 'SHA-256 integrity check failed. Please retry downloading.';
        });
        return;
      }

      if (!mounted) return;
      setState(() => _phase = _InjaUpdaterPhase.launching);
      await Future<void>.delayed(const Duration(milliseconds: 350));

      if (widget.onLaunchDownloadedInstaller != null) {
        await widget.onLaunchDownloadedInstaller!(dest);
      } else if (Platform.isWindows) {
        await Process.start(
          dest.path,
          widget.isPortable ? const [] : const ['--install', '--auto-upgrade'],
          mode: ProcessStartMode.detached,
        );
        exit(0);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _InjaUpdaterPhase.error;
        _errorMsg = _isFa
            ? 'خطا در دانلود خودکار نسخه جدید: $e'
            : 'Automatic download failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.isDark ? InjaPalette.dark : InjaPalette.light;
    final changelog = _isFa
        ? (widget.updateInfo.changelogFa.isNotEmpty
            ? widget.updateInfo.changelogFa
            : 'بهبود سرعت اتصال ایران، رابط کاربری جدید و ارتقای امنیت نشست‌ها.')
        : (widget.updateInfo.changelogEn.isNotEmpty
            ? widget.updateInfo.changelogEn
            : 'Improved stability, redesigned UI, and enhanced session security.');

    return Directionality(
      textDirection: _s.direction,
      child: Dialog(
        key: const ValueKey('inja_update_dialog'),
        backgroundColor: p.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: p.violet.withOpacity(0.45), width: 1.3),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 458),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: p.brandGradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.system_update_alt_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _s.t('updater_dialog_title'),
                            style: TextStyle(
                              fontFamily: InjaTheme.fontFamilyFa,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: p.fg,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _verPill(p, 'v$kInjaDeskDisplayVersion', false),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  child: Icon(Icons.arrow_forward_rounded,
                                      size: 14, color: p.violet),
                                ),
                                _verPill(p, 'v${widget.updateInfo.displayVersion}', true),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_phase == _InjaUpdaterPhase.prompt || _phase == _InjaUpdaterPhase.error)
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.close_rounded, size: 20, color: p.fgMuted),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                if (_phase == _InjaUpdaterPhase.prompt) ...[
                  Text(
                    _s.t('updater_changes_header'),
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: p.fg,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 168),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: p.bgSubtle,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.border),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        changelog,
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 12.6,
                          height: 1.75,
                          fontWeight: FontWeight.w500,
                          color: p.fgSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      if (!widget.updateInfo.forceUpdate) ...[
                        OutlinedButton(
                          key: const ValueKey('updater_later_btn'),
                          onPressed: () => Navigator.of(context).pop(),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                            side: BorderSide(color: p.borderStrong),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                          child: Text(
                            _s.t('updater_later_btn'),
                            style: TextStyle(
                              fontFamily: InjaTheme.fontFamilyFa,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: p.fgSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: p.brandGradient,
                            borderRadius: BorderRadius.circular(13),
                            boxShadow: [
                              BoxShadow(
                                color: p.violet.withOpacity(0.28),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ElevatedButton.icon(
                            key: const ValueKey('updater_auto_install_btn'),
                            onPressed: _startAutomaticUpdate,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                            label: Text(
                              _s.t('updater_auto_btn'),
                              style: const TextStyle(
                                fontFamily: InjaTheme.fontFamilyFa,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else if (_phase == _InjaUpdaterPhase.error) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.coralSoft,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: p.coral.withOpacity(0.45)),
                    ),
                    child: Text(
                      _errorMsg ?? '',
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12.3,
                        fontWeight: FontWeight.w700,
                        color: p.coral,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (widget.onFallbackOpenUrl != null && _targetUrl.isNotEmpty)
                        TextButton(
                          onPressed: () => widget.onFallbackOpenUrl!(_targetUrl),
                          child: Text(_isFa ? 'دانلود از مرورگر' : 'Open in Browser'),
                        ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: p.violet),
                        onPressed: _startAutomaticUpdate,
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: Text(_isFa ? 'تلاش مجدد' : 'Retry'),
                      ),
                    ],
                  ),
                ] else ...[
                  // Transparent live 0..100% progress view
                  _buildLiveProgressView(p),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _verPill(InjaPalette p, String text, bool highlighted) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: highlighted ? p.emeraldSoft : p.bgSubtle,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: highlighted ? p.emerald.withOpacity(0.5) : p.border),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: highlighted ? p.emerald : p.fgSecondary,
        ),
      ),
    );
  }

  Widget _buildLiveProgressView(InjaPalette p) {
    final pct = (_progressRatio * 100).round();
    final step = _phase == _InjaUpdaterPhase.downloading
        ? 0
        : _phase == _InjaUpdaterPhase.verifying
            ? 1
            : 2;

    final stepLabels = [
      _s.t('updater_downloading'),
      _s.t('updater_verifying'),
      _s.t('updater_launching'),
    ];

    return Column(
      key: const ValueKey('updater_live_progress'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              stepLabels[step],
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: p.fg,
              ),
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                _totalBytes > 0
                    ? '${_formatMb(_receivedBytes)} / ${_formatMb(_totalBytes)} MB ($pct%)'
                    : '${_formatMb(_receivedBytes)} MB',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: p.violet,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            minHeight: 10,
            value: _phase == _InjaUpdaterPhase.downloading && _totalBytes > 0
                ? _progressRatio
                : null,
            backgroundColor: p.bgSubtle,
            valueColor: AlwaysStoppedAnimation<Color>(p.violet),
          ),
        ),
        const SizedBox(height: 14),
        ...List.generate(stepLabels.length, (idx) {
          final done = idx < step;
          final active = idx == step;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                if (done)
                  Icon(Icons.check_circle_rounded, size: 17, color: p.emerald)
                else if (active)
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2, color: p.violet),
                  )
                else
                  Icon(Icons.circle_outlined, size: 16, color: p.borderStrong),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    stepLabels[idx],
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 12.2,
                      fontWeight: active || done ? FontWeight.w700 : FontWeight.w500,
                      color: active || done ? p.fg : p.fgMuted,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
