import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/session/inja_incoming_dialog.dart';
import 'package:flutter_hbb/injadesk/session/inja_session_models.dart';
import 'package:flutter_hbb/injadesk/session/inja_session_shell.dart';
import 'package:flutter_hbb/injadesk/telemetry/inja_crash_telemetry.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';

void main() {
  testWidgets(
    'InjaSessionShell enforces Guest 1-tab limit with non-disruptive login prompt and Logged-In 3-tab fullscreen breathing frame',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var loginRequested = false;
      var allClosed = false;
      final sc = InjaSessionController(
        onAllSessionsClosed: () => allClosed = true,
      );
      addTearDown(sc.dispose);

      // Guest opens first tab
      expect(
        sc.openTab(peerId: '2532709643', displayTitle: 'دفتر مرکزی', isLoggedIn: false),
        InjaAddTabResult.added,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(
            body: InjaSessionShell(
              sessionController: sc,
              lang: InjaLang.fa,
              isLoggedIn: false,
              onRequestLoginNonDisruptive: () => loginRequested = true,
            ),
          ),
        ),
      );

      // Windowed purple frame + smart tab title visible
      expect(find.byKey(const ValueKey('windowed_purple_frame')), findsOneWidget);
      expect(find.text('دفتر مرکزی'), findsOneWidget);

      // Clicking `+` as guest opens non-disruptive prompt without dropping Tab 1
      await tester.tap(find.byKey(const ValueKey('session_add_tab_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('ریموت هم‌زمان تا ۳ سیستم'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('guest_multitab_login_btn')));
      await tester.pumpAndSettle();
      expect(loginRequested, isTrue);
      expect(sc.tabs.length, 1);

      // Logged-in user can open up to 3 simultaneous tabs (4th blocked)
      expect(
        sc.openTab(peerId: '4819203751', displayTitle: 'سرور حسابداری', isLoggedIn: true),
        InjaAddTabResult.added,
      );
      expect(
        sc.openTab(peerId: '6172839452', displayTitle: 'سیستم پشتیبانی', isLoggedIn: true),
        InjaAddTabResult.added,
      );
      expect(
        sc.openTab(peerId: '9182736455', displayTitle: 'چهارم', isLoggedIn: true),
        InjaAddTabResult.maxLoggedInTabsReached,
      );
      expect(sc.tabs.length, 3);

      // Enter true fullscreen -> 2px breathing purple border + numbered tabs 1, 2, 3 + Close All ×
      await tester.tap(find.byKey(const ValueKey('session_fullscreen_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('fullscreen_breathing_frame')), findsOneWidget);
      expect(find.byKey(const ValueKey('fs_tab_num_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('fs_tab_num_2')), findsOneWidget);
      expect(find.byKey(const ValueKey('fs_tab_num_3')), findsOneWidget);

      // Big Close All button requires confirmation before closing
      await tester.tap(find.byKey(const ValueKey('fs_close_all_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(allClosed, isFalse);
      await tester.tap(find.byKey(const ValueKey('confirm_close_all_sessions_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(allClosed, isTrue);
      expect(sc.hasActiveSessions, isFalse);
    },
  );

  testWidgets(
    'InjaSessionShell supports REC + Pause/Resume, Support Chat repeating chime + bubble, and Privacy Mode / Lock Input',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var chimes = 0;
      bool? lastRec;
      bool? lastPaused;
      bool? privacyEnabled;

      final sc = InjaSessionController(
        chatChimeInterval: const Duration(milliseconds: 80),
        onChatChime: () => chimes++,
      );
      addTearDown(sc.dispose);
      sc.openTab(peerId: '2532709643', displayTitle: 'مقصد تست', isLoggedIn: true);

      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(
            body: InjaSessionShell(
              sessionController: sc,
              lang: InjaLang.fa,
              isLoggedIn: true,
              isPortable: true,
              onRecordingChanged: (_, rec, paused) async {
                lastRec = rec;
                lastPaused = paused;
              },
              onPrivacyModeChanged: (_, enabled) async => privacyEnabled = enabled,
            ),
          ),
        ),
      );

      // Portable UAC elevation banner visible
      expect(find.byKey(const ValueKey('portable_uac_elevate_btn')), findsOneWidget);

      // Start REC then Pause
      await tester.tap(find.byKey(const ValueKey('tool_rec_btn')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(lastRec, isTrue);
      expect(lastPaused, isFalse);

      await tester.tap(find.byKey(const ValueKey('tool_rec_pause_btn')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(lastPaused, isTrue);

      // Toggle Privacy Mode
      await tester.tap(find.byKey(const ValueKey('tool_privacy_mode_btn')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(privacyEnabled, isTrue);

      // Incoming chat triggers chime + repeating chime + floating bubble until opened
      sc.receiveChatMessage('سلام، لطفاً فایل فاکتور را باز کنید', senderLabel: 'پشتیبان');
      await tester.pump(const Duration(milliseconds: 200));
      expect(chimes, greaterThanOrEqualTo(2));
      expect(find.byKey(const ValueKey('session_chat_bubble_btn')), findsOneWidget);

      // Opening chat drawer marks messages read and stops repeating chime
      await tester.tap(find.byKey(const ValueKey('session_chat_bubble_btn')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(sc.unreadCount, 0);
      final chimesAfterRead = chimes;
      await tester.pump(const Duration(milliseconds: 220));
      expect(chimes, chimesAfterRead);

      // 5-min Quick Support one-time token format
      final qs = sc.generateQuickSupportToken();
      expect(qs.startsWith('QS-'), isTrue);
      expect(qs.length, 9);
    },
  );

  testWidgets('InjaIncomingConnectionDialog shows green Your Device badge and View-Only option',
      (WidgetTester tester) async {
    InjaIncomingDecision? decision;

    await tester.pumpWidget(
      MaterialApp(
        theme: InjaTheme.build(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                decision = await showDialog<InjaIncomingDecision>(
                  context: ctx,
                  builder: (_) => const InjaIncomingConnectionDialog(
                    lang: InjaLang.fa,
                    callerDisplayName: 'لپ‌تاپ شخصی من',
                    callerFormattedId: '25 32 70 96 43',
                    isOwnAccountDevice: true,
                  ),
                );
              },
              child: const Text('SHOW_INCOMING'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('SHOW_INCOMING'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('incoming_own_device_badge')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('incoming_view_only_switch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('incoming_accept_btn')));
    await tester.pumpAndSettle();

    expect(decision?.accepted, isTrue);
    expect(decision?.viewOnly, isTrue);
  });

  test('InjaCrashTelemetry scrubs secrets/PII and honors opt-out toggle', () async {
    String? sentPayload;
    final mockHttp = MockClient((req) async {
      sentPayload = req.body;
      return http.Response(jsonEncode({'ok': true}), 201);
    });
    final telemetry = InjaCrashTelemetry(
      api: InjaApiService(client: mockHttp),
      enabled: true,
    );

    final ok = await telemetry.captureException(
      error: Exception(
        r'Failed for barzin@example.com token=supersecret123 path=C:\Users\Barzin\Desktop',
      ),
      stackTrace: StackTrace.current,
    );
    expect(ok, isTrue);
    expect(sentPayload, isNotNull);
    expect(sentPayload!.contains('barzin@example.com'), isFalse);
    expect(sentPayload!.contains('supersecret123'), isFalse);
    expect(sentPayload!.contains(r'C:\Users\Barzin'), isFalse);
    expect(sentPayload!.contains('[REDACTED_EMAIL]'), isTrue);

    // When disabled in Advanced Settings, nothing is transmitted
    sentPayload = null;
    telemetry.enabled = false;
    final blocked = await telemetry.captureException(
      error: Exception('should not send'),
      stackTrace: StackTrace.current,
    );
    expect(blocked, isFalse);
    expect(sentPayload, isNull);
  });
}
