import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/installer/inja_installer_page.dart';
import 'package:flutter_hbb/injadesk/installer/inja_legal_texts.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';

void main() {
  testWidgets(
      'InjaInstallerView defaults to Persian RTL with bottom-right version, elevated install path, and flips cleanly to English LTR bottom-left version',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(680, 670);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: InjaTheme.build(Brightness.light),
        home: Scaffold(
          body: InjaInstallerView(
            onPerformInstall: (_, __) async {},
            onClose: () {},
          ),
        ),
      ),
    );

    const fa = InjaStrings(InjaLang.fa);
    const en = InjaStrings(InjaLang.en);

    // Defaults to Persian RTL
    expect(find.text('اینجادسک'), findsOneWidget);
    expect(find.text('مسیر نصب پیش فرض برنامه :'), findsOneWidget);
    expect(find.text(r'C:\Program Files\inJaDesk'), findsOneWidget);
    expect(find.text(fa.t('installer_install_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('installer_accept_note')), findsOneWidget);

    final dirWidgetFa = tester.widget<Directionality>(
      find.descendant(
        of: find.byType(InjaInstallerView),
        matching: find.byType(Directionality),
      ).first,
    );
    expect(dirWidgetFa.textDirection, TextDirection.rtl);

    // Version badge must sit on the RIGHT side in Persian (RTL)
    final verRectFa =
        tester.getRect(find.byKey(const ValueKey('installer_version_text')));
    expect(verRectFa.center.dx, greaterThan(340));

    // Switch to English via UK flag button
    await tester.tap(find.byKey(const ValueKey('installer_lang_en')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('installer_brand_title_en')), findsOneWidget);
    expect(find.text('inJaDesk', findRichText: true), findsOneWidget);
    expect(find.text('Default installation path:'), findsOneWidget);
    expect(find.text(en.t('installer_install_btn')), findsOneWidget);
    final dirWidgetEn = tester.widget<Directionality>(
      find.descendant(
        of: find.byType(InjaInstallerView),
        matching: find.byType(Directionality),
      ).first,
    );
    expect(dirWidgetEn.textDirection, TextDirection.ltr);

    // Version badge must sit on the LEFT side in English (LTR)
    final verRectEn =
        tester.getRect(find.byKey(const ValueKey('installer_version_text')));
    expect(verRectEn.center.dx, lessThan(340));
  });

  testWidgets('InjaInstallerView opens expanded ~3x offline legal modal in both FA and EN with updated confirm button',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(680, 670);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    // Verify expanded ~3x legal text content in both languages
    expect(InjaLegalTexts.fullText(InjaLang.fa).length, greaterThan(3500));
    expect(InjaLegalTexts.fullText(InjaLang.en).length, greaterThan(3000));
    expect(InjaLegalTexts.fullText(InjaLang.fa), contains(r'C:\Program Files\inJaDesk'));
    expect(InjaLegalTexts.fullText(InjaLang.en), contains(r'C:\Program Files\inJaDesk'));

    await tester.pumpWidget(
      MaterialApp(
        theme: InjaTheme.build(Brightness.light),
        home: Scaffold(
          body: InjaInstallerView(
            onPerformInstall: (_, __) async {},
            onClose: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('installer_legal_btn')));
    await tester.pumpAndSettle();
    expect(find.text(InjaLegalTexts.title(InjaLang.fa)), findsOneWidget);
    expect(find.textContaining('حریم خصوصی پیش‌فرض'), findsWidgets);
    expect(find.text('مطالعه کردم ؛ موافقم'), findsOneWidget);

    // Close dialog via updated agreement button
    await tester.tap(find.text('مطالعه کردم ؛ موافقم'));
    await tester.pumpAndSettle();

    // Switch to English & open legal dialog
    await tester.tap(find.byKey(const ValueKey('installer_lang_en')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('installer_legal_btn')));
    await tester.pumpAndSettle();
    expect(find.text(InjaLegalTexts.title(InjaLang.en)), findsOneWidget);
    expect(find.textContaining('Privacy by Default'), findsWidgets);
    expect(find.text('I Have Read & Agree'), findsOneWidget);
  });

  testWidgets(
      'InjaInstallerView shows animated progress, 10s completion countdown button, and launches cleanly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(680, 670);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const fa = InjaStrings(InjaLang.fa);
    final completer = Completer<void>();
    InjaLang? capturedLang;
    String? capturedPath;
    String? launchedPath;

    await tester.pumpWidget(
      MaterialApp(
        theme: InjaTheme.build(Brightness.light),
        home: Scaffold(
          body: InjaInstallerView(
            completionDelay: const Duration(seconds: 10),
            onPerformInstall: (lang, path) {
              capturedLang = lang;
              capturedPath = path;
              return completer.future;
            },
            onCompleteAndLaunch: (path) async {
              launchedPath = path;
            },
            onClose: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('installer_start_btn')));
    await tester.pump();
    expect(find.text(fa.t('installer_installing_title')), findsOneWidget);
    expect(capturedLang, InjaLang.fa);
    expect(capturedPath, r'C:\Program Files\inJaDesk');

    // Advance progress animation ticks while installation runs
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(fa.t('installer_installing_title')), findsOneWidget);

    completer.complete();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 350));

    // Completion screen shows 10-second live countdown button
    expect(find.text(fa.t('installer_done_title')), findsOneWidget);
    expect(find.text('بستن و اجرای برنامه (۱۰)'), findsOneWidget);
    expect(find.byKey(const ValueKey('installer_auto_close_hint')), findsOneWidget);

    // After 2 seconds, countdown decrements from 10 -> 8
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('بستن و اجرای برنامه (۸)'), findsOneWidget);
    expect(launchedPath, isNull);

    // After remaining 8 seconds, auto-closes and launches installed app
    await tester.pump(const Duration(seconds: 8));
    expect(launchedPath, r'C:\Program Files\inJaDesk');
  });

  testWidgets('InjaInstallerView handles UAC cancellation without faking completion',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(680, 670);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: InjaTheme.build(Brightness.light),
        home: Scaffold(
          body: InjaInstallerView(
            onPerformInstall: (_, __) async {
              throw const InjaInstallCancelledException();
            },
            onClose: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('installer_start_btn')));
    await tester.pumpAndSettle();

    // Must return to ready screen with notice, never completed screen
    expect(find.byKey(const ValueKey('installer_start_btn')), findsOneWidget);
    expect(find.textContaining('UAC'), findsOneWidget);
  });
}
