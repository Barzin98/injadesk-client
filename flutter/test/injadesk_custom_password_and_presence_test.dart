import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/settings/inja_settings_view.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:flutter_hbb/injadesk/widgets/inja_custom_password_dialog.dart';

void main() {
  String valid10DigitId(String nineDigits) {
    final c = computeDammCheckDigit(nineDigits);
    return '$nineDigits$c';
  }

  test('InjaCustomPasswordCheck enforces 10+ chars, letter (any case), digit, and symbol', () {
    expect(InjaCustomPasswordCheck.evaluate('alireza@9090').isValid, isTrue);
    expect(InjaCustomPasswordCheck.evaluate('ALIREZA#2026').isValid, isTrue);
    expect(InjaCustomPasswordCheck.evaluate('inJaDesk_2026').isValid, isTrue);

    expect(InjaCustomPasswordCheck.evaluate('ali@9090').minLength, isFalse);
    expect(InjaCustomPasswordCheck.evaluate('ali@9090').isValid, isFalse);

    expect(InjaCustomPasswordCheck.evaluate('alireza9090').hasSymbol, isFalse);
    expect(InjaCustomPasswordCheck.evaluate('alireza9090').isValid, isFalse);

    expect(InjaCustomPasswordCheck.evaluate('alireza@home').hasDigit, isFalse);
    expect(InjaCustomPasswordCheck.evaluate('alireza@home').isValid, isFalse);

    expect(InjaCustomPasswordCheck.evaluate('123456@7890').hasLetter, isFalse);
    expect(InjaCustomPasswordCheck.evaluate('123456@7890').isValid, isFalse);
  });

  testWidgets(
    'InjaSettingsView prompts login for guests and shows visible-by-default custom password fields with eye toggles for logged-in users',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1000, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // 1. Guest flow -> prompts login/register or cancel
      var loginOpened = false;
      final guestCtrl = InjaAppController(
        myNumericId: valid10DigitId('253270964'),
        isLoggedIn: false,
        isPortable: false,
      );
      addTearDown(guestCtrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(
            body: InjaSettingsView(
              controller: guestCtrl,
              onBack: () {},
              onOpenLoginModal: () => loginOpened = true,
            ),
          ),
        ),
      );

      expect(find.text('فعال‌سازی پسورد اختصاصی خودم'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('settings_custom_password_switch')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('custom_pw_login_required_dialog')), findsOneWidget);
      expect(find.byKey(const ValueKey('custom_pw_login_cancel_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('custom_pw_login_go_btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('custom_pw_login_go_btn')));
      await tester.pumpAndSettle();
      expect(loginOpened, isTrue);

      // 2. Registered user flow -> opens dialog with both fields visible by default + working eye toggles
      final authCtrl = InjaAppController(
        myNumericId: valid10DigitId('253270964'),
        isLoggedIn: true,
        isPortable: false,
        accessToken: 'test-token',
        userName: 'Alireza',
        userEmail: 'alireza@example.com',
      );
      addTearDown(authCtrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(
            body: InjaSettingsView(
              controller: authCtrl,
              onBack: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('settings_custom_password_switch')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('custom_pw_dialog')), findsOneWidget);
      expect(find.byKey(const ValueKey('custom_pw_security_notice')), findsOneWidget);

      TextField passField() => tester.widget<TextField>(
            find.byKey(const ValueKey('custom_pw_input_field')),
          );
      TextField confirmField() => tester.widget<TextField>(
            find.byKey(const ValueKey('custom_pw_confirm_field')),
          );

      // Visible by default (obscureText == false)
      expect(passField().obscureText, isFalse);
      expect(confirmField().obscureText, isFalse);

      // Eye buttons toggle hiding independently
      await tester.tap(find.byKey(const ValueKey('custom_pw_input_eye')));
      await tester.pump();
      expect(passField().obscureText, isTrue);
      expect(confirmField().obscureText, isFalse);

      await tester.tap(find.byKey(const ValueKey('custom_pw_confirm_eye')));
      await tester.pump();
      expect(confirmField().obscureText, isTrue);
    },
  );

  test('InjaAppController applies live online/offline presence transitions across target and peers', () async {
    final myId = valid10DigitId('253270964');
    final peerId = valid10DigitId('481920375');

    final ctrl = InjaAppController(
      myNumericId: myId,
      resolveTargetOverride: (query) async => InjaResolvedTarget(
        valid: true,
        numericId: peerId,
        formattedId: formatGroupedNumericId(peerId),
        isOnline: false,
        isGuest: true,
      ),
    );
    addTearDown(ctrl.dispose);

    ctrl.recordConnectedPeer(peerId, customName: 'Office PC');
    ctrl.onTargetInputChanged(peerId);
    await Future<void>.delayed(const Duration(milliseconds: 320));

    expect(ctrl.collectTrackedPeerIds(), contains(peerId));
    expect(ctrl.recentPeers.first.isOnline, isTrue);
    ctrl.applyLiveOnlineStates(onlines: {peerId}, offlines: const {});
    expect(ctrl.target.tick2Online, isTrue);

    var notifications = 0;
    ctrl.addListener(() => notifications++);

    // Peer disconnects -> immediately flips offline (red)
    ctrl.applyLiveOnlineStates(onlines: const {}, offlines: {peerId});
    expect(ctrl.recentPeers.first.isOnline, isFalse);
    expect(ctrl.target.tick2Online, isFalse);
    expect(notifications, equals(1));

    // Duplicate offline report -> zero redundant rebuilds
    ctrl.applyLiveOnlineStates(onlines: const {}, offlines: {peerId});
    expect(notifications, equals(1));

    // Peer reconnects -> immediately flips back online (green)
    ctrl.applyLiveOnlineStates(onlines: {peerId}, offlines: const {});
    expect(ctrl.recentPeers.first.isOnline, isTrue);
    expect(ctrl.target.tick2Online, isTrue);
    expect(notifications, equals(2));
  });
}
