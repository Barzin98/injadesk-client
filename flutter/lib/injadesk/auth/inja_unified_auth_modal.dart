import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/injadesk/auth/inja_dpapi_vault.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:flutter_hbb/injadesk/version.dart';

enum _AuthStep {
  chooseMethod,
  enterEmail,
  existingLogin,
  newUserOtp,
  enterPhone,
  phoneOtp,
}

/// Unified Login / Register Modal (Spec §6.1 & §6.2):
/// - Works from Main Window OR mid-session without disconnecting active remote tabs
/// - Option 1: One-click Google OAuth (`injadesk://auth-callback`)
/// - Option 2: Unified Email check -> Existing password login OR New User 6-digit OTP
///   + 10-char mixed password + "Generate Suggested Password" (auto-sends 2 PDF legal docs)
/// - Option 3: Iranian Mobile Number SMS OTP (`POST /api/v1/auth/otp/request` + `/verify`)
class InjaUnifiedAuthModal extends StatefulWidget {
  final InjaApiService api;
  final InjaLang lang;
  final String? contextualSubtitle;
  final String deviceUuid;
  final Future<void> Function(String url)? onLaunchGoogleOAuth;
  final Future<void> Function(InjaAuthSession session) onAuthenticated;

  const InjaUnifiedAuthModal({
    super.key,
    required this.api,
    required this.lang,
    this.contextualSubtitle,
    this.deviceUuid = '',
    this.onLaunchGoogleOAuth,
    required this.onAuthenticated,
  });

  @override
  State<InjaUnifiedAuthModal> createState() => _InjaUnifiedAuthModalState();
}

class _InjaUnifiedAuthModalState extends State<InjaUnifiedAuthModal> {
  _AuthStep _step = _AuthStep.chooseMethod;
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  bool _busy = false;
  bool _obscurePassword = true;
  String? _errorText;
  String? _infoText;
  String _normalizedPhone = '';

  bool get _isFa => widget.lang == InjaLang.fa;
  InjaStrings get _s => InjaStrings(widget.lang);

