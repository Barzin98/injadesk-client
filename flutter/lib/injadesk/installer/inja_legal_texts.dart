/// Complete bilingual (FA / EN) Legal Agreement, Terms of Service, and
/// Security & Privacy Policy text embedded directly in the Installer so
/// users can read the full text offline prior to installation (Spec §3 & §6.3).
library injadesk_legal_texts;

import 'package:flutter_hbb/injadesk/features.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';

class InjaLegalTexts {
  static String title(InjaLang lang) => lang == InjaLang.fa
      ? 'قوانین، موافقتنامه کاربری و سیاست حریم خصوصی اینجادسک'
      : 'inJaDesk User Agreement, Terms of Service & Privacy Policy';

  static String fullText(InjaLang lang) {
    final base = lang == InjaLang.fa ? _faLegal : _enLegal;
    if (InjaFeatures.phraseAliasEnabled) return base;
    // SUSPENDED_PHRASE_ALIAS: remove 3-word alias wording while feature is dormant
    if (lang == InjaLang.fa) {
      return base
          .replaceFirst(
            '۵. شناسه ۱۰ رقمی، عبارت سه‌کلمه‌ای و سیاست نگهداری داده‌ها',
            '۵. شناسه ۱۰ رقمی و سیاست نگهداری داده‌ها',
          )
          .replaceFirst(
            '• هر نصب استاندارد اینجادسک یک شناسه عددی ۱۰ رقمی غیررند (مجهز به رقم کنترلی ضد خطای تایپ) و یک عبارت سه‌کلمه‌ای فارسی یکتا دریافت می‌کند. تا پیش از ورود به حساب کاربری، عبارت سه‌کلمه‌ای شما به‌صورت کامل مخفی می‌ماند.',
            '• هر نصب استاندارد اینجادسک یک شناسه عددی ۱۰ رقمی یکتا و غیررند (مجهز به رقم کنترلی ضد خطای تایپ) دریافت می‌کند.',
          )
          .replaceFirst(
            'شناسه‌های ویژه و عبارات خریداری‌شده از این قاعده مستثنی بوده و مادام‌العمر محفوظ می‌مانند.',
            'شناسه‌های ویژه از این قاعده مستثنی بوده و مادام‌العمر محفوظ می‌مانند.',
          );
    }
    return base
        .replaceFirst(
          '5. 10-Digit ID, 3-Word Alias & Data Retention Policy',
          '5. 10-Digit ID & Data Retention Policy',
        )
        .replaceFirst(
          '• Each standard installation receives a checksummed, non-vanity 10-digit ID paired with a unique 3-word Persian alias. For unauthenticated (guest) installations, the 3-word alias remains strictly hidden.',
          '• Each standard installation receives a unique checksummed, non-vanity 10-digit ID.',
        )
        .replaceFirst(
          'paid vanity IDs and custom aliases are permanently exempt.',
          'paid vanity IDs are permanently exempt.',
        );
  }

