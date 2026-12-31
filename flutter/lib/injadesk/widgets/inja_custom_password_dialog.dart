import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';

/// Validation result for InjaDesk Custom Remote Access Password:
/// - At least 10 characters (max 128)
/// - At least one English letter (uppercase OR lowercase — case mix is NOT required)
/// - At least one numeric digit (0-9)
/// - At least one special symbol/character (e.g. `@`, `#`, `$`, `!`, `_`, `-`)
/// - Example: `alireza@9090`
class InjaCustomPasswordCheck {
  final bool minLength;
  final bool maxLength;
  final bool hasLetter;
  final bool hasDigit;
  final bool hasSymbol;
  final bool noEdgeSpace;

  const InjaCustomPasswordCheck({
    required this.minLength,
    required this.maxLength,
    required this.hasLetter,
    required this.hasDigit,
    required this.hasSymbol,
    required this.noEdgeSpace,
  });

  bool get isValid =>
      minLength && maxLength && hasLetter && hasDigit && hasSymbol && noEdgeSpace;

  static final RegExp _letterRe = RegExp(r'[A-Za-z]');
  static final RegExp _digitRe = RegExp(r'[0-9]');
  static final RegExp _symbolRe = RegExp(r'[^A-Za-z0-9\s]');

  static InjaCustomPasswordCheck evaluate(String password) {
    final len = password.runes.length;
    return InjaCustomPasswordCheck(
      minLength: len >= 10,
      maxLength: len <= 128,
      hasLetter: _letterRe.hasMatch(password),
      hasDigit: _digitRe.hasMatch(password),
      hasSymbol: _symbolRe.hasMatch(password),
      noEdgeSpace: password.isEmpty || password.trim() == password,
    );
  }
}

/// Dialog shown when a guest (not logged in) tries to enable "My Custom Password".
/// Offers direct Login / Register action and Cancel.
class InjaCustomPasswordLoginRequiredDialog extends StatelessWidget {
  final InjaLang lang;
  final VoidCallback? onOpenLoginModal;

  const InjaCustomPasswordLoginRequiredDialog({
    super.key,
    required this.lang,
    this.onOpenLoginModal,
  });

