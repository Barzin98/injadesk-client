/// Complete bilingual Persian (default RTL) and English (LTR) string table
/// for InjaDesk Installer, Main Window, Settings, Remote Session, and Dialogs.
/// Shared across Windows, Android, macOS, Linux, and iOS.
library injadesk_strings;

import 'package:flutter/widgets.dart';
import 'package:flutter_hbb/injadesk/features.dart';

enum InjaLang { fa, en }

class InjaStrings {
  final InjaLang lang;

  const InjaStrings(this.lang);

  bool get isRtl => lang == InjaLang.fa;
  TextDirection get direction => isRtl ? TextDirection.rtl : TextDirection.ltr;

  String t(String key) {
    if (!InjaFeatures.phraseAliasEnabled) {
      final suspendedMap = lang == InjaLang.fa ? _faSuspendedAlias : _enSuspendedAlias;
      final override = suspendedMap[key];
      if (override != null) return override;
    }
    final map = lang == InjaLang.fa ? _fa : _en;
    return map[key] ?? _en[key] ?? key;
  }

  /// SUSPENDED_PHRASE_ALIAS: Clean 10-digit-only overrides active while 3-word phrases are suspended.
  static const Map<String, String> _faSuspendedAlias = {
    'target_input_placeholder': '36 12 48 75 70',
    'target_input_hint': 'محل ورود کد مقصد',
    'quick_share_qr_hint': 'اسکن با اپلیکیشن اینجادسک (شامل کد ۱۰ رقمی و رمز موقت)',
    'quick_share_email_sub': 'شامل QR کد + شناسه ۱۰ رقمی + رمز',
    'quick_share_sms_sub': 'شامل شناسه ۱۰ رقمی + رمز موقت',
  };

  static const Map<String, String> _enSuspendedAlias = {
    'target_input_placeholder': '36 12 48 75 70',
    'target_input_hint': 'Enter Target Device ID',
    'quick_share_qr_hint': 'Scan with inJaDesk (encodes 10-digit ID & password)',
    'quick_share_email_sub': 'Includes QR code + 10-Digit ID + Password',
    'quick_share_sms_sub': 'Includes 10-Digit ID + Password only',
  };