  static const String _faLegal = r'''
موافقتنامه کاربری، شرایط استفاده و سیاست امنیت و حریم خصوصی نرم‌افزار اینجادسک (نسخه ۱.۰ — ۱۴۰۵)

لطفاً پیش از نصب یا استفاده از نرم‌افزار اینجادسک (inJaDesk)، بندهای زیر را با دقت مطالعه فرمایید. کلیک روی دکمه نصب یا اجرای نسخه نصبی و پرتابل اینجادسک به منزله مطالعه کامل، آگاهی و پذیرش بی‌قیدوشرط تمامی مفاد این موافقتنامه است.

۱. معرفی، ماهیت مستقل و دامنه شمول
• اینجادسک (inJaDesk) یک پلتفرم تخصصی، مستقل و امن برای کنترل و پشتیبانی از راه دور رایانه‌ها و دستگاه‌های هوشمند است که با تمرکز بر کیفیت اتصال پایدار، سادگی کاربری و حفاظت حداکثری از حریم خصوصی طراحی شده است.
• مفاد این موافقتنامه شامل تمامی نسخه‌های نرم‌افزار کلاینت (ویندوز، اندروید، مک، لینوکس، پرتابل)، سرویس پس‌زمینه، وب‌سایت injadesk.com و پنل کاربری my.injadesk.com می‌شود.

۲. اعطای مجوز استفاده و حقوق مالکیت معنوی
• به شما مجوز غیرانحصاری، غیرقابل انتقال و قابل لغو برای نصب و استفاده قانونی از اینجادسک روی دستگاه‌های تحت مالکیت یا مجاز خود اعطا می‌گردد.
• نام تجاری «اینجادسک» و «inJaDesk»، لوگو، رابط کاربری اختصاصی، معماری سرور، سیستم شناسه‌دهی و مستندات اختصاصی متعلق به تیم اینجادسک است. اجزای هسته متن‌باز مورد استفاده در لایه ارتباطی مطابق شرایط مجوز مربوطه (AGPLv3) و با رعایت کامل حقوق پدیدآورندگان تفکیک و نگهداری می‌شوند.
• هرگونه مهندسی معکوس غیرمجاز برای دور زدن محدودیت‌های امنیتی، جعل هویت نرم‌افزار، توزیع نسخه‌های دست‌کاری‌شده به نام اینجادسک یا سوءاستفاده از نشان تجاری ممنوع است.

۳. حریم خصوصی پیش‌فرض و رمزنگاری سرتاسری (E2EE)
• تمامی نشست‌های ریموت دسکتاپ، انتقال فایل، صدا و کلیپ‌بورد میان دستگاه‌ها با رمزنگاری سرتاسری (End-to-End Encryption) محافظت می‌شوند. سرورهای مسیریابی و رله اینجادسک هرگز به محتوای صفحه نمایش، تصاویر وبکم، صدای میکروفون، فایل‌های ارسالی یا رمزهای نشست شما دسترسی نداشته و آن‌ها را ذخیره یا ضبط نمی‌کنند.
• اصل «حریم خصوصی پیش‌فرض»: در شروع برنامه، دسترسی اسپیکر، میکروفون و وبکم به‌صورت پیش‌فرض خاموش بوده و پس از پایان هر نشست ریموت مجدداً به حالت غیرفعال بازمی‌گردند، مگر آنکه کاربر آگاهانه گزینه «اجازه همیشگی» را در تنظیمات فعال نماید.
• در صورت فعال‌سازی خزانه ابری رمزها در حساب کاربری، داده‌ها با معماری Zero-Knowledge E2EE صرفاً در دستگاه کاربر رمزنگاری و رمزگشایی می‌شوند و حتی مدیران سرور نیز امکان مشاهده آن‌ها را ندارند.

۴. رضایت آگاهانه، مسئولیت کاربر و موارد استفاده غیرمجاز
• شما متعهد می‌شوید از اینجادسک صرفاً برای دسترسی به دستگاه‌های متعلق به خود یا دستگاه‌هایی که مالک/کاربر آن صراحتاً اجازه اتصال به شما داده است استفاده کنید.
• مسئولیت نگهداری امن از شناسه دستگاه، رمزهای موقت یا دائمی و مدیریت دسترسی‌های اعطاشده بر عهده کاربر است.
• هرگونه استفاده غیرقانونی، نفوذ بدون اجازه، حملات حدس رمز (Brute-Force)، اسکن شبکه، ارسال بدافزار، نقض قوانین جاری کشور یا تحمیل بار غیرمتعارف به سرورهای رله اکیداً ممنوع است و می‌تواند منجر به محدودیت یا مسدودسازی خودکار و دائمی دسترسی شود.

۵. شناسه ۱۰ رقمی، عبارت سه‌کلمه‌ای و سیاست نگهداری داده‌ها
• هر نصب استاندارد اینجادسک یک شناسه عددی ۱۰ رقمی غیررند (مجهز به رقم کنترلی ضد خطای تایپ) و یک عبارت سه‌کلمه‌ای فارسی یکتا دریافت می‌کند. تا پیش از ورود به حساب کاربری، عبارت سه‌کلمه‌ای شما به‌صورت کامل مخفی می‌ماند.
• متادیتای فنی حداقلی (مانند زمان اتصال و وضعیت سلامت سرورها) صرفاً جهت امنیت، عیب‌یابی شبکه و مقابله با سوءاستفاده حداکثر به مدت ۳ ماه (۹۰ روز) نگهداری و پس از آن به‌صورت خودکار پاک‌سازی می‌شود.
• شناسه‌های رایگان که به مدت ۳ سال متوالی هیچ‌گونه فعالیتی نداشته باشند ممکن است برای استفاده مجدد آزادسازی شوند. شناسه‌های ویژه و عبارات خریداری‌شده از این قاعده مستثنی بوده و مادام‌العمر محفوظ می‌مانند.

۶. نصب سرویس پس‌زمینه، فایروال و بروزرسانی‌های امنیتی
• در نسخه نصبی ویندوز، برنامه در مسیر استاندارد C:\Program Files\inJaDesk نصب شده و سرویس پس‌زمینه اختصاصی و قواعد مجاز Windows Firewall را برای برقراری اتصال پایدار (از جمله در صفحه قفل و پنجره‌های UAC) پیکربندی می‌کند. در هر زمان می‌توانید سرویس را از بخش تنظیمات یا سیستم‌تری متوقف کرده یا نرم‌افزار را به‌صورت کامل حذف (Uninstall) نمایید.
• جهت حفظ امنیت، برنامه ممکن است وجود نسخه‌های جدیدتر یا اصلاحیه‌های امنیتی را بررسی و به شما اطلاع‌رسانی کند. نصب بروزرسانی‌های امنیتی برای پایداری و حفاظت در برابر آسیب‌پذیری‌ها توصیه می‌شود.

۷. گزارش خطای فنی (Crash Telemetry) و اختیار کاربر
• برای شناسایی و رفع سریع باگ‌های نرم‌افزاری، ممکن است گزارش فنی کرش (شامل ردپای فنی خطا، نسخه برنامه و نسخه سیستم‌عامل — کاملاً عاری از رمز عبور، تصویر صفحه، نام فایل‌ها و اطلاعات شخصی) به‌صورت رمزنگاری‌شده به سرور ارسال شود.
• شما در هر زمان می‌توانید ارسال گزارش خطای فنی را از بخش «تنظیمات پیشرفته» غیرفعال کنید.

۸. استفاده منصفانه (Fair Usage)، حساب کاربری و لغو دسترسی از راه دور
• اینجادسک با مدل دسترسی پایه رایگان (Freemium) و سیاست «استفاده منصفانه» ارائه می‌شود تا کیفیت و سرعت سرورها برای عموم کاربران پایدار بماند. در صورت مصرف تجاری گسترده یا ترافیک غیرمتعارف مداوم، ممکن است محدودیت‌های نرم رله یا پیشنهاد پلن‌های حرفه‌ای اعمال شود.
• ورود به حساب کاربری کاملاً اختیاری است. هنگام ورود به حساب، ادغام مخاطبین محلی با حساب ابری (Smart Merge) تنها پس از تایید صریح شما انجام می‌شود.
• کاربران در هر زمان می‌توانند از طریق پنل my.injadesk.com دستگاه‌های متصل خود را لغو دسترسی و ریست کارخانه (Factory Reset) کرده یا درخواست حذف دائمی حساب کاربری ثبت کنند.

۹. سلب مسئولیت و حدود ضمانت
• نرم‌افزار اینجادسک «همان‌گونه که هست» (As-Is) و با حداکثر تلاش فنی جهت پایداری و امنیت ارائه می‌شود. با این حال، کیفیت اتصال به وضعیت اینترنت کاربر، تجهیزات شبکه، فایروال‌های محلی و تنظیمات سیستم‌عامل وابسته است.
• تیم اینجادسک در قبال خسارات غیرمستقیم، از دست رفتن داده‌ها ناشی از عدم تهیه نسخه پشتیبان توسط کاربر، قطعی شبکه‌های مخابراتی یا سوءاستفاده اشخاص ثالث در نتیجه افشای رمز عبور توسط کاربر مسئولیتی بر عهده ندارد.

۱۰. تغییرات موافقتنامه، فسخ و راه‌های ارتباطی
• اینجادسک حق به‌روزرسانی مفاد این موافقتنامه را جهت انطباق با ویژگی‌های جدید و الزامات امنیتی محفوظ می‌دارد؛ نسخه معتبر همواره در وب‌سایت رسمی منتشر خواهد شد و ادامه استفاده از نرم‌افزار به منزله پذیرش نسخه جدید است.
• در صورت عدم موافقت با هر یک از بندها، می‌توانید از نصب صرف‌نظر کرده یا در هر زمان برنامه را به‌طور کامل از سیستم خود حذف کنید.

مرجع آنلاین قوانین و حریم خصوصی: https://injadesk.com/terms و https://injadesk.com/privacy
پشتیبانی و گزارش موارد امنیتی: support@injadesk.com
''';

