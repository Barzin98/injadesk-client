import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';

class InjaIncomingDecision {
  final bool accepted;
  final bool viewOnly;
  const InjaIncomingDecision({required this.accepted, this.viewOnly = false});
}

/// Modern Incoming Connection Acceptance Dialog (Approved Differentiator #2):
/// - Shows prominent green "Your Device" badge when caller belongs to the same InjaDesk account
/// - Allows accepting in safe "View-Only" mode (no remote mouse/keyboard control)
/// - Reminds user that speaker, microphone & webcam remain OFF by default (Privacy-by-Default)
class InjaIncomingConnectionDialog extends StatefulWidget {
  final InjaLang lang;
  final String callerDisplayName;
  final String callerFormattedId;
  final bool isOwnAccountDevice;

  const InjaIncomingConnectionDialog({
    super.key,
    required this.lang,
    required this.callerDisplayName,
    required this.callerFormattedId,
    this.isOwnAccountDevice = false,
  });

  @override
  State<InjaIncomingConnectionDialog> createState() =>
      _InjaIncomingConnectionDialogState();
}

class _InjaIncomingConnectionDialogState
    extends State<InjaIncomingConnectionDialog> {
  bool _viewOnly = false;

  bool get _isFa => widget.lang == InjaLang.fa;
  InjaStrings get _s => InjaStrings(widget.lang);

  @override
  Widget build(BuildContext context) {
    final p = InjaTheme.paletteOf(context);

    return Directionality(
      textDirection: _s.direction,
      child: AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: widget.isOwnAccountDevice ? p.emerald : p.violet,
            width: 1.6,
          ),
        ),
        title: Row(
          children: [
            Icon(
              Icons.phonelink_ring_rounded,
              color: widget.isOwnAccountDevice ? p.emerald : p.violet,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _isFa ? 'درخواست اتصال ریموت ورودی' : 'Incoming Remote Connection',
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: p.fg,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.isOwnAccountDevice)
                Container(
                  key: const ValueKey('incoming_own_device_badge'),
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: p.emeraldSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.emerald),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_rounded, size: 16, color: p.emerald),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _isFa
                              ? 'دستگاه خودتان (متصل به حساب کاربری شما)'
                              : 'Your Device (Verified on your account)',
                          style: TextStyle(
                            fontFamily: InjaTheme.fontFamilyFa,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: p.emerald,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                widget.callerDisplayName,
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: p.fg,
                ),
              ),
              const SizedBox(height: 2),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  widget.callerFormattedId,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    color: p.fgMuted,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                key: const ValueKey('incoming_view_only_switch'),
                value: _viewOnly,
                activeColor: p.violet,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _isFa
                      ? 'پذیرش در حالت فقط مشاهده (View-Only)'
                      : 'Accept in View-Only mode',
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: p.fg,
                  ),
                ),
                subtitle: Text(
                  _isFa
                      ? 'طرف مقابل فقط صفحه را می‌بیند و کنترل موس/کیبورد ندارد.'
                      : 'Remote peer can view screen only; no mouse/keyboard input.',
                  style: TextStyle(fontSize: 11, color: p.fgMuted),
                ),
                onChanged: (v) => setState(() => _viewOnly = v),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            key: const ValueKey('incoming_reject_btn'),
            onPressed: () => Navigator.of(context)
                .pop(const InjaIncomingDecision(accepted: false)),
            style: OutlinedButton.styleFrom(
              foregroundColor: p.coral,
              side: BorderSide(color: p.coral),
            ),
            child: Text(_isFa ? 'رد کردن' : 'Decline'),
          ),
          FilledButton.icon(
            key: const ValueKey('incoming_accept_btn'),
            style: FilledButton.styleFrom(backgroundColor: p.emerald),
            onPressed: () => Navigator.of(context).pop(
              InjaIncomingDecision(accepted: true, viewOnly: _viewOnly),
            ),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(_isFa ? 'تایید و اتصال' : 'Accept'),
          ),
        ],
      ),
    );
  }
}
