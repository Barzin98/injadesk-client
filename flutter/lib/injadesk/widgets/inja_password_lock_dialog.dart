import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';

/// Timed Password Lock Modal (v2.0 — ADR-024):
/// - Checkbox to enable/disable locking the temporary password
/// - Numeric amount selector: `01` to `99` (centered, default `01`, `-`/`+` buttons + manual typing,
///   auto zero-padded so typing `5` becomes `05`)
/// - Full time-unit selector: Minute, Hour, Day, Week, Month, Year (`1 minute` up to `99 years`)
/// - Apply button that commits the lock AND displays a clear confirmation message explaining how
///   to unlock later (reopen this dialog and uncheck the lock checkbox).
class InjaPasswordLockDialog extends StatefulWidget {
  final InjaAppController controller;

  const InjaPasswordLockDialog({
    super.key,
    required this.controller,
  });

  @override
  State<InjaPasswordLockDialog> createState() => _InjaPasswordLockDialogState();
}

class _InjaPasswordLockDialogState extends State<InjaPasswordLockDialog> {
  late bool _lockEnabled;
  late int _amount;
  late InjaLockTimeUnit _unit;
  late final TextEditingController _amountCtrl;
  final FocusNode _amountFocus = FocusNode();
  bool _showAppliedConfirmation = false;

  InjaAppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _lockEnabled = c.isPasswordLocked ? true : true;
    // If already locked, show existing checked state so user can easily uncheck to unlock.
    // If not locked yet, default checkbox ON with amount 01 so applying lock is one crisp click!
    _amount = c.passwordLockAmount.clamp(1, 99);
    _unit = c.passwordLockUnit;
    _amountCtrl = TextEditingController(text: _padTwo(_amount));
    _amountFocus.addListener(_onAmountFocusChange);
  }

  @override
  void dispose() {
    _amountFocus.removeListener(_onAmountFocusChange);
    _amountFocus.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  static String _padTwo(int v) => v.clamp(1, 99).toString().padLeft(2, '0');

  void _onAmountFocusChange() {
    if (!_amountFocus.hasFocus) {
      _normalizeAmountField();
    }
  }

  void _normalizeAmountField() {
    final rawDigits = _amountCtrl.text.replaceAll(RegExp(r'[^0-9۰-۹٠-٩]'), '');
    final ascii = rawDigits.runes.map((code) {
      if (code >= 0x06F0 && code <= 0x06F9) return String.fromCharCode(0x30 + (code - 0x06F0));
      if (code >= 0x0660 && code <= 0x0669) return String.fromCharCode(0x30 + (code - 0x0660));
      return String.fromCharCode(code);
    }).join();
    final parsed = int.tryParse(ascii) ?? 1;
    final clamped = parsed.clamp(1, 99);
    setState(() {
      _amount = clamped;
      final formatted = _padTwo(clamped);
      if (_amountCtrl.text != formatted) {
        _amountCtrl.value = TextEditingValue(
          text: formatted,
          selection: TextSelection.collapsed(offset: formatted.length),
        );
      }
    });
  }

  void _stepAmount(int delta) {
    _normalizeAmountField();
    final next = (_amount + delta).clamp(1, 99);
    setState(() {
      _amount = next;
      final formatted = _padTwo(next);
      _amountCtrl.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    });
  }

  String _unitLabel(InjaStrings s, InjaLockTimeUnit u) {
    switch (u) {
      case InjaLockTimeUnit.minute:
        return s.t('unit_minute');
      case InjaLockTimeUnit.hour:
        return s.t('unit_hour');
      case InjaLockTimeUnit.day:
        return s.t('unit_day');
      case InjaLockTimeUnit.week:
        return s.t('unit_week');
      case InjaLockTimeUnit.month:
        return s.t('unit_month');
      case InjaLockTimeUnit.year:
        return s.t('unit_year');
    }
  }

  void _apply() {
    _normalizeAmountField();
    if (_lockEnabled) {
      c.lockPasswordFor(amount: _amount, unit: _unit);
      setState(() {
        _showAppliedConfirmation = true;
      });
    } else {
      c.unlockPassword(regenerateNow: false);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = c.strings;
    final isFa = c.lang == InjaLang.fa;
    final p = c.isDark ? InjaPalette.dark : InjaPalette.light;

    return Directionality(
      textDirection: s.direction,
      child: Dialog(
        key: const ValueKey('pw_lock_dialog'),
        backgroundColor: p.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: p.borderStrong),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
            child: _showAppliedConfirmation
                ? _buildAppliedConfirmation(context, p, s, isFa)
                : _buildConfigBody(context, p, s, isFa),
          ),
        ),
      ),
    );
  }

  Widget _buildAppliedConfirmation(
    BuildContext context,
    InjaPalette p,
    InjaStrings s,
    bool isFa,
  ) {
    return Column(
      key: const ValueKey('pw_lock_confirmation_view'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: p.emeraldSoft,
            shape: BoxShape.circle,
            border: Border.all(color: p.emerald, width: 1.8),
          ),
          child: Icon(Icons.lock_clock_rounded, size: 32, color: p.emerald),
        ),
        const SizedBox(height: 14),
        Text(
          isFa
              ? 'قفل رمز برای ${_padTwo(_amount)} ${_unitLabel(s, _unit)} فعال شد'
              : 'Password Locked for ${_padTwo(_amount)} ${_unitLabel(s, _unit)}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: InjaTheme.fontFamilyFa,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: p.fg,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: p.bgSubtle,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.borderStrong),
          ),
          child: Text(
            s.t('pw_lock_applied_notice'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: InjaTheme.fontFamilyFa,
              fontSize: 12.8,
              height: 1.7,
              fontWeight: FontWeight.w600,
              color: p.fgSecondary,
            ),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: FilledButton(
            key: const ValueKey('pw_lock_confirm_ok_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: p.violet,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              isFa ? 'متوجه شدم' : 'Got It',
              style: const TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildConfigBody(
    BuildContext context,
    InjaPalette p,
    InjaStrings s,
    bool isFa,
  ) {
    final currentlyLocked = c.isPasswordLocked;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: p.amberSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.amber.withOpacity(0.45)),
              ),
              child: Icon(Icons.lock_clock_rounded, size: 21, color: p.amber),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                s.t('pw_lock_title'),
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: p.fg,
                ),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: Icon(Icons.close_rounded, size: 20, color: p.fgMuted),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Enable / Disable Lock Checkbox
        Material(
          color: _lockEnabled ? p.violetSoft : p.bgSubtle,
          borderRadius: BorderRadius.circular(14),
          child: CheckboxListTile(
            key: const ValueKey('pw_lock_checkbox'),
            value: _lockEnabled,
            activeColor: p.violet,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: _lockEnabled ? p.violet.withOpacity(0.55) : p.border,
              ),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (v) => setState(() => _lockEnabled = v == true),
            title: Text(
              s.t('pw_lock_toggle'),
              style: TextStyle(
                fontFamily: InjaTheme.fontFamilyFa,
                fontSize: 12.8,
                fontWeight: FontWeight.w700,
                color: p.fg,
              ),
            ),
            subtitle: currentlyLocked
                ? Text(
                    isFa
                        ? 'قفل هم‌اکنون فعال است؛ برای باز کردن قفل، این تیک را بردارید و اعمال را بزنید.'
                        : 'Lock is currently active. Uncheck this box and click Apply to unlock.',
                    style: TextStyle(
                      fontFamily: InjaTheme.fontFamilyFa,
                      fontSize: 11.2,
                      color: p.amber,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : null,
          ),
        ),

        const SizedBox(height: 16),

        // Duration Selector: [ - ] [ 01 ] [ + ]   +   [ Unit Dropdown (minute..year) ]
        Opacity(
          opacity: _lockEnabled ? 1.0 : 0.45,
          child: IgnorePointer(
            ignoring: !_lockEnabled,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('pw_lock_duration_label'),
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: p.fgSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    // Centered 01..99 numeric stepper + direct typing
                    Container(
                      decoration: BoxDecoration(
                        color: p.bgSubtle,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.borderStrong),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              key: const ValueKey('pw_lock_dec_btn'),
                              onPressed: () => _stepAmount(-1),
                              constraints: const BoxConstraints.tightFor(width: 34, height: 38),
                              padding: EdgeInsets.zero,
                              icon: Icon(Icons.remove_rounded, size: 19, color: p.fg),
                            ),
                            SizedBox(
                              width: 58,
                              child: TextField(
                                key: const ValueKey('pw_lock_amount_input'),
                                controller: _amountCtrl,
                                focusNode: _amountFocus,
                                textAlign: TextAlign.center,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩]')),
                                  LengthLimitingTextInputFormatter(2),
                                ],
                                onChanged: (val) {
                                  if (val.isEmpty) return;
                                  final ascii = val.runes.map((code) {
                                    if (code >= 0x06F0 && code <= 0x06F9) {
                                      return String.fromCharCode(0x30 + (code - 0x06F0));
                                    }
                                    if (code >= 0x0660 && code <= 0x0669) {
                                      return String.fromCharCode(0x30 + (code - 0x0660));
                                    }
                                    return String.fromCharCode(code);
                                  }).join();
                                  final parsed = int.tryParse(ascii);
                                  if (parsed != null && parsed >= 1 && parsed <= 99) {
                                    _amount = parsed;
                                  }
                                },
                                onEditingComplete: _normalizeAmountField,
                                onSubmitted: (_) => _normalizeAmountField(),
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: p.violet,
                                ),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(vertical: 6),
                                ),
                              ),
                            ),
                            IconButton(
                              key: const ValueKey('pw_lock_inc_btn'),
                              onPressed: () => _stepAmount(1),
                              constraints: const BoxConstraints.tightFor(width: 34, height: 38),
                              padding: EdgeInsets.zero,
                              icon: Icon(Icons.add_rounded, size: 19, color: p.fg),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // All time units from minute to year
                    Expanded(
                      child: DropdownButtonFormField<InjaLockTimeUnit>(
                        key: const ValueKey('pw_lock_unit_dropdown'),
                        value: _unit,
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          filled: true,
                          fillColor: p.bgSubtle,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: p.borderStrong),
                          ),
                        ),
                        dropdownColor: p.surface,
                        style: TextStyle(
                          fontFamily: InjaTheme.fontFamilyFa,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: p.fg,
                        ),
                        items: InjaLockTimeUnit.values
                            .map(
                              (u) => DropdownMenuItem<InjaLockTimeUnit>(
                                value: u,
                                child: Text(_unitLabel(s, u)),
                              ),
                            )
                            .toList(),
                        onChanged: (next) {
                          if (next != null) setState(() => _unit = next);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isFa
                      ? 'بازه مجاز: از ۰۱ دقیقه تا ۹۹ سال • دکمه تولید رمز جدید حین قفل غیرفعال می‌شود.'
                      : 'Allowed range: 01 minute to 99 years • Password refresh is disabled while locked.',
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 11,
                    color: p.fgMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),

        // Actions: Cancel + Apply
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(isFa ? 'انصراف' : 'Cancel'),
            ),
            const SizedBox(width: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: _lockEnabled ? p.brandGradient : null,
                color: _lockEnabled ? null : p.emerald,
                borderRadius: BorderRadius.circular(13),
              ),
              child: ElevatedButton.icon(
                key: const ValueKey('pw_lock_apply_btn'),
                onPressed: _apply,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                icon: Icon(
                  _lockEnabled ? Icons.lock_rounded : Icons.lock_open_rounded,
                  size: 17,
                ),
                label: Text(
                  _lockEnabled ? s.t('pw_lock_apply') : s.t('pw_lock_unlock'),
                  style: const TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
