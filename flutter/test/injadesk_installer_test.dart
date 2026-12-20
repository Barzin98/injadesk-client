import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/installer/inja_installer_page.dart';
import 'package:flutter_hbb/injadesk/installer/inja_legal_texts.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';

void main() {
  testWidgets('InjaInstallerView defaults to Persian RTL and switches to English LTR',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 720);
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
    expect(find.text(fa.t('installer_install_btn')), findsOneWidget);
    final dirWidgetFa = tester.widget<Directionality>(
      find.descendant(
        of: find.byType(InjaInstallerView),
        matching: find.byType(Directionality),
      ).first,
    );
    expect(dirWidgetFa.textDirection, TextDirection.rtl);

    // Switch to English via UK flag button
    await tester.tap(find.byKey(const ValueKey('installer_lang_en')));
    await tester.pumpAndSettle();

    expect(find.text('inJaDesk'), findsOneWidget);
    expect(find.text(en.t('installer_install_btn')), findsOneWidget);
    final dirWidgetEn = tester.widget<Directionality>(
      find.descendant(
        of: find.byType(InjaInstallerView),
        matching: find.byType(Directionality),
      ).first,
    );
    expect(dirWidgetEn.textDirection, TextDirection.ltr);
  });

  testWidgets('InjaInstallerView opens offline legal modal in both FA and EN',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 720);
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

    await tester.tap(find.byKey(const ValueKey('installer_legal_btn')));
    await tester.pumpAndSettle();
    expect(find.text(InjaLegalTexts.title(InjaLang.fa)), findsOneWidget);
    expect(find.textContaining('حریم خصوصی پیش‌فرض'), findsWidgets);

    // Close dialog
    await tester.tap(find.text('مطالعه کردم و بستم'));
    await tester.pumpAndSettle();

    // Switch to English & open legal dialog
    await tester.tap(find.byKey(const ValueKey('installer_lang_en')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('installer_legal_btn')));
    await tester.pumpAndSettle();
    expect(find.text(InjaLegalTexts.title(InjaLang.en)), findsOneWidget);
    expect(find.textContaining('Privacy by Default'), findsWidgets);
  });

  testWidgets('InjaInstallerView installs to fixed path, shows completion, and auto-closes',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const fa = InjaStrings(InjaLang.fa);
    final completer = Completer<void>();
    InjaLang? capturedLang;
    String? capturedPath;
    var closed = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: InjaTheme.build(Brightness.light),
        home: Scaffold(
          body: InjaInstallerView(
            completionDelay: const Duration(milliseconds: 250),
            onPerformInstall: (lang, path) {
              capturedLang = lang;
              capturedPath = path;
              return completer.future;
            },
            onClose: () => closed = true,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('installer_start_btn')));
    await tester.pump();
    expect(find.text(fa.t('installer_installing_title')), findsOneWidget);
    expect(capturedLang, InjaLang.fa);
    expect(capturedPath, r'C:\Program Files\inJaDesk');

    completer.complete();
    await tester.pumpAndSettle();
    expect(find.text(fa.t('installer_done_title')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    expect(closed, isTrue);
  });
}