  @override
  void dispose() {
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _otpCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  String _normalizeIranPhone(String raw) {
    var d = normalizeNumericId(raw).replaceAll('+', '');
    if (d.startsWith('98') && d.length == 12) {
      d = '0${d.substring(2)}';
    } else if (d.startsWith('9') && d.length == 10) {
      d = '0$d';
    }
    return d;
  }

  Future<void> _handleGoogleLogin() async {
    setState(() {
      _errorText = null;
      _infoText = _isFa
          ? 'مرورگر برای ورود امن با گوگل باز شد. پس از تایید، به‌صورت خودکار وارد برنامه می‌شوید.'
          : 'Browser opened for secure Google Sign-In. You will return automatically once approved.';
    });
    final isAndroidPlatform =
        Theme.of(context).platform == TargetPlatform.android;
    final query = <String, String>{
      'redirect_uri': 'injadesk://auth-callback',
      'client_type': isAndroidPlatform ? 'android' : 'desktop',
      if (widget.deviceUuid.isNotEmpty) 'device_uuid': widget.deviceUuid,
    };
    final oauthUrl = Uri.parse('$kInjaDeskApiBaseUrl/api/v1/auth/google/start')
        .replace(queryParameters: query)
        .toString();
    await widget.onLaunchGoogleOAuth?.call(oauthUrl);
  }

  Future<void> _handleRequestPhoneOtp() async {
    final phone = _normalizeIranPhone(_phoneCtrl.text.trim());
    if (!RegExp(r'^09[0-9]{9}$').hasMatch(phone)) {
      setState(() {
        _errorText = _isFa
            ? 'لطفاً یک شماره همراه معتبر وارد کنید (مثال: 09123456789).'
            : 'Please enter a valid mobile number (e.g. 09123456789).';
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
      _infoText = null;
    });

    try {
      final res = await widget.api.requestPhoneOtp(phone);
      final status = (res['_status'] as int?) ?? 200;
      if (status >= 200 && status < 300) {
        _normalizedPhone = (res['phone'] ?? phone).toString();
        _otpCtrl.clear();
        setState(() {
          _step = _AuthStep.phoneOtp;
          _infoText = (res['message_fa'] != null && _isFa)
              ? res['message_fa'].toString()
              : (_isFa
                  ? 'کد تایید پیامکی به شماره $_normalizedPhone ارسال شد.'
                  : 'Verification code sent via SMS to $_normalizedPhone.');
        });
      } else {
        final serverMsg = _isFa
            ? (res['message_fa'] ?? res['error_fa'] ?? res['message'] ?? res['error'])
            : (res['message'] ?? res['error'] ?? res['message_fa']);
        setState(() {
          _errorText = (serverMsg != null && serverMsg.toString().trim().isNotEmpty)
              ? serverMsg.toString()
              : (_isFa
                  ? 'سرویس پیامک به‌زودی فعال می‌شود؛ لطفاً فعلاً از ورود با گوگل یا ایمیل استفاده کنید.'
                  : 'SMS login is being activated soon. Please sign in with Google or Email for now.');
        });
      }
    } catch (_) {
      setState(() {
        _errorText = _isFa
            ? 'ارتباط با سرویس پیامک برقرار نشد. لطفاً دوباره تلاش کنید یا با گوگل/ایمیل وارد شوید.'
            : 'Could not reach SMS authentication service. Please retry or use Google/Email.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleVerifyPhoneOtp() async {
    final code = normalizeNumericId(_otpCtrl.text.trim());
    if (code.length < 4 || code.length > 8) {
      setState(() {
        _errorText = _isFa
            ? 'کد تایید پیامکی را به‌طور کامل وارد کنید.'
            : 'Please enter the full SMS verification code.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
    });

    try {
      final res = await widget.api.verifyPhoneOtp(
        phone: _normalizedPhone.isNotEmpty
            ? _normalizedPhone
            : _normalizeIranPhone(_phoneCtrl.text.trim()),
        code: code,
        fullName: _nameCtrl.text.trim(),
        deviceUuid: widget.deviceUuid,
      );
      final token = (res['access_token'] ?? res['token'] ?? '').toString();
      if (token.isEmpty) {
        setState(() {
          _errorText = (res['message_fa'] ??
                  (_isFa ? 'کد پیامکی نامعتبر یا منقضی است.' : 'Invalid or expired SMS code.'))
              .toString();
        });
        return;
      }
      final user = res['user'] as Map<String, dynamic>? ?? const {};
      final session = InjaAuthSession(
        accessToken: token,
        userName: (user['full_name'] ??
                user['name'] ??
                (_nameCtrl.text.trim().isNotEmpty
                    ? _nameCtrl.text.trim()
                    : _normalizedPhone))
            .toString(),
        userEmail: (user['email'] ?? user['phone'] ?? _normalizedPhone).toString(),
        aliasPhraseFa: res['alias_phrase_fa']?.toString(),
      );
      await widget.onAuthenticated(session);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      setState(() {
        _errorText = _isFa ? 'تایید کد پیامکی ناموفق بود.' : 'SMS verification failed.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleCheckEmail() async {
    final email = _emailCtrl.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      setState(() {
        _errorText = _isFa ? 'لطفاً یک ایمیل معتبر وارد کنید.' : 'Please enter a valid email address.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
      _infoText = null;
    });

    try {
      final res = await widget.api.checkUnifiedEmail(email);
      final exists = res['exists'] == true;
      if (exists) {
        setState(() => _step = _AuthStep.existingLogin);
      } else {
        await widget.api.requestEmailOtp(email);
        setState(() {
          _step = _AuthStep.newUserOtp;
          _infoText = _isFa
              ? 'کد تایید ۶ رقمی به ایمیل شما ارسال شد. رمز حداقل ۱۰ کاراکتری (ترکیب حروف کوچک، بزرگ و عدد) انتخاب کنید.'
              : 'A 6-digit verification code was sent to your email. Choose a 10+ char mixed password.';
        });
      }
    } catch (e) {
      setState(() {
        _errorText = _isFa
            ? 'ارتباط با سرور احراز هویت ناموفق بود. دوباره تلاش کنید.'
            : 'Failed to contact authentication server. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleExistingLogin() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (password.isEmpty) {
      setState(() {
        _errorText = _isFa ? 'رمز عبور را وارد کنید.' : 'Please enter your password.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final res = await widget.api.loginWithEmailPassword(
        email: email,
        password: password,
        deviceUuid: widget.deviceUuid,
      );
      final token = (res['access_token'] ?? res['token'] ?? '').toString();
      if (token.isEmpty) {
        setState(() {
          _errorText = (res['message_fa'] ??
                  (_isFa ? 'ایمیل یا رمز عبور اشتباه است.' : 'Invalid email or password.'))
              .toString();
        });
        return;
      }
      final user = res['user'] as Map<String, dynamic>? ?? const {};
      final session = InjaAuthSession(
        accessToken: token,
        userName: (user['full_name'] ?? user['name'] ?? email.split('@').first).toString(),
        userEmail: (user['email'] ?? email).toString(),
        aliasPhraseFa: res['alias_phrase_fa']?.toString(),
      );
      await widget.onAuthenticated(session);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      setState(() {
        _errorText = _isFa ? 'ورود ناموفق بود.' : 'Sign-in failed.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleCompleteRegistration() async {
    final email = _emailCtrl.text.trim();
    final code = normalizeNumericId(_otpCtrl.text.trim());
    final password = _passwordCtrl.text;

    if (code.length != 6) {
      setState(() {
        _errorText = _isFa ? 'کد تایید ۶ رقمی را کامل وارد کنید.' : 'Enter the full 6-digit code.';
      });
      return;
    }
    if (!InjaPasswordAdvisor.isStrongAccountPassword(password)) {
      setState(() {
        _errorText = _isFa
            ? 'رمز عبور باید حداقل ۱۰ کاراکتر و ترکیبی از حروف کوچک، بزرگ انگلیسی و عدد باشد.'
            : 'Password must be at least 10 characters with uppercase, lowercase, and digits.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
    });

    try {
      final res = await widget.api.verifyEmailOtp(
        email: email,
        code: code,
        password: password,
        fullName: _nameCtrl.text.trim(),
        deviceUuid: widget.deviceUuid,
      );
      final token = (res['access_token'] ?? res['token'] ?? '').toString();
      if (token.isEmpty) {
        setState(() {
          _errorText = (res['message_fa'] ??
                  (_isFa ? 'کد تایید نامعتبر یا منقضی است.' : 'Invalid or expired verification code.'))
              .toString();
        });
        return;
      }
      final user = res['user'] as Map<String, dynamic>? ?? const {};
      final session = InjaAuthSession(
        accessToken: token,
        userName: (user['full_name'] ??
                (_nameCtrl.text.trim().isNotEmpty
                    ? _nameCtrl.text.trim()
                    : email.split('@').first))
            .toString(),
        userEmail: email,
        aliasPhraseFa: res['alias_phrase_fa']?.toString(),
      );
      await widget.onAuthenticated(session);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      setState(() {
        _errorText = _isFa ? 'تکمیل ثبت‌نام ناموفق بود.' : 'Registration failed.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _generateSuggestedPassword() {
    final strong = InjaPasswordAdvisor.generateStrongAccountPassword();
    _passwordCtrl.text = strong;
    setState(() {
      _obscurePassword = false;
      _infoText = _isFa
          ? 'رمز قوی پیشنهادی تولید شد (می‌توانید کپی یا ویرایش کنید).'
          : 'Strong suggested password generated.';
    });
    Clipboard.setData(ClipboardData(text: strong));
  }

  void _resetToChooseMethod() {
    setState(() {
      _step = _AuthStep.chooseMethod;
      _errorText = null;
      _infoText = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = InjaTheme.paletteOf(context);
    final strongOk = InjaPasswordAdvisor.isStrongAccountPassword(_passwordCtrl.text);

    return Directionality(
      textDirection: _s.direction,
      child: AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: p.borderStrong),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: p.violetSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.verified_user_rounded, color: p.violet, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _s.t('login_register'),
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: p.fg,
                ),
              ),
            ),
            IconButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              icon: Icon(Icons.close_rounded, color: p.fgMuted, size: 20),
            ),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.contextualSubtitle != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: p.indigoSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      widget.contextualSubtitle!,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: p.indigo,
                      ),
                    ),
                  ),
                ],
                if (_errorText != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: p.coralSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.coral.withOpacity(0.5)),
                    ),
                    child: Text(
                      _errorText!,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12,
                        color: p.coral,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                if (_infoText != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: p.emeraldSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _infoText!,
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12,
                        color: p.emerald,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],

                if (_step == _AuthStep.chooseMethod) ...[
                  // Option 1: One-click Google OAuth
                  SizedBox(
                    height: 46,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: p.brandGradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: ElevatedButton.icon(
                        key: const ValueKey('auth_google_btn'),
                        onPressed: _busy ? null : _handleGoogleLogin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.g_mobiledata_rounded, size: 26),
                        label: Text(
                          _s.t('login_with_google'),
                          style: const TextStyle(
                            fontFamily: InjaTheme.fontFamilyFa,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 11),
                  // Option 2: Custom Email Unified Login / Registration
                  SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      key: const ValueKey('auth_email_choose_btn'),
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _errorText = null;
                                _infoText = null;
                                _step = _AuthStep.enterEmail;
                              }),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: p.borderStrong, width: 1.3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: Icon(Icons.mail_outline_rounded, color: p.violet, size: 19),
                      label: Text(
                        _s.t('login_with_email'),
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: p.fg,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 11),
                  // Option 3: Mobile Number SMS OTP Login / Registration
                  SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      key: const ValueKey('auth_phone_choose_btn'),
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _errorText = null;
                                _infoText = null;
                                _step = _AuthStep.enterPhone;
                              }),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: p.borderStrong, width: 1.3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: Icon(Icons.smartphone_rounded, color: p.cyan, size: 19),
                      label: Text(
                        _s.t('login_with_phone'),
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: p.fg,
                        ),
                      ),
                    ),
                  ),
                ],

                if (_step == _AuthStep.enterPhone) ...[
                  TextField(
                    key: const ValueKey('auth_phone_input'),
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    onSubmitted: (_) => _handleRequestPhoneOtp(),
                    decoration: InputDecoration(
                      labelText: _isFa ? 'شماره همراه' : 'Mobile number',
                      hintText: '09123456789',
                      prefixIcon: const Icon(Icons.smartphone_rounded, size: 18),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const ValueKey('auth_phone_continue_btn'),
                    onPressed: _busy ? null : _handleRequestPhoneOtp,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.violet,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            _isFa ? 'ارسال کد تایید پیامکی' : 'Send SMS Code',
                            style: const TextStyle(
                              fontFamily: InjaTheme.fontFamilyFa,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: _busy ? null : _resetToChooseMethod,
                    child: Text(
                      _isFa ? 'بازگشت به روش‌های ورود' : 'Back to sign-in methods',
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12,
                        color: p.fgMuted,
                      ),
                    ),
                  ),
                ],

                if (_step == _AuthStep.phoneOtp) ...[
                  TextField(
                    key: const ValueKey('auth_phone_otp_input'),
                    controller: _otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textDirection: TextDirection.ltr,
                    onSubmitted: (_) => _handleVerifyPhoneOtp(),
                    decoration: InputDecoration(
                      labelText: _isFa ? 'کد تایید پیامکی' : 'SMS verification code',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('auth_phone_fullname_input'),
                    controller: _nameCtrl,
                    decoration: InputDecoration(
                      labelText: _isFa ? 'نام نمایشی (اختیاری)' : 'Display name (optional)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const ValueKey('auth_phone_verify_btn'),
                    onPressed: _busy ? null : _handleVerifyPhoneOtp,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.violet,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            _isFa ? 'تایید و ورود به حساب' : 'Verify & Sign In',
                            style: const TextStyle(
                              fontFamily: InjaTheme.fontFamilyFa,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _step = _AuthStep.enterPhone;
                              _errorText = null;
                            }),
                    child: Text(
                      _isFa ? 'ویرایش شماره همراه' : 'Edit mobile number',
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12,
                        color: p.fgMuted,
                      ),
                    ),
                  ),
                ],

                if (_step == _AuthStep.enterEmail) ...[
                  TextField(
                    key: const ValueKey('auth_email_input'),
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    onSubmitted: (_) => _handleCheckEmail(),
                    decoration: InputDecoration(
                      labelText: _isFa ? 'نشانی ایمیل شما' : 'Email address',
                      hintText: 'you@example.com',
                      prefixIcon: const Icon(Icons.alternate_email_rounded, size: 18),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const ValueKey('auth_email_continue_btn'),
                    onPressed: _busy ? null : _handleCheckEmail,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.violet,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(_isFa ? 'ادامه' : 'Continue'),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: _busy ? null : _resetToChooseMethod,
                    child: Text(
                      _isFa ? 'بازگشت به روش‌های ورود' : 'Back to sign-in methods',
                      style: TextStyle(
                        fontFamily: InjaTheme.fontFamilyFa,
                        fontSize: 12,
                        color: p.fgMuted,
                      ),
                    ),
                  ),
                ],

                if (_step == _AuthStep.existingLogin) ...[
                  Text(
                    _isFa
                        ? 'حساب ${_emailCtrl.text.trim()} شناسایی شد. رمز عبور خود را وارد کنید:'
                        : 'Account ${_emailCtrl.text.trim()} found. Enter your password:',
                    style: TextStyle(fontSize: 12.5, color: p.fgSecondary),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('auth_login_password_input'),
                    controller: _passwordCtrl,
                    obscureText: _obscurePassword,
                    textDirection: TextDirection.ltr,
                    onSubmitted: (_) => _handleExistingLogin(),
                    decoration: InputDecoration(
                      labelText: _isFa ? 'رمز عبور' : 'Password',
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscurePassword = !_obscurePassword),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const ValueKey('auth_login_submit_btn'),
                    onPressed: _busy ? null : _handleExistingLogin,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.violet,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(_isFa ? 'ورود به حساب' : 'Sign In'),
                  ),
                ],

                if (_step == _AuthStep.newUserOtp) ...[
                  TextField(
                    key: const ValueKey('auth_otp_input'),
                    controller: _otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: _isFa ? 'کد تایید ۶ رقمی ایمیل' : '6-digit email OTP code',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('auth_fullname_input'),
                    controller: _nameCtrl,
                    decoration: InputDecoration(
                      labelText: _isFa ? 'نام نمایشی (اختیاری)' : 'Display name (optional)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('auth_register_password_input'),
                    controller: _passwordCtrl,
                    obscureText: _obscurePassword,
                    textDirection: TextDirection.ltr,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: _isFa
                          ? 'رمز عبور جدید (حداقل ۱۰ کاراکتر ترکیبی)'
                          : 'New password (min 10 mixed chars)',
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscurePassword = !_obscurePassword),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        strongOk ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                        size: 15,
                        color: strongOk ? p.emerald : p.fgMuted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          strongOk
                              ? (_isFa ? 'رمز عبور قوی و مورد تایید است' : 'Strong password ready')
                              : (_isFa
                                  ? 'حداقل ۱۰ کاراکتر شامل حروف کوچک، بزرگ و عدد'
                                  : 'Min 10 chars: uppercase, lowercase, digit'),
                          style: TextStyle(
                            fontSize: 11,
                            color: strongOk ? p.emerald : p.fgMuted,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        key: const ValueKey('auth_generate_password_btn'),
                        onPressed: _generateSuggestedPassword,
                        icon: Icon(Icons.auto_fix_high_rounded, size: 15, color: p.violet),
                        label: Text(
                          _s.t('generate_password'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: p.violet,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const ValueKey('auth_register_submit_btn'),
                    onPressed: _busy ? null : _handleCompleteRegistration,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.violet,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(_isFa
                        ? 'تایید و ساخت حساب (ارسال نسخه PDF قوانین)'
                        : 'Verify & Create Account'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
