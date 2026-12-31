import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/injadesk/home/inja_main_window.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';

void main() {
  String valid10DigitId(String nineDigits) {
    final c = computeDammCheckDigit(nineDigits);
    return '$nineDigits$c';
  }

  testWidgets(
    'InjaMainWindow enforces strict My ID vs Target Input split, Dual Checkmarks, and Guest alias hiding',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1100, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final myId = valid10DigitId('253270964');
      final peerId = valid10DigitId('481920375');
      final offlinePeer = valid10DigitId('719283746');
      final unallocatedRandomId = valid10DigitId('545454544'); // 5454545445 passes Damm but is never allocated
      String? connectedId;

      final ctrl = InjaAppController(
        myNumericId: myId,
        myAliasPhraseFa: 'سیب دریا باران',
        isLoggedIn: false,
        resolveTargetOverride: (query) async {
          final norm = normalizeNumericId(query);
          if (norm == peerId) {
            return InjaResolvedTarget(
              valid: true,
              numericId: peerId,
              formattedId: formatGroupedNumericId(peerId),
              isOnline: true,
              isGuest: true,
            );
          }
          if (norm == offlinePeer) {
            return InjaResolvedTarget(
              valid: true,
              numericId: offlinePeer,
              formattedId: formatGroupedNumericId(offlinePeer),
              isOnline: false,
              isGuest: true,
            );
          }
          return const InjaResolvedTarget(
            valid: false,
            numericId: '',
            formattedId: '',
            isOnline: false,
            isGuest: true,
          );
        },
        onConnectPeer: (id, {displayTitle, viewOnly = false}) async {
          connectedId = id;
        },
      );
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(body: InjaMainWindow(controller: ctrl)),
        ),
      );

      // 1. My ID uses Design #3 (Segmented Pair Tiles) at exact 58px aligned height and hides suspended phrase
      final idWellFinder = find.byKey(const ValueKey('my_id_design_3_well'));
      expect(idWellFinder, findsOneWidget);
      expect(tester.getSize(idWellFinder).height, equals(58.0));
      for (final pair in formatGroupedNumericId(myId).split(' ')) {
        expect(find.descendant(of: idWellFinder, matching: find.text(pair)), findsOneWidget);
      }
      expect(find.text('سیب دریا باران'), findsNothing);
      expect(find.byKey(const ValueKey('guest_alias_login_prompt')), findsNothing);

      // 2. Target Input starts empty, left-aligned LTR, with idle Row 1 ("صحت سنجی کد") & Row 2
      final targetField = tester.widget<TextField>(
        find.byKey(const ValueKey('target_peer_input')),
      );
      expect(targetField.controller?.text, isEmpty);
      expect(targetField.textAlign, equals(TextAlign.left));
      expect(find.text('صحت سنجی کد'), findsOneWidget);

      // 3. 5-7 digits MUST NOT prematurely light Tick #1 green (regression test for v2.1 fix)
      await tester.enterText(find.byKey(const ValueKey('target_peer_input')), '21254');
      await tester.pump();
      expect(targetField.controller?.text, equals('21 25 4'));
      expect(ctrl.target.tick1ValidStructure, isFalse);
      expect(find.text('صحت سنجی کد'), findsOneWidget);
      expect(find.text('کد معتبر است'), findsNothing);

      // 4. Invalid 10-digit checksum shows red "کد صحیح نمیباشد" and enforces 10-digit cap
      final badId = '${peerId.substring(0, 9)}${(int.parse(peerId[9]) + 1) % 10}';
      await tester.enterText(find.byKey(const ValueKey('target_peer_input')), '${badId}999');
      await tester.pump();
      expect(targetField.controller?.text, equals(formatGroupedNumericId(badId)));
      expect(ctrl.target.tick1ValidStructure, isFalse);
      expect(find.text('کد صحیح نمیباشد'), findsOneWidget);

      // 4b. Random Damm-valid code NOT allocated on server MUST NOT turn green (v2.2 regression fix)
      await tester.enterText(find.byKey(const ValueKey('target_peer_input')), unallocatedRandomId);
      await tester.pump();
      expect(ctrl.target.tick1ValidStructure, isFalse);
      expect(ctrl.target.tick1CheckingServer, isTrue);
      expect(ctrl.target.canConnect, isFalse);
      expect(find.text('کد معتبر است'), findsNothing);

      await tester.pump(const Duration(milliseconds: 350));
      expect(ctrl.target.tick1ValidStructure, isFalse);
      expect(ctrl.target.tick1ServerRejected, isTrue);
      expect(ctrl.target.canConnect, isFalse);
      expect(find.text('کد صحیح نمیباشد'), findsOneWidget);
      expect(find.text('کاربر مقصد آفلاین است'), findsNothing);

      // 5. Server-allocated online 10-digit ID stays checking first, then turns green + online
      await tester.enterText(find.byKey(const ValueKey('target_peer_input')), peerId);
      await tester.pump();
      expect(targetField.controller?.text, equals(formatGroupedNumericId(peerId)));
      expect(ctrl.target.tick1ValidStructure, isFalse);
      expect(ctrl.target.tick1CheckingServer, isTrue);

      await tester.pump(const Duration(milliseconds: 350));
      expect(ctrl.target.tick1ValidStructure, isTrue);
      expect(ctrl.target.tick2Online, isTrue);
      expect(find.text('کد معتبر است'), findsOneWidget);
      expect(find.text('کاربر مقصد آنلاین است'), findsOneWidget);

      // 6. Server-allocated offline 10-digit peer turns green + shows "کاربر مقصد آفلاین است"
      await tester.enterText(find.byKey(const ValueKey('target_peer_input')), offlinePeer);
      await tester.pump(const Duration(milliseconds: 350));
      expect(ctrl.target.tick1ValidStructure, isTrue);
      expect(ctrl.target.tick2Online, isFalse);
      expect(find.text('کد معتبر است'), findsOneWidget);
      expect(find.text('کاربر مقصد آفلاین است'), findsOneWidget);

      // Re-enter online peer and verify Connect button connects to clean 10-digit numeric ID
      await tester.enterText(find.byKey(const ValueKey('target_peer_input')), peerId);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.byKey(const ValueKey('target_connect_btn')));
      await tester.pump();
      expect(connectedId, peerId);

      // 7. Signing in keeps 3-word phrase hidden while suspended in v2.1
      ctrl.setAuthenticatedUser(
        token: 'tok-123',
        name: 'برزین',
        email: 'barzin@example.com',
      );
      await tester.pumpAndSettle();
      expect(find.text('سیب - دریا - باران'), findsNothing);
      expect(find.byKey(const ValueKey('copy_my_alias_btn')), findsNothing);
    },
  );

  testWidgets(
    'InjaMainWindow enforces Privacy-by-Default, Mic confirmation, Webcam hardware detection, and auto-reset',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1100, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final ctrl = InjaAppController(
        myNumericId: valid10DigitId('253270964'),
        hasCameraHardware: false,
      );
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(body: InjaMainWindow(controller: ctrl)),
        ),
      );

      // Defaults: Speaker OFF, Mic OFF, Webcam OFF, Clipboard ON
      expect(ctrl.speakerEnabled, isFalse);
      expect(ctrl.micEnabled, isFalse);
      expect(ctrl.webcamEnabled, isFalse);
      expect(ctrl.clipboardEnabled, isTrue);

      // Clicking Webcam when no camera hardware exists displays localized warning and stays OFF
      await tester.tap(find.byKey(const ValueKey('privacy_webcam_btn')));
      await tester.pumpAndSettle();
      expect(find.text('دوربینی روی این سیستم شناسایی نشد'), findsOneWidget);
      expect(ctrl.webcamEnabled, isFalse);

      // Clicking Mic opens confirmation dialog; confirming enables Mic
      await tester.tap(find.byKey(const ValueKey('privacy_mic_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('privacy_confirm_mic_yes')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('privacy_confirm_mic_yes')));
      await tester.pumpAndSettle();
      expect(ctrl.micEnabled, isTrue);

      // Enabling Speaker + ending remote session auto-resets media controls to OFF
      await tester.tap(find.byKey(const ValueKey('privacy_speaker_btn')));
      await tester.pump();
      expect(ctrl.speakerEnabled, isTrue);

      ctrl.resetMediaPrivacyOnSessionEnd();
      await tester.pump();
      expect(ctrl.speakerEnabled, isFalse);
      expect(ctrl.micEnabled, isFalse);
      expect(ctrl.webcamEnabled, isFalse);
    },
  );

  testWidgets(
    'InjaMainWindow supports 4 window controls, 4 bottom tabs, guest alias masking, desktop shortcuts, Settings, and Updater',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1100, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final myId = valid10DigitId('253270964');
      final otherMyDeviceId = valid10DigitId('349812746');
      final guestPeerId = valid10DigitId('617283945');

      var hidToTray = false;
      var exitedFully = false;
      var restarted = false;
      InjaPeerItem? shortcutPeer;

      final ctrl = InjaAppController(
        myNumericId: myId,
        isLoggedIn: true,
        userName: 'کاربر تست',
        recentPeers: [
          InjaPeerItem(
            numericId: guestPeerId,
            formattedId: formatGroupedNumericId(guestPeerId),
            aliasPhraseFa: 'باید مخفی بماند',
            isGuest: true,
            isOnline: true,
          ),
        ],
        accountDevices: [
          // Current machine — MUST be filtered out of My Devices tab
          InjaPeerItem(
            numericId: myId,
            formattedId: formatGroupedNumericId(myId),
            customName: 'همین کامپیوتر فعلی',
            isOnline: true,
          ),
          // Another account machine — MUST be shown
          InjaPeerItem(
            numericId: otherMyDeviceId,
            formattedId: formatGroupedNumericId(otherMyDeviceId),
            customName: 'لپ‌تاپ دفتر',
            aliasPhraseFa: 'آسمان آبی روشن',
            isOnline: true,
          ),
        ],
        updateInfo: const InjaUpdateInfo(
          displayVersion: '2.3',
          fileVersion: '2.3.0.0',
          downloadUrl: 'https://dl.injadesk.com/windows/inJaDesk%20Installer%20-%20ver%202.3.exe',
          portableDownloadUrl: '',
          sha256: '',
          changelogFa: 'بهبود موتور کیفیت هوشمند',
          changelogEn: 'Improved smart quality engine',
          forceUpdate: false,
        ),
        onHideToTray: () => hidToTray = true,
        onFullExit: () async => exitedFully = true,
        onCleanRestart: () async => restarted = true,
        onCreateDesktopShortcut: (p) async => shortcutPeer = p,
      );
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(body: InjaMainWindow(controller: ctrl)),
        ),
      );

      // 1. Recent tab strictly hides guest's 3-word alias
      expect(find.text('باید مخفی بماند'), findsNothing);
      expect(find.text(formatGroupedNumericId(guestPeerId)), findsWidgets);

      // 2. Starring a peer opens Favorite dialog -> custom name + desktop shortcut checkbox
      await tester.tap(find.byKey(ValueKey('peer_star_$guestPeerId')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(
        find.byKey(const ValueKey('favorite_name_input')),
        'سیستم حسابداری',
      );
      await tester.tap(find.byKey(const ValueKey('favorite_shortcut_checkbox')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const ValueKey('favorite_save_btn')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(shortcutPeer?.numericId, guestPeerId);
      expect(shortcutPeer?.customName, 'سیستم حسابداری');

      // 3. My Devices tab excludes current machine and shows other linked device
      await tester.tap(find.byKey(const ValueKey('bottom_tab_myDevices')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('همین کامپیوتر فعلی'), findsNothing);
      expect(find.text('لپ‌تاپ دفتر'), findsOneWidget);

      // 4. Close-to-Tray hides immediately with zero dialogs
      await tester.tap(find.byKey(const ValueKey('win_ctrl_close_to_tray')));
      await tester.pump();
      expect(hidToTray, isTrue);

      // 5. Full Exit opens confirmation dialog and triggers exit only after confirmation
      await tester.tap(find.byKey(const ValueKey('win_ctrl_full_exit')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(exitedFully, isFalse);
      await tester.tap(find.byKey(const ValueKey('confirm_full_exit_btn')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(exitedFully, isTrue);

      // 6. Clean Restart triggers restart callback
      await tester.tap(find.byKey(const ValueKey('win_ctrl_restart')));
      await tester.pump();
      expect(restarted, isTrue);

      // 7. Footer version badge shows update available and opens Auto-Updater dialog
      await tester.tap(find.byKey(const ValueKey('footer_version_badge')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('بهبود موتور کیفیت هوشمند'), findsOneWidget);
      expect(find.byKey(const ValueKey('updater_auto_install_btn')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('updater_later_btn')));
      await tester.pump(const Duration(milliseconds: 300));

      // 8. In-window Settings opens smoothly in 2-column desktop grid with interactive switches
      await tester.tap(find.byKey(const ValueKey('header_settings_btn')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('تنظیمات اینجادسک'), findsOneWidget);
      final opt1 = tester.getRect(find.text('اجرای خودکار همراه با روشن شدن ویندوز'));
      final opt2 = tester.getRect(find.text('انتقال به سیستم‌تری هنگام بستن پنجره'));
      expect((opt1.center.dy - opt2.center.dy).abs(), lessThan(24.0));
      expect((opt1.center.dx - opt2.center.dx).abs(), greaterThan(200.0));
      expect(ctrl.settings.lockWindowsOnDisconnect, isFalse);
      await tester.tap(find.text('قفل خودکار ویندوز پس از قطع اتصال'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(ctrl.settings.lockWindowsOnDisconnect, isTrue);
      await tester.tap(find.byKey(const ValueKey('settings_back_btn')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('target_peer_input')), findsOneWidget);
    },
  );

  testWidgets(
    'InjaMainWindow keeps top header fixed across FA/EN, switches generating ID cleanly, and labels Clipboard as کلیپ بورد',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(920, 620);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Passing raw localized RustDesk placeholder MUST be sanitized to generating state
      final ctrl = InjaAppController(myNumericId: 'در حال تولید...');
      addTearDown(ctrl.dispose);
      expect(ctrl.isGeneratingId, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(body: InjaMainWindow(controller: ctrl)),
        ),
      );
      await tester.pump();

      // 1. Persian generating text & Clipboard wording
      expect(find.text('در حال تولید شناسه شما . . .'), findsOneWidget);
      expect(find.text('کلیپ بورد'), findsOneWidget);
      expect(find.text('کپی و پیست'), findsNothing);

      // 2. Header stays fixed left-to-right in Persian: Brand -> Login -> ... -> Lang -> Window Controls
      final faLogo = tester.getRect(find.byKey(const ValueKey('brand_logo_link')));
      final faLogin = tester.getRect(find.byKey(const ValueKey('header_login_btn')));
      final faLang = tester.getRect(find.byKey(const ValueKey('header_lang_toggle')));
      final faClose = tester.getRect(find.byKey(const ValueKey('win_ctrl_close_to_tray')));
      expect(faLogo.left, lessThan(faLogin.left));
      expect(faLogin.right, lessThan(faLang.left));
      expect(faLang.right, lessThan(faClose.left));

      // 3. Switching to English translates generating text AND keeps exact header geometry fixed
      await tester.tap(find.byKey(const ValueKey('header_lang_toggle')));
      await tester.pump();

      expect(find.text('Generating your ID . . .'), findsOneWidget);
      expect(find.text('در حال تولید شناسه شما . . .'), findsNothing);
      expect(find.text('Sign In / Register'), findsOneWidget);

      final enLogo = tester.getRect(find.byKey(const ValueKey('brand_logo_link')));
      final enLogin = tester.getRect(find.byKey(const ValueKey('header_login_btn')));
      final enLang = tester.getRect(find.byKey(const ValueKey('header_lang_toggle')));
      final enClose = tester.getRect(find.byKey(const ValueKey('win_ctrl_close_to_tray')));
      expect(enLogo.left, lessThan(enLogin.left));
      expect(enLogin.right, lessThan(enLang.left));
      expect(enLang.right, lessThan(enClose.left));
      expect((enClose.right - faClose.right).abs(), lessThan(2.0));
    },
  );

  testWidgets(
    'v2.0 Quick Share modal (QR + Email + SMS), Timed Password Lock (01..99 auto zero-pad, disabled refresh, auto-expiry), and 3-day update cooldown',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(920, 620);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final myId = valid10DigitId('253270964');
      final ctrl = InjaAppController(
        myNumericId: myId,
        myAliasPhraseFa: 'نوبهار کارناوال باتری',
        myTempPassword: 'GE039 - XD304',
        isLoggedIn: true,
        accessToken: 'test-token',
        updateInfo: const InjaUpdateInfo(
          displayVersion: '2.3',
          fileVersion: '2.3.0.0',
          downloadUrl: 'https://dl.injadesk.com/windows/test.exe',
          portableDownloadUrl: '',
          sha256: '',
          changelogFa: 'تغییرات نسخه جدید',
          changelogEn: 'New version changes',
          forceUpdate: false,
        ),
      );
      addTearDown(ctrl.dispose);

      // 1. 3-day cooldown logic verification
      final t0 = DateTime(2026, 12, 27, 10, 0);
      expect(ctrl.shouldShowUpdatePromptNow(now: t0), isTrue);
      ctrl.markUpdatePromptShown(now: t0);
      expect(ctrl.shouldShowUpdatePromptNow(now: t0.add(const Duration(hours: 71))), isFalse);
      expect(ctrl.shouldShowUpdatePromptNow(now: t0.add(const Duration(days: 3))), isTrue);

      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(body: InjaMainWindow(controller: ctrl)),
        ),
      );
      await tester.pump();

      // 2. Quick Share button opens modal with QR box + Email & SMS options
      await tester.tap(find.byKey(const ValueKey('quick_share_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('quick_share_qr_box')), findsOneWidget);
      expect(find.byKey(const ValueKey('quick_share_email_option')), findsOneWidget);
      expect(find.byKey(const ValueKey('quick_share_sms_option')), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const ValueKey('quick_share_dialog')))).pop();
      await tester.pump(const Duration(milliseconds: 250));

      // 3. Timed Password Lock: enter 5 -> auto pads to 05, apply -> shows unlock instructions & disables refresh
      await tester.tap(find.byKey(const ValueKey('lock_password_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.enterText(find.byKey(const ValueKey('pw_lock_amount_input')), '5');
      await tester.tap(find.byKey(const ValueKey('pw_lock_apply_btn')));
      await tester.pump(const Duration(milliseconds: 250));

      expect(ctrl.isPasswordLocked, isTrue);
      expect(ctrl.passwordLockAmount, 5);
      expect(find.byKey(const ValueKey('pw_lock_confirmation_view')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pw_lock_confirm_ok_btn')));
      await tester.pump(const Duration(milliseconds: 250));

      // Refresh button MUST be disabled and password MUST stay unchanged while locked
      final beforePw = ctrl.myTempPassword;
      ctrl.refreshTempPassword();
      expect(ctrl.myTempPassword, equals(beforePw));
      final refreshBtn = tester.widget<IconButton>(
        find.byKey(const ValueKey('refresh_password_btn')),
      );
      expect(refreshBtn.onPressed, isNull);

      // Expiry auto-unlocks and rotates password to a brand-new random value
      final expired = ctrl.checkPasswordLockExpiry(
        now: DateTime.now().add(const Duration(hours: 6)),
      );
      expect(expired, isTrue);
      expect(ctrl.isPasswordLocked, isFalse);
      expect(ctrl.myTempPassword, isNot(equals(beforePw)));
    },
  );
}

