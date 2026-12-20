/// Complete bilingual (FA / EN) Legal Agreement, Terms of Service, and
/// Security & Privacy Policy text embedded directly in the Installer so
/// users can read the full text offline prior to installation (Spec §3 & §6.3).
library injadesk_legal_texts;

import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';

class InjaLegalTexts {
  static String title(InjaLang lang) => lang == InjaLang.fa
      ? 'قوانین، موافقتنامه کاربری و سیاست حریم خصوصی اینجادسک'
      : 'inJaDesk User Agreement, Terms of Service & Privacy Policy';

  static String fullText(InjaLang lang) =>
      lang == InjaLang.fa ? _faLegal : _enLegal;

  static const String _faLegal = '''
موافقتنامه کاربری و سیاست امنیت و حریم خصوصی اینجادسک (نسخه ۱.۰ — ۱۴۰۵)

۱. معرفی و ماهیت مستقل
اینجادسک (inJaDesk) یک نرم‌افزار تخصصی، مستقل و امن برای کنترل از راه دور سیستم‌ها است. نصب و استفاده از نسخه نصبی یا پرتابل اینجادسک به منزله پذیرش کامل بندهای این موافقتنامه است.

۲. حریم خصوصی پیش‌فرض و رمزنگاری سرتاسری (E2EE)
• تمامی ارتباطات ریموت دسکتاپ به‌صورت سرتاسری رمزنگاری شده و سرورهای اینجادسک هرگز به محتوای صفحه نمایش، صدا، میکروفون، وبکم، فایل‌ها یا کلیپ‌بورد شما دسترسی ندارند.
• به صورت پیش‌فرض، اسپیکر، میکروفون و وبکم در شروع برنامه غیرفعال بوده و پس از پایان هر نشست ریموت به حالت غیرفعال بازمی‌گردند.
• در صورت فعال‌سازی خزانه ابری رمزها، رمزگشایی صرفاً روی دستگاه شما با کلید شخصی انجام می‌شود (Zero-Knowledge E2EE).

۳. شناسه ۱۰ رقمی، عبارت سه‌کلمه‌ای و سیاست نگهداری
• هر دستگاه یک شناسه عددی ۱۰ رقمی غیررند و یک عبارت سه‌کلمه‌ای فارسی دریافت می‌کند. تا پیش از ورود به حساب کاربری، عبارت سه‌کلمه‌ای شما مخفی می‌ماند.
• متادیتای فنی تاریخچه اتصالات صرفاً جهت امنیت، پایداری سرویس و مقابله با سوءاستفاده حداکثر به مدت ۳ ماه (۹۰ روز) روی سرور نگهداری و پس از آن به‌صورت خودکار پاک‌سازی می‌شود.
• شناسه‌های رایگان غیرفعال پس از ۳ سال عدم استفاده ممکن است آزادسازی شوند (شناسه‌ها و عبارات خریداری‌شده از این قاعده مستثنی هستند).

۴. گزارش خطای فنی (Crash Telemetry)
• برای رفع سریع خطاها، ممکن است گزارش کرش فنی (صرفاً شامل Stack Trace، نسخه برنامه و سیستم‌عامل — کاملاً عاری از رمز عبور، تصویر صفحه و داده‌های شخصی) به‌صورت امن به سرور ارسال شود. این قابلیت هر زمان از بخش تنظیمات پیشرفته قابل غیرفعال‌سازی است.

۵. امنیت، سوءاستفاده و حذف حساب
• هرگونه تلاش برای دسترسی غیرمجاز، حملات Brute-Force یا سوءاستفاده از زیرساخت رله ممنوع است و منجر به مسدودسازی خودکار می‌شود.
• کاربران در هر زمان می‌توانند از طریق پنل my.injadesk.com دستگاه‌های متصل خود را لغو دسترسی (و ریست) کرده یا درخواست حذف دائمی حساب ثبت کنند.

مرجع آنلاین: https://injadesk.com/terms و https://injadesk.com/privacy
''';

  static const String _enLegal = '''
inJaDesk User Agreement, Terms of Service & Privacy Policy (v1.0 — 2026)

1. Dedicated Remote Desktop Platform
inJaDesk is an independent, dedicated, and security-first remote desktop platform. Installing or running the standard or portable edition constitutes full acceptance of this agreement.

2. Privacy by Default & End-to-End Encryption (E2EE)
• All remote desktop sessions are end-to-end encrypted. inJaDesk servers never inspect, store, or record your screen contents, audio, microphone, webcam, files, or clipboard.
• By default, speaker output, microphone, and webcam start disabled and automatically reset to disabled after each remote session unless explicitly enabled as always-on in Settings.
• Saved credentials in the Cloud Vault are encrypted strictly client-side (Zero-Knowledge E2EE using Argon2id + XChaCha20-Poly1305).

3. 10-Digit ID, 3-Word Alias & Data Retention
• Each installation receives a checksummed 10-digit non-vanity ID bound to a unique 3-word Persian alias. Guest (unauthenticated) devices keep their 3-word alias strictly hidden.
• Minimal technical connection metadata is retained for a maximum of 3 months (90 days) exclusively for security auditing and stability, and purged automatically thereafter.
• Inactive free IDs unused for 3 years may be reclaimed (paid vanity IDs and custom phrases are permanently exempt).

4. Automated Technical Crash Telemetry
• To resolve bugs rapidly, non-sensitive crash diagnostics (stack trace, app version, OS info only — zero passwords, zero screenshots, zero personal data) may be transmitted over HTTPS. You can disable this anytime in Advanced Settings.

5. Security, Abuse & Account Deletion
• Unauthorized access attempts, brute-force attacks, or relay infrastructure abuse are strictly prohibited and automatically blocked.
• Users may revoke and factory-reset any linked device or permanently delete their account at any time via https://my.injadesk.com.

Online reference: https://injadesk.com/terms and https://injadesk.com/privacy
''';
}
