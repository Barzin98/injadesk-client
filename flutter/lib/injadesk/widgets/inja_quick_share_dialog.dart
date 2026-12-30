import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Quick Share Modal (v2.0 — ADR-024):
/// - Top: Scannable QR Code encoding numeric ID, optional Persian alias, and temporary password
/// - Live combined Email + SMS annual quota badge (10 free sends/year; higher on Paid plans)
/// - Bottom: Two dedicated channels with distinct icons:
///   1. Send via Email (transmits inline QR PNG + ID + alias + password, anti-spam RFC-5322)
///   2. Send via SMS (transmits ONLY ID + alias + password, anti-spam clean text)
class InjaQuickShareDialog extends StatefulWidget {
  final InjaAppController controller;
  final VoidCallback? onRequestLogin;

  const InjaQuickShareDialog({
    super.key,
    required this.controller,
    this.onRequestLogin,
  });

  @override
  State<InjaQuickShareDialog> createState() => _InjaQuickShareDialogState();
}

class _InjaQuickShareDialogState extends State<InjaQuickShareDialog> {
  String? _selectedChannel; // 'email' | 'sms'
  final TextEditingController _recipientCtrl = TextEditingController();
  InjaShareQuota? _quota;
  bool _loadingQuota = false;
  bool _sending = false;
  String? _statusMessage;
  bool _statusIsError = false;

  InjaAppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    if (c.isLoggedIn && c.accessToken != null && c.accessToken!.isNotEmpty) {
      unawaited(_loadQuota());
    }
  }

  @override
  void dispose() {
    _recipientCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadQuota() async {
    setState(() => _loadingQuota = true);
    try {
      final q = await c.api.fetchShareQuota(
        bearerToken: c.accessToken!,
        deviceUuid: c.deviceUuid,
      );
      if (mounted && q != null) {
        setState(() => _quota = q);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingQuota = false);
    }
  }

  void _copyAllCredentials(BuildContext context, bool isFa) {
    final alias = c.myVisibleAliasPhrase;
    final buf = StringBuffer();
    if (isFa) {
      buf.writeln('اطلاعات اتصال ریموت اینجادسک:');
      buf.writeln('کد ۱۰ رقمی: ${c.myFormattedId}');
      if (alias != null && alias.isNotEmpty) {
        buf.writeln('عبارت فارسی: $alias');
      }
      buf.write('رمز موقت: ${c.myTempPassword}');
    } else {
      buf.writeln('inJaDesk Remote Connection Details:');
      buf.writeln('Device ID: ${c.myFormattedId}');
      if (alias != null && alias.isNotEmpty) {
        buf.writeln('Persian Alias: $alias');
      }
      buf.write('Temporary Password: ${c.myTempPassword}');
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    setState(() {
      _statusIsError = false;
      if (alias != null && alias.isNotEmpty) {
        _statusMessage = isFa
            ? 'کد، عبارت و رمز موقت به‌صورت یکجا در کلیپ‌بورد کپی شدند.'
            : 'ID, phrase, and password copied to clipboard.';
      } else {
        _statusMessage = isFa
            ? 'کد ۱۰ رقمی و رمز موقت به‌صورت یکجا در کلیپ‌بورد کپی شدند.'
            : '10-digit ID and temporary password copied to clipboard.';
      }
    });
  }

  Future<void> _submitSend() async {
    final channel = _selectedChannel;
    if (channel == null || _sending) return;
    final isFa = c.lang == InjaLang.fa;
    final recipient = _recipientCtrl.text.trim();

    if (!c.isLoggedIn || c.accessToken == null || c.accessToken!.isEmpty) {
      setState(() {
        _statusIsError = true;
        _statusMessage = c.strings.t('quick_share_login_required');
      });
      return;
    }

    if (channel == 'email') {
      final emailOk = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(recipient);
      if (!emailOk) {
        setState(() {
          _statusIsError = true;
          _statusMessage = isFa
              ? 'لطفاً یک نشانی ایمیل معتبر وارد کنید.'
              : 'Please enter a valid email address.';
        });
        return;
      }
    } else {
      final digits = normalizeNumericId(recipient);
      final phoneOk =
          (digits.length == 11 && digits.startsWith('09')) ||
          (digits.length == 10 && digits.startsWith('9')) ||
          (digits.length == 12 && digits.startsWith('989'));
      if (!phoneOk) {
        setState(() {
          _statusIsError = true;
          _statusMessage = isFa
              ? 'لطفاً شماره همراه معتبر ایران وارد کنید (مثلاً 09123456789).'
              : 'Please enter a valid Iran mobile number (e.g. 09123456789).';
        });
        return;
      }
    }

    setState(() {
      _sending = true;
      _statusMessage = null;
      _statusIsError = false;
    });

    try {
      final res = await c.api.sendQuickShare(
        bearerToken: c.accessToken!,
        deviceUuid: c.deviceUuid,
        channel: channel,
        recipient: recipient,
        numericId: c.myNumericId,
        aliasPhraseFa: c.myVisibleAliasPhrase,
        password: c.myTempPassword,
        lang: isFa ? 'fa' : 'en',
      );
      if (!mounted) return;
      if (res.quota != null) {
        _quota = res.quota;
      }
      if (res.sent) {
        _recipientCtrl.clear();
        setState(() {
          _statusIsError = false;
          _statusMessage = channel == 'email'
              ? (isFa
                  ? 'ایمیل حاوی QR کد و اطلاعات اتصال با موفقیت به ${res.recipientMasked} ارسال شد.'
                  : 'Email with QR code and credentials sent to ${res.recipientMasked}.')
              : (isFa
                  ? 'پیامک اطلاعات اتصال با موفقیت به ${res.recipientMasked} ارسال شد.'
                  : 'SMS credentials sent to ${res.recipientMasked}.');
        });
      } else {
        setState(() {
          _statusIsError = true;
          _statusMessage = isFa
              ? (res.errorMessageFa ?? 'ارسال با خطا مواجه شد؛ لطفاً دوباره تلاش کنید.')
              : (res.errorMessageEn ?? 'Failed to send invitation. Please try again.');
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _statusMessage = isFa
            ? 'ارتباط با سرور اینجادسک برقرار نشد؛ لطفاً اتصال اینترنت را بررسی کنید.'
            : 'Could not reach inJaDesk server. Please check your connection.';
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = c.strings;
    final isFa = c.lang == InjaLang.fa;
    final p = c.isDark ? InjaPalette.dark : InjaPalette.light;
    final alias = c.myVisibleAliasPhrase;
    final qrData = buildQuickShareQrPayload(
      numericId: c.myNumericId,
      aliasPhraseFa: alias,
      password: c.myTempPassword,
    );

    final quotaLimit = _quota?.annualLimit ?? 10;
    final quotaRemaining = _quota?.remaining ?? 10;
    final quotaExhausted = _quota != null && _quota!.remaining <= 0;

    return Directionality(
      textDirection: s.direction,
      child: Dialog(
        key: const ValueKey('quick_share_dialog'),
        backgroundColor: p.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.borderStrong),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 468),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: p.brandGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.qr_code_2_rounded,
                        color: Colors.white,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.t('quick_share_title'),
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: p.fg,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded, size: 20, color: p.fgMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // TOP: Scannable QR Code Card (encodes 10-digit ID + optional phrase + password)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: c.isDark
                          ? const [Color(0xFF161E38), Color(0xFF1C1938)]
                          : const [Color(0xFFECEFFA), Color(0xFFEDE7FB)],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: c.isDark
                          ? const Color(0xFF354574)
                          : const Color(0xFFB9C4EC),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        key: const ValueKey('quick_share_qr_box'),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: p.violet.withOpacity(0.14),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: QrImageView(
                          data: qrData,
                          version: QrVersions.auto,
                          size: 168,
                          backgroundColor: Colors.white,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: Color(0xFF1E293B),
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        s.t('quick_share_qr_hint'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: p.fgSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Compact credentials recap + Copy All button
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: p.surface.withOpacity(c.isDark ? 0.88 : 0.96),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      '${c.myFormattedId}   •   ${c.myTempPassword}',
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: p.fg,
                                      ),
                                    ),
                                  ),
                                  if (alias != null && alias.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      alias,
                                      style: TextStyle(
                                        fontFamily: InjaTheme.fontFamilyFa,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: p.violet,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            TextButton.icon(
                              key: const ValueKey('quick_share_copy_all_btn'),
                              onPressed: () => _copyAllCredentials(context, isFa),
                              style: TextButton.styleFrom(
                                foregroundColor: p.indigo,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              ),
                              icon: const Icon(Icons.copy_all_rounded, size: 16),
                              label: Text(
                                s.t('quick_share_copy_all'),
                                style: const TextStyle(
                                  fontFamily: InjaTheme.fontFamilyFa,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // TWO CHANNEL BUTTONS: Email (with QR) & SMS (credentials only)
                Row(
                  children: [
                    Expanded(
                      child: _buildChannelCard(
                        key: const ValueKey('quick_share_email_option'),
                        palette: p,
                        selected: _selectedChannel == 'email',
                        accentColor: p.violet,
                        icon: Icons.mark_email_read_rounded,
                        title: s.t('quick_share_email_btn'),
                        subtitle: s.t('quick_share_email_sub'),
                        onTap: () {
                          setState(() {
                            _selectedChannel = 'email';
                            _statusMessage = null;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildChannelCard(
                        key: const ValueKey('quick_share_sms_option'),
                        palette: p,
                        selected: _selectedChannel == 'sms',
                        accentColor: p.cyan,
                        icon: Icons.sms_rounded,
                        title: s.t('quick_share_sms_btn'),
                        subtitle: s.t('quick_share_sms_sub'),
                        onTap: () {
                          setState(() {
                            _selectedChannel = 'sms';
                            _statusMessage = null;
                          });
                        },
                      ),
                    ),
                  ],
                ),

                // Inline recipient input when Email or SMS is selected
                if (_selectedChannel != null) ...[
                  const SizedBox(height: 12),
                  if (!c.isLoggedIn)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.amberSoft,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: p.amber.withOpacity(0.45)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.lock_person_rounded, size: 19, color: p.amber),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.t('quick_share_login_required'),
                              style: TextStyle(
                                fontFamily: InjaTheme.fontFamilyFa,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.fg,
                              ),
                            ),
                          ),
                          if (widget.onRequestLogin != null)
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).pop();
                                widget.onRequestLogin!.call();
                              },
                              child: Text(s.t('login_register')),
                            ),
                        ],
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: TextField(
                                  key: const ValueKey('quick_share_recipient_input'),
                                  controller: _recipientCtrl,
                                  enabled: !_sending && !quotaExhausted,
                                  keyboardType: _selectedChannel == 'email'
                                      ? TextInputType.emailAddress
                                      : TextInputType.phone,
                                  onSubmitted: (_) => _submitSend(),
                                  decoration: InputDecoration(
                                    hintText: _selectedChannel == 'email'
                                        ? s.t('quick_share_email_hint')
                                        : s.t('quick_share_sms_hint'),
                                    hintStyle: TextStyle(
                                      fontFamily: InjaTheme.fontFamilyFa,
                                      fontSize: 12.5,
                                      color: p.fgMuted,
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 46,
                              child: FilledButton.icon(
                                key: const ValueKey('quick_share_send_btn'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _selectedChannel == 'email'
                                      ? p.violet
                                      : const Color(0xFF0284C7),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                                onPressed: (_sending || quotaExhausted) ? null : _submitSend,
                                icon: _sending
                                    ? const SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.send_rounded, size: 16),
                                label: Text(
                                  s.t('quick_share_send_now'),
                                  style: const TextStyle(
                                    fontFamily: InjaTheme.fontFamilyFa,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                ],

                // Status / Feedback banner
                if (_statusMessage != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: _statusIsError ? p.coralSoft : p.emeraldSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: (_statusIsError ? p.coral : p.emerald).withOpacity(0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _statusIsError
                              ? Icons.error_outline_rounded
                              : Icons.check_circle_rounded,
                          size: 17,
                          color: _statusIsError ? p.coral : p.emerald,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _statusMessage!,
                            style: TextStyle(
                              fontFamily: InjaTheme.fontFamilyFa,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _statusIsError ? p.coral : p.emerald,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Annual Quota Footer (Free: 10 combined Email + SMS / year)
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: quotaExhausted ? p.amberSoft : p.bgSubtle,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: quotaExhausted ? p.amber.withOpacity(0.5) : p.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        quotaExhausted ? Icons.workspace_premium_rounded : Icons.shield_outlined,
                        size: 16,
                        color: quotaExhausted ? p.amber : p.indigo,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          _loadingQuota
                              ? (isFa ? 'در حال بررسی سهمیه سالانه...' : 'Checking annual quota...')
                              : (isFa
                                  ? 'سهمیه ارسال رایگان (ایمیل و پیامک): $quotaRemaining از $quotaLimit ارسال باقی‌مانده در سال (سهمیه بیشتر در پلن‌های پولی)'
                                  : 'Annual Email + SMS quota: $quotaRemaining of $quotaLimit remaining (upgrade for higher limits)'),
                          style: TextStyle(
                            fontFamily: InjaTheme.fontFamilyFa,
                            fontSize: 11.2,
                            fontWeight: FontWeight.w600,
                            color: p.fgSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChannelCard({
    required Key key,
    required InjaPalette palette,
    required bool selected,
    required Color accentColor,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? accentColor.withOpacity(0.12) : palette.bgSubtle,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected ? accentColor : palette.borderStrong,
              width: selected ? 1.6 : 1.0,
            ),
          ),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 22, color: accentColor),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: palette.fg,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: palette.fgMuted,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
