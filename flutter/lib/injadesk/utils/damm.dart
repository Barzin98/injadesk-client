/// Client-side Damm 10-digit checksum, Persian/Arabic numeral normalization,
/// 2-digit grouping (`25 32 70 96 43`), target input classifier, and Smart
/// RTL/LTR Caret helper (Spec §4.1 & §4.2).
///
/// Mirrors `src/injadesk/damm.rs` bit-for-bit so Tick #1 (structural validity)
/// lights up green instantaneously without a server round-trip.
library injadesk_damm;

import 'package:flutter/widgets.dart';

const List<List<int>> _dammTable = <List<int>>[
  [0, 3, 1, 7, 5, 9, 8, 6, 4, 2],
  [7, 0, 9, 2, 1, 5, 4, 8, 6, 3],
  [4, 2, 0, 6, 8, 7, 1, 3, 5, 9],
  [1, 7, 5, 0, 9, 8, 3, 4, 2, 6],
  [6, 1, 2, 3, 0, 4, 5, 9, 7, 8],
  [3, 6, 7, 4, 2, 0, 9, 5, 8, 1],
  [5, 8, 6, 9, 7, 2, 0, 1, 3, 4],
  [8, 9, 4, 5, 3, 6, 2, 0, 1, 7],
  [9, 4, 3, 8, 6, 1, 7, 2, 0, 5],
  [2, 5, 8, 1, 4, 3, 6, 7, 9, 0],
];

enum TargetInputKind {
  empty,
  numericIncomplete,
  numericValid10,
  numericValidVanity,
  numericInvalid,
  persianAliasCandidate,
  persianAliasIncomplete,
}

/// Converts Persian (`۰-۹`) and Arabic (`٠-٩`) digits to ASCII `0-9`
/// and strips whitespace, hyphens, and invisible direction marks.
String normalizeNumericId(String input) {
  final buf = StringBuffer();
  for (final code in input.runes) {
    if (code >= 0x30 && code <= 0x39) {
      buf.writeCharCode(code);
    } else if (code >= 0x06F0 && code <= 0x06F9) {
      buf.writeCharCode(0x30 + (code - 0x06F0));
    } else if (code >= 0x0660 && code <= 0x0669) {
      buf.writeCharCode(0x30 + (code - 0x0660));
    } else if (code == 0x20 ||
        code == 0x2D ||
        code == 0x5F ||
        code == 0x200C ||
        code == 0x200E ||
        code == 0x200F) {
      continue;
    } else {
      buf.writeCharCode(code);
    }
  }
  return buf.toString();
}

bool _isAllAsciiDigits(String s) {
  if (s.isEmpty) return false;
  for (final code in s.codeUnits) {
    if (code < 0x30 || code > 0x39) return false;
  }
  return true;
}

/// Returns true only when [raw] normalizes to a pure 5-12 digit numeric peer ID
/// (rejecting localized placeholders such as "Generating ..." or "در حال تولید...").
bool isValidRawNumericId(String raw) {
  final norm = normalizeNumericId(raw);
  return norm.length >= 5 && norm.length <= 12 && _isAllAsciiDigits(norm);
}

/// Computes the Damm check digit for a 9-digit prefix.
String? computeDammCheckDigit(String prefix9) {
  final norm = normalizeNumericId(prefix9);
  if (norm.length != 9 || !_isAllAsciiDigits(norm)) return null;
  var interim = 0;
  for (final code in norm.codeUnits) {
    interim = _dammTable[interim][code - 0x30];
  }
  return String.fromCharCode(0x30 + interim);
}

/// Validates a 10-digit InjaDesk numeric ID locally using the Damm checksum.
bool validate10DigitId(String raw) {
  final norm = normalizeNumericId(raw);
  if (norm.length != 10 || !_isAllAsciiDigits(norm)) return false;
  if (norm.codeUnitAt(0) == 0x30) return false; // Never starts with 0
  var interim = 0;
  for (final code in norm.codeUnits) {
    interim = _dammTable[interim][code - 0x30];
  }
  return interim == 0;
}

/// Formats numeric ID in 2-digit groups separated by single spaces (Spec §4.1):
/// e.g. `"2532709643"` -> `"25 32 70 96 43"`.
String formatGroupedNumericId(String raw) {
  final norm = normalizeNumericId(raw);
  if (norm.isEmpty || !_isAllAsciiDigits(norm)) return raw.trim();
  final buf = StringBuffer();
  for (var i = 0; i < norm.length; i += 2) {
    if (i > 0) buf.write(' ');
    final end = (i + 2 <= norm.length) ? i + 2 : norm.length;
    buf.write(norm.substring(i, end));
  }
  return buf.toString();
}