  static const String _enLegal = r'''
inJaDesk End-User License Agreement, Terms of Service & Privacy Policy (v1.0 — 2026)

Please read the following terms carefully before installing or using inJaDesk. Clicking Install or running either the standard or portable edition constitutes full awareness and unconditional acceptance of every clause below.

1. Platform Identity & Scope
• inJaDesk is an independent, dedicated, and security-first remote desktop and technical support platform built for reliable low-latency connectivity, clean usability, and strict user privacy.
• This agreement governs all official inJaDesk client editions (Windows, Android, macOS, Linux, Portable), background services, the official website (https://injadesk.com), and the user dashboard (https://my.injadesk.com).

2. Software License & Intellectual Property
• You are granted a non-exclusive, non-transferable, revocable license to install and lawfully use inJaDesk on devices you own or are explicitly authorized to administer.
• The inJaDesk name, logo, custom user interface, server architecture, identity system, and documentation are proprietary assets of inJaDesk. Underlying open-source transport components remain strictly isolated and governed by their respective license terms (AGPLv3).
• Unauthorized reverse engineering to bypass security safeguards, impersonating official binaries, or redistributing tampered packages under the inJaDesk name is strictly prohibited.

3. Privacy by Default & End-to-End Encryption (E2EE)
• Every remote desktop session, file transfer, audio stream, and clipboard exchange is protected by End-to-End Encryption. inJaDesk signaling and relay servers never inspect, decode, store, or record your screen contents, webcam, microphone, files, or session credentials.
• Privacy by Default: speaker output, microphone, and webcam start disabled by default and automatically reset to disabled after every remote session ends unless you explicitly opt into always-on access in Settings.
• When Cloud Credential Vault is enabled, saved secrets are encrypted and decrypted strictly on your device using Zero-Knowledge E2EE (Argon2id + XChaCha20-Poly1305); server operators cannot view your vault contents.

4. Informed Consent, Acceptable Use & Prohibited Conduct
• You agree to use inJaDesk solely on systems you own or where the device owner/user has provided explicit, informed consent for remote access.
• You are solely responsible for safeguarding your device ID, ephemeral or permanent passwords, and authorized access permissions.
• Any unlawful access, unauthorized intrusion, brute-force attacks, network scanning, malware delivery, or abuse of relay infrastructure is strictly prohibited and may result in automated and permanent access termination.

5. 10-Digit ID, 3-Word Alias & Data Retention Policy
• Each standard installation receives a checksummed, non-vanity 10-digit ID paired with a unique 3-word Persian alias. For unauthenticated (guest) installations, the 3-word alias remains strictly hidden.
• Minimal technical metadata required for service reliability, security auditing, and abuse prevention is retained for a maximum of 3 months (90 days) and automatically purged thereafter.
• Free IDs that remain completely inactive for 3 consecutive years may be reclaimed; paid vanity IDs and custom aliases are permanently exempt.

6. Background Service, Firewall Configuration & Security Updates
• On Windows, the standard edition installs into C:\Program Files\inJaDesk and configures the dedicated background service and Windows Firewall allowances required for unattended access, lock-screen control, and UAC interaction. You may stop the service or completely uninstall the software at any time.
• To keep your device protected, the application may check for newer releases and security patches and notify you within the interface.

7. Technical Crash Telemetry & User Control
• To diagnose and resolve software defects rapidly, privacy-scrubbed crash reports (strictly limited to stack trace, app version, and OS version — zero passwords, zero screenshots, zero personal files) may be sent securely over HTTPS.
• You can disable crash telemetry at any time under Advanced Settings.

8. Fair Usage, Optional Account & Remote Device Revocation
• inJaDesk follows a Freemium model with soft Fair Usage policies to preserve high-speed stability for all users. Sustained commercial-scale or abnormal relay load may be subject to soft relay policies or professional plan options.
• Creating an account is entirely optional. When signing in, merging local saved peers into your cloud account (Smart Merge) occurs only after your explicit confirmation.
• You may revoke and remotely factory-reset any linked device or permanently delete your account at any time via https://my.injadesk.com.

9. Disclaimer of Warranties & Limitation of Liability
• inJaDesk is provided "as is" with reasonable engineering care for security and availability. Connection quality depends on third-party internet networks, routers, local firewalls, and operating system configurations outside our control.
• inJaDesk shall not be liable for indirect or incidental damages, data loss due to lack of user backups, ISP/network outages, or unauthorized access resulting from user disclosure of passwords.

10. Amendments, Termination & Contact
• inJaDesk reserves the right to update this agreement to reflect new capabilities or security requirements. The latest binding version is published online, and continued use constitutes acceptance.
• If you do not agree with any provision, cancel installation or uninstall the application at any time.

Online reference: https://injadesk.com/terms and https://injadesk.com/privacy
Support & security contact: support@injadesk.com
''';
}
