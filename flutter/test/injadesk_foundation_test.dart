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

    test('classifies 3-word Persian aliases (with or without dashes) and vanity 5-7 digit IDs', () {
      expect(
        classifyTargetInput('کتاب درخت ماشین'),
        equals(TargetInputKind.persianAliasCandidate),
      );
      expect(
        classifyTargetInput('نوبهار - کارناوال - باتری'),
        equals(TargetInputKind.persianAliasCandidate),
      );
      expect(isTickOneGreen('نوبهار-کارناوال-باتری'), isTrue);
      expect(
        formatAliasPhraseForDisplay('نوبهار کارناوال باتری', isVanityPaid: false),
        equals('نوبهار - کارناوال - باتری'),
      );
      expect(
        formatAliasPhraseForDisplay('آسمان آبی روشن', isVanityPaid: true),
        equals('آسمان آبی روشن'),
      );
      expect(compareSemanticVersions('2.0', '1.0.0.0'), greaterThan(0));
      expect(compareSemanticVersions('1.0', '2.0'), lessThan(0));
      expect(compareSemanticVersions('2.0', '2.0.0.0'), equals(0));
      final qr = buildQuickShareQrPayload(
        numericId: '25 32 70 96 43',
        aliasPhraseFa: 'نوبهار - کارناوال - باتری',
        password: 'GE039 - XD304',
      );
      expect(qr, startsWith('injadesk://connect?'));
      expect(qr, contains('id=2532709643'));
      expect(
        classifyTargetInput('کتاب درخت'),
        equals(TargetInputKind.persianAliasIncomplete),
      );
      expect(isTickOneGreen('12345'), isTrue);
      expect(
        classifyTargetInput('12345'),
        equals(TargetInputKind.numericValidVanity),
      );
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
      expect(kInjaDeskDisplayVersion, equals('2.0'));
      expect(kInjaDeskBinaryVersion, equals('2.0.0.0'));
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
