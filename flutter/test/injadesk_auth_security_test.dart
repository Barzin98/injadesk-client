import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_hbb/injadesk/auth/inja_dpapi_vault.dart';
import 'package:flutter_hbb/injadesk/auth/inja_smart_merge_dialog.dart';
import 'package:flutter_hbb/injadesk/auth/inja_unified_auth_modal.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';

void main() {
  test('InjaPasswordAdvisor enforces 10+ char mixed policy and generates strong passwords', () {
    expect(InjaPasswordAdvisor.isStrongAccountPassword('short1A'), isFalse);
    expect(InjaPasswordAdvisor.isStrongAccountPassword('alllowercase123'), isFalse);
    expect(InjaPasswordAdvisor.isStrongAccountPassword('ALLUPPERCASE123'), isFalse);
    expect(InjaPasswordAdvisor.isStrongAccountPassword('NoDigitsAtAll'), isFalse);
    expect(InjaPasswordAdvisor.isStrongAccountPassword('ValidPass123'), isTrue);

    for (var i = 0; i < 30; i++) {
      final pw = InjaPasswordAdvisor.generateStrongAccountPassword();
      expect(pw.length, greaterThanOrEqualTo(12));
      expect(InjaPasswordAdvisor.isStrongAccountPassword(pw), isTrue);
    }
  });

  test('InjaDpapiVault round-trips encrypted session and wipes cleanly', () async {
    final tmpDir = await Directory.systemTemp.createTemp('injadesk_vault_test_');
    addTearDown(() => tmpDir.delete(recursive: true));
    final vault = InjaDpapiVault(customFilePath: '${tmpDir.path}/session.vault');

    const session = InjaAuthSession(
      accessToken: 'jwt-secret-token-xyz',
      userName: 'برزین بهنام',
      userEmail: 'barzin@example.com',
      aliasPhraseFa: 'سیب دریا باران',
      e2eeVaultEnabled: true,
    );
    await vault.saveSession(session);

    final loaded = await vault.loadSession();
    expect(loaded, isNotNull);
    expect(loaded!.accessToken, 'jwt-secret-token-xyz');
    expect(loaded.userName, 'برزین بهنام');
    expect(loaded.aliasPhraseFa, 'سیب دریا باران');
    expect(loaded.e2eeVaultEnabled, isTrue);

    await vault.wipe();
    expect(await vault.loadSession(), isNull);
  });

  testWidgets(
    'InjaUnifiedAuthModal handles new-user email check -> OTP -> Generate Password -> verify',
    (WidgetTester tester) async {
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/auth/unified/check')) {
          return http.Response(jsonEncode({'exists': false}), 200);
        }
        if (req.url.path.endsWith('/auth/email/otp/request')) {
          return http.Response(jsonEncode({'sent': true}), 200);
        }
        if (req.url.path.endsWith('/auth/email/otp/verify')) {
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'access_token': 'new-user-jwt',
              'alias_phrase_fa': 'سپهر نسیم بهار',
              'user': {'full_name': 'کاربر جدید', 'email': 'new@injadesk.com'},
            })),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final api = InjaApiService(client: mockHttp);
      InjaAuthSession? authenticated;

      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  showDialog<void>(
                    context: ctx,
                    builder: (_) => InjaUnifiedAuthModal(
                      api: api,
                      lang: InjaLang.fa,
                      onAuthenticated: (s) async => authenticated = s,
                    ),
                  );
                },
                child: const Text('OPEN_AUTH'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN_AUTH'));
      await tester.pumpAndSettle();

      // Choose Email path
      await tester.tap(find.byKey(const ValueKey('auth_email_choose_btn')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('auth_email_input')),
        'new@injadesk.com',
      );
      await tester.tap(find.byKey(const ValueKey('auth_email_continue_btn')));
      await tester.pumpAndSettle();

      // Should now be on OTP + 10-char password registration step
      expect(find.byKey(const ValueKey('auth_otp_input')), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('auth_otp_input')), '654321');
      await tester.enterText(find.byKey(const ValueKey('auth_fullname_input')), 'کاربر جدید');

      // Use "Generate Suggested Password" button
      await tester.tap(find.byKey(const ValueKey('auth_generate_password_btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('auth_register_submit_btn')));
      await tester.pumpAndSettle();

      expect(authenticated, isNotNull);
      expect(authenticated!.accessToken, 'new-user-jwt');
      expect(authenticated!.aliasPhraseFa, 'سپهر نسیم بهار');
    },
  );

  testWidgets(
    'InjaSmartMergeDialog captures Merge + Zero-Knowledge E2EE Vault choice and controller executes Remote Factory Reset',
    (WidgetTester tester) async {
      InjaSmartMergeResult? result;

      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () async {
                  result = await showDialog<InjaSmartMergeResult>(
                    context: ctx,
                    builder: (_) => const InjaSmartMergeDialog(
                      lang: InjaLang.fa,
                      localPeerCount: 4,
                    ),
                  );
                },
                child: const Text('OPEN_MERGE'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN_MERGE'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('smart_merge_e2ee_checkbox')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('smart_merge_vault_pass_input')),
        'MyZeroKnowledgeKey99!',
      );
      await tester.tap(find.byKey(const ValueKey('smart_merge_confirm_btn')));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.choice, InjaSmartMergeChoice.mergeLocalWithCloud);
      expect(result!.enableE2eeVault, isTrue);
      expect(result!.vaultPassphrase, 'MyZeroKnowledgeKey99!');

      // Verify Remote Factory Reset wipes auth, alias, favorites, rotates password & replaces 10-digit ID
      final oldId = '253270964${computeDammCheckDigit('253270964')}';
      final newId = '719283645${computeDammCheckDigit('719283645')}';
      final ctrl = InjaAppController(
        myNumericId: oldId,
        myAliasPhraseFa: 'سیب دریا باران',
        isLoggedIn: true,
        accessToken: 'tok-abc',
        userName: 'برزین',
      );
      final oldPw = ctrl.myTempPassword;

      ctrl.performRemoteFactoryReset(newNumericId: newId);
      expect(ctrl.isLoggedIn, isFalse);
      expect(ctrl.accessToken, isNull);
      expect(ctrl.myVisibleAliasPhrase, isNull);
      expect(ctrl.myNumericId, newId);
      expect(ctrl.myTempPassword, isNot(oldPw));
      ctrl.dispose();
    },
  );

  testWidgets(
    'InjaUnifiedAuthModal supports 3rd option Mobile Number SMS OTP and allocateIdentity uses device_uuid contract',
    (WidgetTester tester) async {
      Map<String, dynamic>? allocatedPayload;
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/identity/allocate')) {
          allocatedPayload = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'numeric_id': '2532709641',
              'formatted_id': '25 32 70 96 41',
              'alias_locked': true,
              'is_ephemeral_portable': false,
            })),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path.endsWith('/auth/otp/request')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['phone'], '09123456789');
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'phone': '09123456789',
              'expires_in_sec': 120,
              'message_fa': 'کد تایید به شماره موبایل شما ارسال شد.',
            })),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path.endsWith('/auth/otp/verify')) {
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'access_token': 'phone-jwt-999',
              'user': {'full_name': 'کاربر موبایل', 'phone': '09123456789'},
            })),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final api = InjaApiService(client: mockHttp);

      // Verify Go API contract keys for /api/v1/identity/allocate
      final alloc = await api.allocateIdentity(
        deviceFingerprint: 'win-uuid-1234',
        isEphemeralPortable: false,
      );
      expect(allocatedPayload?['device_uuid'], 'win-uuid-1234');
      expect(allocatedPayload?['is_portable'], false);
      expect(alloc?.numericId, '2532709641');

      InjaAuthSession? authenticated;
      await tester.pumpWidget(
        MaterialApp(
          theme: InjaTheme.build(Brightness.light),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  showDialog<void>(
                    context: ctx,
                    builder: (_) => InjaUnifiedAuthModal(
                      api: api,
                      lang: InjaLang.fa,
                      deviceUuid: 'win-uuid-1234',
                      onAuthenticated: (s) async => authenticated = s,
                    ),
                  );
                },
                child: const Text('OPEN_PHONE_AUTH'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN_PHONE_AUTH'));
      await tester.pumpAndSettle();

      expect(find.text('ورود با شماره همراه'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('auth_phone_choose_btn')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('auth_phone_input')),
        '۰۹۱۲۳۴۵۶۷۸۹',
      );
      await tester.tap(find.byKey(const ValueKey('auth_phone_continue_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('auth_phone_otp_input')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('auth_phone_otp_input')),
        '۱۲۳۴۵۶',
      );
      await tester.tap(find.byKey(const ValueKey('auth_phone_verify_btn')));
      await tester.pumpAndSettle();

      expect(authenticated, isNotNull);
      expect(authenticated!.accessToken, 'phone-jwt-999');
      expect(authenticated!.userName, 'کاربر موبایل');
    },
  );
}