/// Returns true if the input contains Persian/Arabic letters (for Smart RTL/LTR Caret).
bool containsPersianOrArabicLetters(String input) {
  for (final code in input.runes) {
    final isPersianAlpha = (code >= 0x0621 && code <= 0x064A) ||
        code == 0x067E || // پ
        code == 0x0686 || // چ
        code == 0x0698 || // ژ
        code == 0x06A9 || // ک
        code == 0x06AF || // گ
        code == 0x06CC || // ی
        code == 0x0622; // آ
    if (isPersianAlpha) return true;
  }
  return false;
}

/// Determines target text direction automatically (Spec §4.2 Smart RTL/LTR Caret):
/// - Persian letters -> RTL (caret snaps right)
/// - Digits or Latin -> LTR (caret snaps left)
/// - Empty -> follows active input/keyboard hint (`defaultIsRtl`)
TextDirection detectSmartInputDirection(
  String text, {
  required bool defaultIsRtl,
}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) {
    return defaultIsRtl ? TextDirection.rtl : TextDirection.ltr;
  }
  if (containsPersianOrArabicLetters(trimmed)) {
    return TextDirection.rtl;
  }
  return TextDirection.ltr;
}

/// Classifies the user's target input box value to drive Tick #1 (structural validity).
/// Accepts Persian 3-word phrases both space-separated (`نوبهار کارناوال باتری`) and
/// dash-separated (`نوبهار - کارناوال - باتری`).
TargetInputKind classifyTargetInput(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return TargetInputKind.empty;

  if (containsPersianOrArabicLetters(trimmed)) {
    final words = trimmed
        .split(RegExp(r'[\s\-–—ـ]+'))
        .where((w) => w.isNotEmpty)
        .toList(growable: false);
    if (words.length == 3 && words.every((w) => w.length >= 2)) {
      return TargetInputKind.persianAliasCandidate;
    }
    return TargetInputKind.persianAliasIncomplete;
  }

  final norm = normalizeNumericId(trimmed);
  if (!_isAllAsciiDigits(norm)) return TargetInputKind.numericInvalid;

  if (norm.length == 10) {
    return validate10DigitId(norm)
        ? TargetInputKind.numericValid10
        : TargetInputKind.numericInvalid;
  }
  if (norm.length >= 5 && norm.length <= 7 && norm.codeUnitAt(0) != 0x30) {
    return TargetInputKind.numericValidVanity;
  }
  if (norm.length < 10) {
    return TargetInputKind.numericIncomplete;
  }
  return TargetInputKind.numericInvalid;
}

/// Formats a 3-word Persian phrase for UI display:
/// - Free tier (`isVanityPaid == false`): joins unrelated words with ` - ` (`نوبهار - کارناوال - باتری`)
/// - Paid vanity phrases (`isVanityPaid == true`): keeps clean single spaces.
String formatAliasPhraseForDisplay(String raw, {bool isVanityPaid = false}) {
  final words = raw
      .trim()
      .split(RegExp(r'[\s\-–—ـ]+'))
      .where((w) => w.isNotEmpty)
      .toList(growable: false);
  if (words.isEmpty) return '';
  return isVanityPaid ? words.join(' ') : words.join(' - ');
}

/// Compares dot-separated numeric versions (e.g. `"2.0"` vs `"1.0.0.0"` -> `+1`).
int compareSemanticVersions(String a, String b) {
  List<int> parse(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final base = cleaned.split(RegExp(r'[\-+ ]')).first;
    return base
        .split('.')
        .where((s) => s.isNotEmpty)
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .toList(growable: false);
  }

  final pa = parse(a);
  final pb = parse(b);
  final len = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < len; i++) {
    final va = i < pa.length ? pa[i] : 0;
    final vb = i < pb.length ? pb[i] : 0;
    if (va != vb) return va.compareTo(vb);
  }
  return 0;
}

/// Builds the canonical scannable Quick Share QR URI (`injadesk://connect?...`)
/// encoding the 10-digit numeric ID, optional Persian alias, and temporary password.
String buildQuickShareQrPayload({
  required String numericId,
  String? aliasPhraseFa,
  required String password,
}) {
  final cleanId = normalizeNumericId(numericId);
  final params = <String, String>{
    'id': cleanId,
    if (aliasPhraseFa != null && aliasPhraseFa.trim().isNotEmpty)
      'alias': aliasPhraseFa.trim(),
    if (password.trim().isNotEmpty) 'pw': password.trim(),
  };
  return Uri(scheme: 'injadesk', host: 'connect', queryParameters: params)
      .toString();
}

/// True when Tick #1 (structural check) should light up green.
bool isTickOneGreen(String raw) {
  final kind = classifyTargetInput(raw);
  return kind == TargetInputKind.numericValid10 ||
      kind == TargetInputKind.numericValidVanity ||
      kind == TargetInputKind.persianAliasCandidate;
}