  static const Map<String, String> _fa = {
    'app_name': 'اینجادسک',
    'app_subtitle': 'ریموت دسکتاپ امن، سریع و تخصصی',
    'version_prefix': 'نسخه',

    // Installer (Spec §3)
    'installer_terms_link': 'قوانین، موافقتنامه و حریم خصوصی',
    'installer_accept_note': 'زدن دکمه نصب یعنی قبول توافقنامه و قوانین اینجادسک',
    'installer_install_btn': 'نصب و اجرای برنامه',
    'installer_installing_title': 'در حال نصب اینجادسک...',
    'installer_done_title':
        'نصب برنامه به اتمام رسید، هم‌اکنون اجرا خواهد شد — با تشکر از اعتماد و انتخاب شما',

    // Window controls (Spec §7.1)
    'btn_close_to_tray': 'انتقال به سیستم‌تری (فعال در پس‌زمینه)',
    'btn_minimize': 'کوچک کردن پنجره',
    'btn_full_exit': 'خروج کامل',
    'btn_clean_restart': 'راه‌اندازی مجدد تمیز',
    'exit_confirm_title': 'توقف کامل اینجادسک و سرویس',
    'exit_confirm_body':
        'با خروج کامل، برنامه و سرویس پس‌زمینه به‌طور کامل متوقف می‌شوند و امکان اتصال ریموت به این دستگاه قطع خواهد شد. آیا مطمئن هستید؟',
    'exit_confirm_yes': 'بله، خروج کامل',
    'exit_confirm_cancel': 'انصراف',

    // Auth & Profile (Spec §6)
    'login_register': 'ورود / ثبت‌نام',
    'login_panel': 'ورود به پنل',
    'my_panel': 'پنل کاربری من',
    'logout': 'خروج',
    'login_with_google': 'ورود سریع با اکانت گوگل',
    'login_with_email': 'ورود با ایمیل دلخواه خودم',
    'login_with_phone': 'ورود با شماره همراه',
    'generate_password': 'تولید رمز پیشنهادی',

    // My ID vs Target Input (Spec §7.2)
    'my_id_card_title': 'شناسه دستگاه شما',
    'generating_id': 'در حال تولید شناسه شما . . .',
    'login_to_view_alias': 'برای دیدن معادل کلمه‌ای کد خود وارد شوید',
    'copy_code': 'کپی کد',
    'copy_alias': 'کپی عبارت',
    'copy_password': 'کپی رمز',
    'target_input_placeholder': 'کد ۱۰ رقمی یا عبارت سه‌کلمه‌ای مقصد',
    'target_input_hint': 'محل ورود کد یا عبارت مقصد',
    'connect_btn': 'اتصال ریموت',
    'tick_valid_code': 'ساختار کد معتبر است',
    'tick_peer_online': 'دستگاه مقصد آنلاین است',
    'code_verify_idle': 'صحت سنجی کد',
    'code_verify_checking': 'در حال بررسی اعتبار کد در سرور...',
    'code_verify_valid': 'کد معتبر است',
    'code_verify_invalid': 'کد صحیح نمیباشد',
    'code_verify_network_error': 'خطا در بررسی کد — اتصال اینترنت را بررسی کنید',
    'peer_status_idle': 'وضعیت آنلاین بودن کاربر مقصد',
    'peer_status_checking': 'در حال بررسی وضعیت کاربر مقصد...',
    'peer_status_online': 'کاربر مقصد آنلاین است',
    'peer_status_offline': 'کاربر مقصد آفلاین است',

    // Privacy Controls (Spec §7.3)
    'privacy_speaker': 'صدای خروجی',
    'privacy_mic': 'میکروفون',
    'privacy_webcam': 'وبکم',
    'privacy_clipboard': 'کلیپ بورد',
    'privacy_shield_btn': 'سپر امنیت و حریم خصوصی',
    'privacy_confirm_title': 'تایید دسترسی حریم خصوصی',
    'privacy_confirm_mic': 'آیا مطمئن هستید که می‌خواهید میکروفون را فعال کنید؟',
    'privacy_confirm_webcam': 'آیا مطمئن هستید که می‌خواهید وبکم را فعال کنید؟',
    'privacy_no_camera': 'دوربینی روی این سیستم شناسایی نشد',

    // Bottom Tabs (Spec §7.4)
    'tab_recent': 'اتصال‌های اخیر',
    'tab_favorites': 'فهرست ذخیره من',
    'tab_my_devices': 'دستگاه‌های اکانت',
    'tab_lan': 'شبکه محلی',
    'create_desktop_shortcut': 'ساخت شورتکات مستقیم این ریموت روی دسکتاپ',

    // System Tray & Updater (Spec §7.5)
    'tray_chat': 'چت نشست فعال',
    'tray_full_exit': 'خروج کامل',
    'tray_running_toast': 'اینجادسک در پس‌زمینه فعال است',
    'update_up_to_date': 'به‌روز است',
    'update_available': 'نسخه جدید آماده است',
    'update_now': 'به‌روزرسانی',

    // Remote Session (Spec §9)
    'guest_multi_tab_title': 'ریموت هم‌زمان تا ۳ سیستم',
    'guest_multi_tab_body':
        'برای قابلیت ریموت هم‌زمان تا ۳ سیستم، به ناوگان امن ما بپیوندید (نشست فعلی شما قطع نخواهد شد).',
    'recording_active': 'در حال ضبط جلسه',
    'privacy_mode': 'حالت مخفی',
    'lock_remote_input': 'قفل موس و کیبورد مقصد',
    'switch_sides': 'جابه‌جایی طرفین',
    'quick_actions': 'فرمان‌های سریع',
    'auto_reconnecting': 'در حال اتصال مجدد خودکار...',

    // Portable Edition (Spec §2.2)
    'portable_badge': 'نسخه پرتابل (موقت و بدون سرویس)',
    'portable_no_login_hint':
        'در نسخه پرتابل ورود به اکانت غیرفعال است و در هر اجرا شناسه و رمز جدید تولید می‌شود.',

    // Settings (Spec §8)
    'settings_title': 'تنظیمات',
    'settings_advanced': 'تنظیمات پیشرفته',

    // v2.0 Quick Share Modal
    'quick_share_btn': 'اشتراک‌گذاری سریع',
    'quick_share_title': 'اشتراک‌گذاری سریع اطلاعات اتصال',
    'quick_share_qr_hint': 'اسکن با اپلیکیشن اینجادسک (شامل کد عددی، عبارت و رمز)',
    'quick_share_email_btn': 'ارسال توسط ایمیل',
    'quick_share_email_sub': 'شامل QR کد + شناسه + عبارت + رمز',
    'quick_share_sms_btn': 'ارسال توسط پیامک',
    'quick_share_sms_sub': 'شامل شناسه عددی + عبارت + رمز',
    'quick_share_copy_all': 'کپی یکجا',
    'quick_share_send_now': 'ارسال امن',
    'quick_share_email_hint': 'نشانی ایمیل گیرنده (مثلاً friend@gmail.com)',
    'quick_share_sms_hint': 'شماره همراه گیرنده (مثلاً 09123456789)',
    'quick_share_login_required': 'برای ارسال از طریق ایمیل یا پیامک ابتدا وارد حساب کاربری شوید.',

    // v2.0 Timed Password Lock
    'pw_lock_title': 'قفل زمان‌دار رمز موقت',
    'pw_lock_toggle': 'قفل کردن رمز موقت (ثابت ماندن تا پایان زمان انتخابی)',
    'pw_lock_duration_label': 'مدت زمان قفل رمز:',
    'pw_lock_apply': 'اعمال قفل',
    'pw_lock_unlock': 'باز کردن قفل و ذخیره',
    'pw_lock_applied_notice':
        'رمز موقت شما با موفقیت قفل شد و تا پایان زمان تعیین‌شده تغییر نخواهد کرد (پس از اتمام زمان، به‌صورت خودکار ریست و تغییر می‌کند). برای غیرفعال کردن قفل در هر زمان، کافیست مجدداً وارد همین بخش «قفل رمز» شوید و تیک قفل را بردارید.',
    'pw_lock_disabled_refresh': 'رمز موقت قفل است؛ برای تغییر ابتدا قفل را باز کنید',
    'pw_lock_tooltip': 'قفل زمان‌دار رمز موقت',
    'unit_minute': 'دقیقه',
    'unit_hour': 'ساعت',
    'unit_day': 'روز',
    'unit_week': 'هفته',
    'unit_month': 'ماه',
    'unit_year': 'سال',

    // v2.0 Target Card
    'paste_clipboard_tooltip': 'جایگذاری از کلیپ‌بورد',
    'p2p_secure_badge': 'اتصال P2P امن',

    // v2.0 Smart Installer & Pre-Install Update Checker
    'installer_update_btn': 'آپدیت به ورژن جدید',
    'installer_downgrade_title': 'نسخه جدیدتری روی سیستم نصب است',
    'installer_downgrade_msg':
        'کاربر گرامی، هم‌اکنون روی سیستم شما ورژن بالاتری از برنامه نصب می‌باشد، پیشنهاد می‌گردد که از همین ورژن استفاده نمایید، ولی چنانچه تمایل به نصب ورژن قدیمی را دارید، ابتدا برنامه قبلی را حذف و سپس ورژن قدیمی را نصب نمایید',
    'installer_downgrade_ok': 'تایید و بستن',
    'installer_checking_update': 'در حال بررسی آخرین نسخه از سرورهای اینجادسک...',
    'installer_new_ver_found': 'نسخه جدیدتری از اینجادسک منتشر شده است',
    'installer_download_and_install': 'دانلود و نصب نسخه جدید',
    'installer_continue_current': 'ادامه نصب همین نسخه',

    // v2.0 In-App Auto-Updater & System Tray Popup
    'updater_dialog_title': 'نسخه جدید اینجادسک منتشر شد',
    'updater_changes_header': 'فهرست تغییرات و بهبودها:',
    'updater_auto_btn': 'دانلود و نصب اتوماتیک',
    'updater_later_btn': 'بعداً',
    'updater_downloading': 'در حال دانلود نسخه جدید...',
    'updater_verifying': 'در حال تایید سلامت و امضای فایل...',
    'updater_launching': 'در حال اجرای نصب خودکار و راه‌اندازی مجدد...',
    'updater_tray_title': 'آپدیت جدید اینجادسک آماده است',
    'updater_tray_body': 'نسخه جدید منتشر شده است؛ برای مشاهده تغییرات و نصب خودکار پنجره اینجادسک را باز کنید.',
  };