  @override
  Widget build(BuildContext context) {
    final isFa = lang == InjaLang.fa;
    final p = InjaTheme.paletteOf(context);

    return Directionality(
      textDirection: isFa ? TextDirection.rtl : TextDirection.ltr,
      child: AlertDialog(
        key: const ValueKey('custom_pw_login_required_dialog'),
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.violet.withOpacity(0.4)),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: p.violetSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.lock_person_rounded, color: p.violet, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isFa
                    ? 'نیاز به ورود یا ثبت‌نام حساب کاربری'
                    : 'Account Sign-In Required',
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyHeadingFa,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.fg,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          isFa
              ? 'قابلیت «فعال‌سازی پسورد اختصاصی خودم» فقط برای کاربران ثبت‌نام‌شده در دسترس است تا پسورد شما به شکل کاملاً رمزی در اکانت ذخیره شده و در صورت فراموشی، امکان ریست با ایمیل وجود داشته باشد.\n\nبرای فعال‌سازی این قابلیت، ابتدا وارد حساب کاربری خود شوید یا رایگان ثبت‌نام کنید.'
              : 'Custom personal password is available exclusively for registered accounts so it is stored securely in your account and can be reset via email if forgotten.\n\nPlease sign in or create a free account first.',
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 13,
            height: 1.65,
            color: p.fgSecondary,
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('custom_pw_login_cancel_btn'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              isFa ? 'انصراف' : 'Cancel',
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontWeight: FontWeight.w700,
                color: p.fgMuted,
              ),
            ),
          ),
          FilledButton.icon(
            key: const ValueKey('custom_pw_login_go_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: p.violet,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              Navigator.of(context).pop(true);
              onOpenLoginModal?.call();
            },
            icon: const Icon(Icons.login_rounded, size: 17),
            label: Text(
              isFa ? 'ورود / ثبت‌نام' : 'Sign In / Register',
              style: const TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum InjaCustomPasswordDialogMode { enable, change, disable, emailReset }

/// Unified dialog for activating, changing, disabling, or resetting via email
/// the user's Custom Remote Access Password.
///
/// Key UX guarantees:
/// - Password & Confirm Password fields are VISIBLE BY DEFAULT (`_hide* = false`)
///   with an eye button on each field to hide/mask when desired.
/// - Clear zero-visibility security notice explaining Argon2id one-way storage
///   and email-only reset upon forgetting.
/// - Live checklist: >= 10 chars, letter (any case), digit, special symbol.
class InjaCustomPasswordDialog extends StatefulWidget {
  final InjaAppController controller;
  final InjaCustomPasswordDialogMode initialMode;
  final Future<bool> Function(String password)? onApplyLocalPermanentPassword;
  final Future<void> Function()? onClearLocalPermanentPassword;

  const InjaCustomPasswordDialog({
    super.key,
    required this.controller,
    required this.initialMode,
    this.onApplyLocalPermanentPassword,
    this.onClearLocalPermanentPassword,
  });

  @override
  State<InjaCustomPasswordDialog> createState() =>
      _InjaCustomPasswordDialogState();
}

class _InjaCustomPasswordDialogState extends State<InjaCustomPasswordDialog> {
  late InjaCustomPasswordDialogMode _mode;

  final _currentCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  // Visible by default per product specification; eye button toggles masking.
  bool _hideCurrent = false;
  bool _hidePass = false;
  bool _hideConfirm = false;

  bool _busy = false;
  bool _otpSent = false;
  String _maskedEmail = '';
  String? _errorText;
  String? _infoText;

  InjaAppController get c => widget.controller;
  bool get isFa => c.lang == InjaLang.fa;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _maskedEmail = c.userEmail ?? '';
    _passCtrl.addListener(_onFieldChanged);
    _confirmCtrl.addListener(_onFieldChanged);
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _currentCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitSetOrChange() async {
    final pw = _passCtrl.text;
    final confirm = _confirmCtrl.text;
    final check = InjaCustomPasswordCheck.evaluate(pw);

    if (!check.isValid) {
      setState(() {
        _errorText = isFa
            ? 'لطفاً تمام شرط‌های پسورد (حداقل ۱۰ کاراکتر، حرف انگلیسی، عدد و یک کاراکتر ویژه مانند @) را رعایت کنید.'
            : 'Please satisfy all password rules (10+ chars, English letter, digit, and special character).';
      });
      return;
    }
    if (pw != confirm) {
      setState(() {
        _errorText = isFa
            ? 'پسورد اختصاصی و تکرار آن با هم یکسان نیستند.'
            : 'Password and confirmation do not match.';
      });
      return;
    }
    if (_mode == InjaCustomPasswordDialogMode.change &&
        _currentCtrl.text.isEmpty) {
      setState(() {
        _errorText = isFa
            ? 'برای تغییر پسورد، وارد کردن پسورد فعلی الزامی است (یا گزینه ریست با ایمیل را بزنید).'
            : 'Current password is required to change it (or use Email Reset).';
      });
      return;
    }

    final token = c.accessToken;
    if (token == null || token.isEmpty) {
      setState(() {
        _errorText = isFa
            ? 'نشست حساب کاربری معتبر نیست؛ لطفاً مجدد وارد شوید.'
            : 'Session expired; please sign in again.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
      _infoText = null;
    });

    try {
      final res = await c.api.setCustomPassword(
        bearerToken: token,
        password: pw,
        confirmPassword: confirm,
        currentPassword:
            _mode == InjaCustomPasswordDialogMode.change ? _currentCtrl.text : null,
        deviceUuid: c.deviceUuid,
      );
      if (!res.ok) {
        setState(() {
          _errorText = res.messageFa ??
              res.errorEn ??
              (isFa
                  ? 'ذخیره پسورد اختصاصی روی سرور ناموفق بود.'
                  : 'Failed to save custom password.');
        });
        return;
      }

      if (widget.onApplyLocalPermanentPassword != null) {
        await widget.onApplyLocalPermanentPassword!(pw);
      }
      c.setCustomPasswordState(enabled: true, version: res.version);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      setState(() {
        _errorText = isFa
            ? 'خطا در ارتباط با سرور؛ لطفاً اتصال اینترنت را بررسی کرده و دوباره تلاش کنید.'
            : 'Network error while saving custom password.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitDisable() async {
    if (_currentCtrl.text.isEmpty) {
      setState(() {
        _errorText = isFa
            ? 'برای غیرفعال‌سازی، پسورد اختصاصی فعلی را وارد کنید یا از ریست با ایمیل استفاده نمایید.'
            : 'Enter your current custom password or use Email Reset.';
      });
      return;
    }
    final token = c.accessToken;
    if (token == null || token.isEmpty) return;

    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final res = await c.api.disableCustomPassword(
        bearerToken: token,
        currentPassword: _currentCtrl.text,
        deviceUuid: c.deviceUuid,
      );
      if (!res.ok) {
        setState(() {
          _errorText = res.messageFa ??
              res.errorEn ??
              (isFa
                  ? 'پسورد فعلی نادرست است؛ در صورت فراموشی از ریست با ایمیل استفاده کنید.'
                  : 'Incorrect current password; use Email Reset if forgotten.');
        });
        return;
      }
      await widget.onClearLocalPermanentPassword?.call();
      c.setCustomPasswordState(enabled: false, version: res.version);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      setState(() {
        _errorText = isFa
            ? 'خطا در ارتباط با سرور هنگام غیرفعال‌سازی.'
            : 'Network error while disabling custom password.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestEmailResetOtp() async {
    final token = c.accessToken;
    if (token == null || token.isEmpty) return;

    setState(() {
      _busy = true;
      _errorText = null;
      _infoText = null;
    });
    try {
      final res = await c.api.requestCustomPasswordReset(
        bearerToken: token,
        deviceUuid: c.deviceUuid,
      );
      if (!res.ok) {
        setState(() {
          _errorText = res.messageFa ??
              res.errorEn ??
              (isFa
                  ? 'ارسال کد تایید ایمیلی ناموفق بود.'
                  : 'Failed to send email reset code.');
        });
        return;
      }
      setState(() {
        _otpSent = true;
        if (res.maskedEmail.isNotEmpty) _maskedEmail = res.maskedEmail;
        _infoText = res.messageFa ??
            (isFa
                ? 'کد تایید ۶ رقمی به ایمیل حساب شما ارسال شد.'
                : 'A 6-digit verification code was sent to your email.');
      });
    } catch (_) {
      setState(() {
        _errorText = isFa
            ? 'خطا در ارتباط با سرور جهت ارسال کد ایمیلی.'
            : 'Network error while requesting email code.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmEmailReset({required bool disableOnly}) async {
    final code = _otpCtrl.text.trim();
    if (code.length < 6) {
      setState(() {
        _errorText = isFa
            ? 'لطفاً کد تایید ۶ رقمی ارسال‌شده به ایمیل را کامل وارد کنید.'
            : 'Please enter the full 6-digit email verification code.';
      });
      return;
    }
    String? newPw;
    if (!disableOnly) {
      final check = InjaCustomPasswordCheck.evaluate(_passCtrl.text);
      if (!check.isValid) {
        setState(() {
          _errorText = isFa
              ? 'پسورد جدید باید حداقل ۱۰ کاراکتر شامل حرف انگلیسی، عدد و یک کاراکتر ویژه باشد.'
              : 'New password must be 10+ chars with a letter, digit, and special character.';
        });
        return;
      }
      if (_passCtrl.text != _confirmCtrl.text) {
        setState(() {
          _errorText = isFa
              ? 'پسورد جدید و تکرار آن با هم یکسان نیستند.'
              : 'New password and confirmation do not match.';
        });
        return;
      }
      newPw = _passCtrl.text;
    }

    final token = c.accessToken;
    if (token == null || token.isEmpty) return;

    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final res = await c.api.confirmCustomPasswordReset(
        bearerToken: token,
        code: code,
        newPassword: newPw,
        confirmNewPassword: newPw,
        deviceUuid: c.deviceUuid,
      );
      if (!res.ok) {
        setState(() {
          _errorText = res.messageFa ??
              res.errorEn ??
              (isFa
                  ? 'کد تایید نادرست یا منقضی شده است.'
                  : 'Invalid or expired verification code.');
        });
        return;
      }
      if (newPw != null) {
        await widget.onApplyLocalPermanentPassword?.call(newPw);
        c.setCustomPasswordState(enabled: true, version: res.version);
      } else {
        await widget.onClearLocalPermanentPassword?.call();
        c.setCustomPasswordState(enabled: false, version: res.version);
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      setState(() {
        _errorText = isFa
            ? 'خطا در ارتباط با سرور هنگام بازنشانی پسورد.'
            : 'Network error while resetting password.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buildPasswordField({
    required Key fieldKey,
    required Key eyeKey,
    required TextEditingController ctrl,
    required String label,
    required String hint,
    required bool hidden,
    required VoidCallback onToggleHidden,
    required InjaPalette p,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: p.fgSecondary,
          ),
        ),
        const SizedBox(height: 5),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            key: fieldKey,
            controller: ctrl,
            obscureText: hidden,
            autocorrect: false,
            enableSuggestions: false,
            style: TextStyle(
              fontFamily: InjaTheme.fontFamilyCode,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: p.fg,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(
                fontFamily: InjaTheme.fontFamilyCode,
                fontSize: 12.5,
                color: p.fgMuted.withOpacity(0.65),
              ),
              filled: true,
              fillColor: p.bgSubtle,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 11,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: p.borderStrong),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: p.borderStrong),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: p.violet, width: 1.5),
              ),
              suffixIcon: IconButton(
                key: eyeKey,
                tooltip: hidden
                    ? (isFa ? 'نمایش پسورد' : 'Show password')
                    : (isFa ? 'مخفی کردن پسورد' : 'Hide password'),
                onPressed: onToggleHidden,
                icon: Icon(
                  hidden
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  size: 19,
                  color: p.fgMuted,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _ruleChip(String text, bool ok, InjaPalette p) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: ok ? p.emeraldSoft : p.bgSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: ok ? p.emerald.withOpacity(0.45) : p.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 13.5,
            color: ok ? p.emerald : p.fgMuted,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontFamily: InjaTheme.fontFamilyFa,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: ok ? p.emerald : p.fgMuted,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = InjaTheme.paletteOf(context);
    final check = InjaCustomPasswordCheck.evaluate(_passCtrl.text);
    final passwordsMatch =
        _passCtrl.text.isNotEmpty && _passCtrl.text == _confirmCtrl.text;

    final String titleText;
    switch (_mode) {
      case InjaCustomPasswordDialogMode.enable:
        titleText = isFa
            ? 'فعال‌سازی پسورد اختصاصی خودم'
            : 'Enable My Custom Password';
        break;
      case InjaCustomPasswordDialogMode.change:
        titleText = isFa
            ? 'تغییر پسورد اختصاصی خودم'
            : 'Change My Custom Password';
        break;
      case InjaCustomPasswordDialogMode.disable:
        titleText = isFa
            ? 'غیرفعال‌سازی پسورد اختصاصی'
            : 'Disable Custom Password';
        break;
      case InjaCustomPasswordDialogMode.emailReset:
        titleText = isFa
            ? 'ریست پسورد اختصاصی با ایمیل'
            : 'Reset Custom Password via Email';
        break;
    }

    return Directionality(
      textDirection: isFa ? TextDirection.rtl : TextDirection.ltr,
      child: Dialog(
        key: const ValueKey('custom_pw_dialog'),
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.violet.withOpacity(0.35)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: p.violetSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.enhanced_encryption_rounded,
                        color: p.violet,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        titleText,
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyHeadingFa,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: p.fg,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _busy ? null : () => Navigator.of(context).pop(false),
                      icon: Icon(Icons.close_rounded, size: 20, color: p.fgMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Mandatory Zero-Visibility Security Notice
                Container(
                  key: const ValueKey('custom_pw_security_notice'),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: p.amberSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.amber.withOpacity(0.45)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.shield_rounded, color: p.amber, size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isFa
                              ? 'توجه امنیتی مهم: این پسورد با هشینگ و رمزنگاری یک‌طرفه بسیار قدرتمند (Argon2id + Pepper) به شکل کاملاً رمزی و محرمانه روی اکانت شما ذخیره می‌شود. روی سرورهای اینجادسک هیچ داده‌ای از پسورد شما دیده نمی‌شود و قابل رویت نیست؛ بنابراین در نگهداری آن دقت کنید. در صورت فراموشی، تنها راه، ریست از طریق ایمیل است. (رمز موقت عادی نیز در کنار آن حفظ می‌شود.)'
                              : 'Security Notice: Your custom password is stored strictly as an irreversible Argon2id + Pepper cryptographic hash. Zero plaintext is ever visible on InjaDesk servers; keep it safe. If forgotten, it can only be reset via email verification. (Temporary password remains active alongside it.)',
                          style: TextStyle(
                            fontFamily: InjaTheme.fontFamilyFa,
                            fontSize: 11.4,
                            height: 1.55,
                            fontWeight: FontWeight.w600,
                            color: p.fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                if (_errorText != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: p.coralSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.coral.withOpacity(0.45)),
                    ),
                    child: Text(
                      _errorText!,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 11.8,
                        fontWeight: FontWeight.w700,
                        color: p.coral,
                      ),
                    ),
                  ),
                ],

                if (_infoText != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: p.emeraldSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.emerald.withOpacity(0.45)),
                    ),
                    child: Text(
                      _infoText!,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 11.8,
                        fontWeight: FontWeight.w700,
                        color: p.emerald,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                // Mode-specific fields
                if (_mode == InjaCustomPasswordDialogMode.disable) ...[
                  _buildPasswordField(
                    fieldKey: const ValueKey('custom_pw_current_field'),
                    eyeKey: const ValueKey('custom_pw_current_eye'),
                    ctrl: _currentCtrl,
                    label: isFa ? 'پسورد اختصاصی فعلی' : 'Current custom password',
                    hint: 'alireza@9090',
                    hidden: _hideCurrent,
                    onToggleHidden: () => setState(() => _hideCurrent = !_hideCurrent),
                    p: p,
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: isFa ? Alignment.centerRight : Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const ValueKey('custom_pw_forgot_btn'),
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _mode = InjaCustomPasswordDialogMode.emailReset;
                                _errorText = null;
                              }),
                      icon: Icon(Icons.mail_outline_rounded, size: 15, color: p.violet),
                      label: Text(
                        isFa
                            ? 'پسورد را فراموش کرده‌ام (ریست با ایمیل)'
                            : 'Forgot password? Reset via Email',
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 11.8,
                          fontWeight: FontWeight.w700,
                          color: p.violet,
                        ),
                      ),
                    ),
                  ),
                ] else if (_mode == InjaCustomPasswordDialogMode.emailReset) ...[
                  if (!_otpSent) ...[
                    Text(
                      isFa
                          ? 'کد تایید ۶ رقمی به نشانی ایمیل ثبت‌شده روی اکانت شما (${_maskedEmail.isNotEmpty ? _maskedEmail : "ایمیل حساب"}) ارسال می‌شود.'
                          : 'A 6-digit verification code will be sent to your account email (${_maskedEmail.isNotEmpty ? _maskedEmail : "account email"}).',
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12.2,
                        height: 1.6,
                        color: p.fgSecondary,
                      ),
                    ),
                  ] else ...[
                    Text(
                      isFa ? 'کد تایید ۶ رقمی ایمیل' : '6-digit Email Code',
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.fgSecondary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        key: const ValueKey('custom_pw_otp_field'),
                        controller: _otpCtrl,
                        maxLength: 6,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyCode,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 6,
                          color: p.fg,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: '123456',
                          filled: true,
                          fillColor: p.bgSubtle,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildPasswordField(
                      fieldKey: const ValueKey('custom_pw_input_field'),
                      eyeKey: const ValueKey('custom_pw_input_eye'),
                      ctrl: _passCtrl,
                      label: isFa
                          ? 'پسورد اختصاصی جدید (اختیاری اگر فقط می‌خواهید غیرفعال شود)'
                          : 'New custom password (optional if only disabling)',
                      hint: 'alireza@9090',
                      hidden: _hidePass,
                      onToggleHidden: () => setState(() => _hidePass = !_hidePass),
                      p: p,
                    ),
                    const SizedBox(height: 10),
                    _buildPasswordField(
                      fieldKey: const ValueKey('custom_pw_confirm_field'),
                      eyeKey: const ValueKey('custom_pw_confirm_eye'),
                      ctrl: _confirmCtrl,
                      label: isFa ? 'تکرار پسورد اختصاصی جدید' : 'Confirm new password',
                      hint: 'alireza@9090',
                      hidden: _hideConfirm,
                      onToggleHidden: () => setState(() => _hideConfirm = !_hideConfirm),
                      p: p,
                    ),
                    if (_passCtrl.text.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _ruleChip(isFa ? 'حداقل ۱۰ کاراکتر' : '10+ chars', check.minLength, p),
                          _ruleChip(isFa ? 'حرف انگلیسی' : 'Letter (any case)', check.hasLetter, p),
                          _ruleChip(isFa ? 'عدد' : 'Digit', check.hasDigit, p),
                          _ruleChip(isFa ? 'کاراکتر ویژه (@#!)' : 'Symbol (@#!)', check.hasSymbol, p),
                          _ruleChip(isFa ? 'تطابق تکرار' : 'Matches', passwordsMatch, p),
                        ],
                      ),
                    ],
                  ],
                ] else ...[
                  if (_mode == InjaCustomPasswordDialogMode.change) ...[
                    _buildPasswordField(
                      fieldKey: const ValueKey('custom_pw_current_field'),
                      eyeKey: const ValueKey('custom_pw_current_eye'),
                      ctrl: _currentCtrl,
                      label: isFa ? 'پسورد اختصاصی فعلی' : 'Current custom password',
                      hint: 'alireza@9090',
                      hidden: _hideCurrent,
                      onToggleHidden: () => setState(() => _hideCurrent = !_hideCurrent),
                      p: p,
                    ),
                    Align(
                      alignment: isFa ? Alignment.centerRight : Alignment.centerLeft,
                      child: TextButton(
                        key: const ValueKey('custom_pw_forgot_btn'),
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _mode = InjaCustomPasswordDialogMode.emailReset;
                                  _errorText = null;
                                }),
                        child: Text(
                          isFa
                              ? 'فراموش کرده‌ام (ریست با ایمیل)'
                              : 'Forgot? Reset via Email',
                          style: TextStyle(
                            fontFamily: InjaTheme.fontFamilyFa,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: p.violet,
                          ),
                        ),
                      ),
                    ),
                  ],
                  _buildPasswordField(
                    fieldKey: const ValueKey('custom_pw_input_field'),
                    eyeKey: const ValueKey('custom_pw_input_eye'),
                    ctrl: _passCtrl,
                    label: isFa
                        ? 'پسورد اختصاصی (مثال: alireza@9090)'
                        : 'Custom password (e.g. alireza@9090)',
                    hint: 'alireza@9090',
                    hidden: _hidePass,
                    onToggleHidden: () => setState(() => _hidePass = !_hidePass),
                    p: p,
                  ),
                  const SizedBox(height: 10),
                  _buildPasswordField(
                    fieldKey: const ValueKey('custom_pw_confirm_field'),
                    eyeKey: const ValueKey('custom_pw_confirm_eye'),
                    ctrl: _confirmCtrl,
                    label: isFa ? 'تکرار / تایید پسورد اختصاصی' : 'Confirm custom password',
                    hint: 'alireza@9090',
                    hidden: _hideConfirm,
                    onToggleHidden: () => setState(() => _hideConfirm = !_hideConfirm),
                    p: p,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _ruleChip(isFa ? 'حداقل ۱۰ کاراکتر' : '10+ chars', check.minLength, p),
                      _ruleChip(
                        isFa ? 'حرف انگلیسی (کوچک یا بزرگ)' : 'Letter (any case)',
                        check.hasLetter,
                        p,
                      ),
                      _ruleChip(isFa ? 'حداقل یک عدد' : 'Digit', check.hasDigit, p),
                      _ruleChip(
                        isFa ? 'کاراکتر ویژه (@#\$!...)' : 'Special char',
                        check.hasSymbol,
                        p,
                      ),
                      _ruleChip(
                        isFa ? 'یکسان بودن تکرار' : 'Matches',
                        passwordsMatch,
                        p,
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 16),

                // Action Buttons (responsive Wrap prevents horizontal overflow on Persian labels & mobile)
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (_mode == InjaCustomPasswordDialogMode.emailReset && _otpSent)
                      OutlinedButton(
                        key: const ValueKey('custom_pw_reset_disable_only_btn'),
                        onPressed: _busy
                            ? null
                            : () => _confirmEmailReset(disableOnly: true),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.coral,
                          side: BorderSide(color: p.coral.withOpacity(0.6)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: Text(
                          isFa ? 'فقط ریست و خاموش کردن' : 'Reset & Disable',
                          style: const TextStyle(
                            fontFamily: InjaTheme.fontFamilyFa,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    TextButton(
                      onPressed: _busy ? null : () => Navigator.of(context).pop(false),
                      child: Text(
                        isFa ? 'انصراف' : 'Cancel',
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontWeight: FontWeight.w700,
                          color: p.fgMuted,
                        ),
                      ),
                    ),
                    if (_mode == InjaCustomPasswordDialogMode.disable)
                      FilledButton(
                        key: const ValueKey('custom_pw_confirm_disable_btn'),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.coral,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _busy ? null : _submitDisable,
                        child: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                isFa ? 'غیرفعال‌سازی' : 'Disable',
                                style: const TextStyle(
                                  fontFamily: InjaTheme.fontFamilyFa,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      )
                    else if (_mode == InjaCustomPasswordDialogMode.emailReset && !_otpSent)
                      FilledButton(
                        key: const ValueKey('custom_pw_send_otp_btn'),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.violet,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _busy ? null : _requestEmailResetOtp,
                        child: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                isFa ? 'ارسال کد تایید به ایمیل' : 'Send Email Code',
                                style: const TextStyle(
                                  fontFamily: InjaTheme.fontFamilyFa,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      )
                    else if (_mode == InjaCustomPasswordDialogMode.emailReset && _otpSent)
                      FilledButton(
                        key: const ValueKey('custom_pw_confirm_reset_btn'),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.violet,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: (_busy || !check.isValid || !passwordsMatch)
                            ? null
                            : () => _confirmEmailReset(disableOnly: false),
                        child: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                isFa ? 'ثبت پسورد جدید' : 'Set New Password',
                                style: const TextStyle(
                                  fontFamily: InjaTheme.fontFamilyFa,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      )
                    else
                      FilledButton(
                        key: const ValueKey('custom_pw_save_btn'),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.violet,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: (_busy || !check.isValid || !passwordsMatch)
                            ? null
                            : _submitSetOrChange,
                        child: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                isFa
                                    ? 'ذخیره و فعال‌سازی پسورد'
                                    : 'Save & Activate',
                                style: const TextStyle(
                                  fontFamily: InjaTheme.fontFamilyFa,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
