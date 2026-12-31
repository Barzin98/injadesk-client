import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:flutter_hbb/injadesk/version.dart';

void main() {
  group('InjaDesk Damm 10-digit ID & Smart Caret', () {
    test('detects 100% of single-digit and adjacent transposition errors', () {
      const prefix = '253270964';
      final check = computeDammCheckDigit(prefix);
      expect(check, isNotNull);
      final valid = '$prefix$check';
      expect(validate10DigitId(valid), isTrue);
      expect(isTickOneGreen(valid), isTrue);

      for (var i = 0; i < 10; i++) {
        for (var d = 0; d <= 9; d++) {
          final digit = '$d';
          if (valid[i] == digit) continue;
          final mutated = valid.substring(0, i) + digit + valid.substring(i + 1);
          expect(validate10DigitId(mutated), isFalse, reason: 'missed $mutated');
        }
      }

      for (var i = 0; i < 9; i++) {
        if (valid[i] == valid[i + 1]) continue;
        final swapped = valid.substring(0, i) +
            valid[i + 1] +
            valid[i] +
            valid.substring(i + 2);
        expect(validate10DigitId(swapped), isFalse, reason: 'swap missed $swapped');
      }
    });

    test('formats IDs in 2-digit groups and normalizes Persian digits', () {
      final check = computeDammCheckDigit('253270964')!;
      final valid = '253270964$check';
      final grouped = formatGroupedNumericId(valid);
      expect(grouped, equals('25 32 70 96 4$check'));
      expect(validate10DigitId('۲۵ ۳۲ ۷۰ ۹۶ ۴$check'), isTrue);
    });

    test('suspends 3-word phrases & 5-7 digit vanity IDs by default (v2.1) while keeping re-enable path intact', () {
      // Suspended defaults (v2.1): 5-7 digits MUST NOT trigger green tick; phrases rejected
      expect(isTickOneGreen('21254'), isFalse);
      expect(isTickOneGreen('123456'), isFalse);
      expect(isTickOneGreen('1234567'), isFalse);
      expect(
        classifyTargetInput('21254'),
        equals(TargetInputKind.numericIncomplete),
      );
      expect(
        classifyTargetInput('کتاب درخت ماشین'),
        equals(TargetInputKind.numericInvalid),
      );
      expect(isTickOneGreen('نوبهار-کارناوال-باتری'), isFalse);

      // Re-enabled mode (SUSPENDED_PHRASE_ALIAS): all phrase & vanity classification preserved
      expect(
        classifyTargetInput('کتاب درخت ماشین', allowPhraseAlias: true),
        equals(TargetInputKind.persianAliasCandidate),
      );
      expect(
        classifyTargetInput('نوبهار - کارناوال - باتری', allowPhraseAlias: true),
        equals(TargetInputKind.persianAliasCandidate),
      );
      expect(
        isTickOneGreen('نوبهار-کارناوال-باتری', allowPhraseAlias: true),
        isTrue,
      );
      expect(
        classifyTargetInput('کتاب درخت', allowPhraseAlias: true),
        equals(TargetInputKind.persianAliasIncomplete),
      );
      expect(isTickOneGreen('12345', allowShortVanity: true), isTrue);
      expect(
        classifyTargetInput('12345', allowShortVanity: true),
        equals(TargetInputKind.numericValidVanity),
      );

      expect(
        formatAliasPhraseForDisplay('نوبهار کارناوال باتری', isVanityPaid: false),
        equals('نوبهار - کارناوال - باتری'),
      );
      expect(
        formatAliasPhraseForDisplay('آسمان آبی روشن', isVanityPaid: true),
        equals('آسمان آبی روشن'),
      );
      expect(compareSemanticVersions('2.1', '2.0.0.0'), greaterThan(0));
      expect(compareSemanticVersions('2.0', '2.1'), lessThan(0));
      expect(compareSemanticVersions('2.1', '2.1.0.0'), equals(0));

      // QR omits alias while suspended
      final qr = buildQuickShareQrPayload(
        numericId: '25 32 70 96 43',
        aliasPhraseFa: 'نوبهار - کارناوال - باتری',
        password: 'GE039 - XD304',
      );
      expect(qr, startsWith('injadesk://connect?'));
      expect(qr, contains('id=2532709643'));
      expect(qr, isNot(contains('alias=')));
    });

    test('InjaTenDigitIdFormatter enforces 10-digit cap, Persian digit normalization, and 2-digit auto spacing', () {
      const formatter = InjaTenDigitIdFormatter();
      TextEditingValue apply(String input) => formatter.formatEditUpdate(
            TextEditingValue.empty,
            TextEditingValue(
              text: input,
              selection: TextSelection.collapsed(offset: input.length),
            ),
          );

      expect(apply('3612487570').text, equals('36 12 48 75 70'));
      expect(apply('۳۶۱۲۴۸۷۵۷۰۹۹۹').text, equals('36 12 48 75 70'));
      expect(apply('ab36cd12!').text, equals('36 12'));
      expect(apply('361').text, equals('36 1'));
      expect(apply('361').selection.baseOffset, equals(4));
      expect(apply('36124875701234').text.length, equals(14));
    });

    test('detects Smart RTL/LTR caret direction accurately', () {
      expect(
        detectSmartInputDirection('کتاب درخت', defaultIsRtl: false),
        equals(TextDirection.rtl),
      );
      expect(
        detectSmartInputDirection('25 32', defaultIsRtl: true),
        equals(TextDirection.ltr),
      );
      expect(
        detectSmartInputDirection('', defaultIsRtl: true),
        equals(TextDirection.rtl),
      );
    });
  });

  group('InjaDesk Theme, Version & Bilingual Strings', () {
    test('builds light and dark themes with Vazirmatn and independent version', () {
      final light = InjaTheme.build(Brightness.light);
      final dark = InjaTheme.build(Brightness.dark);
      expect(light.brightness, equals(Brightness.light));
      expect(dark.brightness, equals(Brightness.dark));
      expect(light.colorScheme.primary, equals(InjaPalette.light.violet));
      expect(dark.colorScheme.secondary, equals(InjaPalette.dark.cyan));
      expect(kInjaDeskDisplayVersion, equals('2.2'));
      expect(kInjaDeskBinaryVersion, equals('2.2.0.0'));
      expect(InjaTheme.fontFamilyHeadingFa, equals('Estedad'));
      expect(InjaTheme.fontFamilyCode, equals('JetBrainsMono'));
    });

    test('has full FA and EN translations with correct directions', () {
      const fa = InjaStrings(InjaLang.fa);
      const en = InjaStrings(InjaLang.en);
      expect(fa.isRtl, isTrue);
      expect(en.isRtl, isFalse);
      expect(fa.t('app_name'), equals('اینجادسک'));
      expect(en.t('app_name'), equals('inJaDesk'));
      expect(fa.t('tray_full_exit'), equals('خروج کامل'));
      expect(en.t('tray_full_exit'), equals('Full Exit & Stop'));
      expect(fa.t('installer_update_btn'), equals('آپدیت به ورژن جدید'));
      expect(en.t('installer_update_btn'), equals('Update to New Version'));
    });
  });
}