  static const Map<String, String> _en = {
    'app_name': 'inJaDesk',
    'app_subtitle': 'Dedicated, Fast & Secure Remote Desktop',
    'version_prefix': 'Version',

    // Installer
    'installer_terms_link': 'Terms, Agreement & Privacy Policy',
    'installer_accept_note': 'Clicking Install means you accept inJaDesk Terms & Policies',
    'installer_install_btn': 'Install & Launch',
    'installer_installing_title': 'Installing inJaDesk...',
    'installer_done_title':
        'Installation complete — launching now. Thank you for trusting inJaDesk!',

    // Window controls
    'btn_close_to_tray': 'Minimize to System Tray (Keep Service Active)',
    'btn_minimize': 'Minimize',
    'btn_full_exit': 'Full Exit',
    'btn_clean_restart': 'Clean Restart',
    'exit_confirm_title': 'Stop inJaDesk & Background Service',
    'exit_confirm_body':
        'Full Exit completely stops the application and background service. Incoming remote connections will be disconnected. Continue?',
    'exit_confirm_yes': 'Yes, Full Exit',
    'exit_confirm_cancel': 'Cancel',

    // Auth & Profile
    'login_register': 'Sign In / Register',
    'login_panel': 'Sign In',
    'my_panel': 'My User Panel',
    'logout': 'Sign Out',
    'login_with_google': 'Continue with Google',
    'login_with_email': 'Continue with Email',
    'login_with_phone': 'Sign in with Mobile Number',
    'generate_password': 'Generate Strong Password',

    // My ID vs Target Input
    'my_id_card_title': 'Your Device ID',
    'generating_id': 'Generating your ID . . .',
    'login_to_view_alias': 'Sign in to reveal your 3-word alias',
    'copy_code': 'Copy ID',
    'copy_alias': 'Copy Phrase',
    'copy_password': 'Copy Password',
    'target_input_placeholder': 'Enter 10-digit ID or 3-word phrase',
    'target_input_hint': 'Target ID or 3-Word Alias',
    'connect_btn': 'Connect',
    'tick_valid_code': 'Valid ID format',
    'tick_peer_online': 'Remote device is online',
    'code_verify_idle': 'Code validation',
    'code_verify_checking': 'Verifying code on server...',
    'code_verify_valid': 'Code is valid',
    'code_verify_invalid': 'Code is invalid',
    'code_verify_network_error': 'Verification failed — check internet connection',
    'peer_status_idle': 'Remote user online status',
    'peer_status_checking': 'Checking remote user status...',
    'peer_status_online': 'Remote user is online',
    'peer_status_offline': 'Remote user is offline',

    // Privacy Controls
    'privacy_speaker': 'Speaker',
    'privacy_mic': 'Microphone',
    'privacy_webcam': 'Webcam',
    'privacy_clipboard': 'Clipboard',
    'privacy_shield_btn': 'Security & Privacy Shield',
    'privacy_confirm_title': 'Confirm Privacy Access',
    'privacy_confirm_mic': 'Are you sure you want to enable the microphone?',
    'privacy_confirm_webcam': 'Are you sure you want to enable the webcam?',
    'privacy_no_camera': 'No webcam detected on this device',

    // Bottom Tabs
    'tab_recent': 'Recent',
    'tab_favorites': 'Favorites',
    'tab_my_devices': 'My Devices',
    'tab_lan': 'Local Network',
    'create_desktop_shortcut': 'Create direct desktop shortcut for this remote',

    // System Tray & Updater
    'tray_chat': 'Active Session Chat',
    'tray_full_exit': 'Full Exit & Stop',
    'tray_running_toast': 'inJaDesk is active in the background',
    'update_up_to_date': 'Up to date',
    'update_available': 'Update available',
    'update_now': 'Update',

    // Remote Session
    'guest_multi_tab_title': 'Up to 3 Concurrent Remote Sessions',
    'guest_multi_tab_body':
        'Sign in to unlock up to 3 concurrent remote tabs (your active session will not be interrupted).',
    'recording_active': 'Recording Session',
    'privacy_mode': 'Privacy Mode',
    'lock_remote_input': 'Lock Remote Mouse & Keyboard',
    'switch_sides': 'Switch Sides',
    'quick_actions': 'Quick Actions',
    'auto_reconnecting': 'Auto-reconnecting...',

    // Portable Edition
    'portable_badge': 'Portable Mode (Ephemeral, No Service)',
    'portable_no_login_hint':
        'Sign-in is disabled in Portable mode; a fresh temporary ID & password are generated on each launch.',

    // Settings
    'settings_title': 'Settings',
    'settings_advanced': 'Advanced Settings',

    // v2.0 Quick Share Modal
    'quick_share_btn': 'Quick Share',
    'quick_share_title': 'Quick Share Connection Details',
    'quick_share_qr_hint': 'Scan with inJaDesk (encodes ID, phrase & password)',
    'quick_share_email_btn': 'Send via Email',
    'quick_share_email_sub': 'Includes QR code + ID + Phrase + Password',
    'quick_share_sms_btn': 'Send via SMS',
    'quick_share_sms_sub': 'Includes ID + Phrase + Password only',
    'quick_share_copy_all': 'Copy All',
    'quick_share_send_now': 'Send Securely',
    'quick_share_email_hint': 'Recipient email (e.g. friend@gmail.com)',
    'quick_share_sms_hint': 'Recipient mobile (e.g. 09123456789)',
    'quick_share_login_required': 'Please sign in first to send invitations via Email or SMS.',

    // v2.0 Timed Password Lock
    'pw_lock_title': 'Timed Password Lock',
    'pw_lock_toggle': 'Lock temporary password until selected time expires',
    'pw_lock_duration_label': 'Lock duration:',
    'pw_lock_apply': 'Apply Lock',
    'pw_lock_unlock': 'Unlock & Save',
    'pw_lock_applied_notice':
        'Your temporary password is now locked and will remain fixed until the timer expires (after which it automatically resets). To unlock anytime, reopen Password Lock and uncheck the lock option.',
    'pw_lock_disabled_refresh': 'Password is locked — unlock it first to regenerate',
    'pw_lock_tooltip': 'Timed Password Lock',
    'unit_minute': 'Minute(s)',
    'unit_hour': 'Hour(s)',
    'unit_day': 'Day(s)',
    'unit_week': 'Week(s)',
    'unit_month': 'Month(s)',
    'unit_year': 'Year(s)',

    // v2.0 Target Card
    'paste_clipboard_tooltip': 'Paste from Clipboard',
    'p2p_secure_badge': 'Secure P2P',

    // v2.0 Smart Installer & Pre-Install Update Checker
    'installer_update_btn': 'Update to New Version',
    'installer_downgrade_title': 'A Newer Version Is Already Installed',
    'installer_downgrade_msg':
        'Dear user, a newer version of inJaDesk is already installed on your system. We recommend keeping the newer version. If you still prefer installing an older version, please uninstall the existing version first and then run this installer.',
    'installer_downgrade_ok': 'OK & Close',
    'installer_checking_update': 'Checking inJaDesk servers for the latest version...',
    'installer_new_ver_found': 'A newer version of inJaDesk is available',
    'installer_download_and_install': 'Download & Install Latest',
    'installer_continue_current': 'Continue with This Version',

    // v2.0 In-App Auto-Updater & System Tray Popup
    'updater_dialog_title': 'New inJaDesk Update Available',
    'updater_changes_header': 'What’s New & Improvements:',
    'updater_auto_btn': 'Download & Install Automatically',
    'updater_later_btn': 'Later',
    'updater_downloading': 'Downloading new version...',
    'updater_verifying': 'Verifying package integrity...',
    'updater_launching': 'Launching automatic upgrade & restart...',
    'updater_tray_title': 'inJaDesk Update Available',
    'updater_tray_body': 'A new version is ready. Open inJaDesk to view changes and install automatically.',
  };
}

