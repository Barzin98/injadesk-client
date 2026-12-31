import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/injadesk/mobile/inja_mobile_shell.dart';
import 'package:flutter_hbb/injadesk/services/inja_api_service.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';

void main() {
  testWidgets(
    'InjaMobileShell reuses unified controller for Dual Checkmarks, My Device ID, FA/EN, and Settings',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final myId = '253270964${computeDammCheckDigit('253270964')}';
      final peerId = '481920375${computeDammCheckDigit('481920375')}';
      final unallocatedId = '545454544${computeDammCheckDigit('545454544')}';
      String? connectedId;

      final ctrl = InjaAppController(
        myNumericId: myId,
        myAliasPhraseFa: 'سیب دریا باران',
        isLoggedIn: true,
        resolveTargetOverride: (query) async {
          final norm = normalizeNumericId(query);
          if (norm == peerId) {
            return InjaResolvedTarget(
              valid: true,
              numericId: peerId,
              formattedId: formatGroupedNumericId(peerId),
              isOnline: true,
              isGuest: false,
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
          home: InjaMobileShell(controller: ctrl),
        ),
      );

      // Unallocated Damm-valid code must stay rejected on mobile too
      await tester.enterText(find.byKey(const ValueKey('mobile_target_input')), unallocatedId);
      await tester.pump(const Duration(milliseconds: 350));
      expect(ctrl.target.tick1ValidStructure, isFalse);
      expect(ctrl.target.tick1ServerRejected, isTrue);
      expect(ctrl.target.canConnect, isFalse);

      // Tab 0: Connect with server-allocated 10-digit Damm ID
      await tester.enterText(find.byKey(const ValueKey('mobile_target_input')), peerId);
      await tester.pump(const Duration(milliseconds: 350));
      expect(ctrl.target.tick1ValidStructure, isTrue);
      expect(ctrl.target.tick2Online, isTrue);

      await tester.tap(find.byKey(const ValueKey('mobile_connect_btn')));
      await tester.pump();
      expect(connectedId, peerId);

      // Tab 1: My Device displays 2-digit grouped ID and hides suspended 3-word alias
      await tester.tap(find.byKey(const ValueKey('mobile_nav_share')));
      await tester.pumpAndSettle();
      expect(find.text(formatGroupedNumericId(myId)), findsOneWidget);
      expect(find.text('سیب - دریا - باران'), findsNothing);

      // Tab 3: Unified Settings renders cleanly on phone viewport
      await tester.tap(find.byKey(const ValueKey('mobile_nav_settings')));
      await tester.pumpAndSettle();
      expect(find.text('تنظیمات اینجادسک'), findsOneWidget);
    },
  );
}
