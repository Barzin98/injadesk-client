import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/uninstaller/inja_uninstaller_page.dart';
import 'package:flutter_hbb/injadesk/version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'InjaUninstallerView enforces >=5s shredder animation, bilingual toggle, and 5s green auto-close',
      (tester) async {
    tester.view.physicalSize = const Size(820, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    bool uninstallCalled = false;
    bool wipePassed = false;
    bool exitCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InjaUninstallerView(
            onPerformUninstall: (lang, wipe) async {
              uninstallCalled = true;
              wipePassed = wipe;
              // Simulate an ultra-fast NVMe system finishing real removal in 50ms
              await Future<void>.delayed(const Duration(milliseconds: 50));
            },
            onClose: () => exitCalled = true,
            onCompleteAndExit: () async => exitCalled = true,
            minAnimationDuration: const Duration(milliseconds: 5200),
            completionDelay: const Duration(seconds: 5),
          ),
        ),
      ),
    );

    // 1. Default Persian RTL confirm screen + version 1.0 corner badge
    expect(find.text('حذف کامل اینجادسک'), findsOneWidget);
    expect(find.text('نسخه $kInjaDeskDisplayVersion'), findsOneWidget);

    // Switch to English LTR and verify bilingual content, then switch back to Persian
    await tester.tap(find.byKey(const ValueKey('uninstaller_lang_en')));
    await tester.pumpAndSettle();
    expect(find.text('Uninstall inJaDesk'), findsOneWidget);
    expect(find.text('Version $kInjaDeskDisplayVersion'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('uninstaller_lang_fa')));
    await tester.pumpAndSettle();
    expect(find.text('حذف کامل اینجادسک'), findsOneWidget);

    // 2. Start deep-clean uninstall
    await tester.tap(find.byKey(const ValueKey('uninstaller_start_btn')));
    await tester.pump();
    expect(uninstallCalled, isTrue);
    expect(wipePassed, isTrue);

    // Even after 2.5 seconds (far longer than the 50ms OS uninstall), animation MUST still be running!
    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.byKey(const ValueKey('uninstaller_shredder_canvas')), findsOneWidget);
    expect(find.text('حذف کامل با موفقیت انجام شد'), findsNothing);

    // Advance past the 5.2s animation floor + 360ms glide -> Green completion screen appears
    await tester.pump(const Duration(milliseconds: 3300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('حذف کامل با موفقیت انجام شد'), findsOneWidget);
    expect(find.byKey(const ValueKey('uninstaller_done_close_btn')), findsOneWidget);
    expect(exitCalled, isFalse);

    // 3. Auto-close countdown must close cleanly after 5 seconds
    await tester.pump(const Duration(seconds: 3));
    expect(exitCalled, isFalse);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(exitCalled, isTrue);
  });

  testWidgets('InjaUninstallerView returns to confirm immediately on UAC cancel',
      (tester) async {
    tester.view.physicalSize = const Size(820, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InjaUninstallerView(
            initialLang: InjaLang.fa,
            onPerformUninstall: (_, __) async {
              throw const InjaUninstallCancelledException();
            },
            onClose: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('uninstaller_start_btn')));
    await tester.pumpAndSettle();

    expect(find.text('حذف کامل اینجادسک'), findsOneWidget);
    expect(find.textContaining('UAC'), findsOneWidget);
  });
}
