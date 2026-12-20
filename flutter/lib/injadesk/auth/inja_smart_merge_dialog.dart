import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';

enum InjaSmartMergeChoice { mergeLocalWithCloud, keepCloudOnly }

class InjaSmartMergeResult {
  final InjaSmartMergeChoice choice;
  final bool enableE2eeVault;
  final String? vaultPassphrase;

  const InjaSmartMergeResult({
    required this.choice,
    required this.enableE2eeVault,
    this.vaultPassphrase,
  });
}

/// Mandatory Smart Merge & Zero-Knowledge E2EE Cloud Vault confirmation dialog
/// shown when a guest with local favorites/recent peers signs into their account (ADR-008).
class InjaSmartMergeDialog extends StatefulWidget {
  final InjaLang lang;
  final int localPeerCount;

  const InjaSmartMergeDialog({
    super.key,
    required this.lang,
    required this.localPeerCount,
  });

  @override
  State<InjaSmartMergeDialog> createState() => _InjaSmartMergeDialogState();
}

class _InjaSmartMergeDialogState extends State<InjaSmartMergeDialog> {
  InjaSmartMergeChoice _choice = InjaSmartMergeChoice.mergeLocalWithCloud;
  bool _enableVault = false;
  final _vaultPassCtrl = TextEditingController();

  bool get _isFa => widget.lang == InjaLang.fa;
  InjaStrings get _s => InjaStrings(widget.lang);

  @override
  void dispose() {
    _vaultPassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = InjaTheme.paletteOf(context);

    return Directionality(
      textDirection: _s.direction,
      child: AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.violet.withOpacity(0.45)),
        ),
        title: Row(
          children: [
            Icon(Icons.cloud_sync_rounded, color: p.violet),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _isFa
                    ? 'همگام‌سازی هوشمند (Smart Merge)'
                    : 'Smart Merge & Cloud Vault',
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
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isFa
                    ? 'تعداد ${widget.localPeerCount} سیستم ذخیره/اخیر روی این دستگاه وجود دارد. مایلید چگونه با حساب ابری شما همگام شود؟'
                    : 'Found ${widget.localPeerCount} local saved/recent peers on this computer. How would you like to sync with your cloud account?',
                style: TextStyle(
                  fontFamily: InjaTheme.fontFamilyFa,
                  fontSize: 12.5,
                  height: 1.65,
                  color: p.fgSecondary,
                ),
              ),
              const SizedBox(height: 12),
              RadioListTile<InjaSmartMergeChoice>(
                key: const ValueKey('smart_merge_radio_merge'),
                value: InjaSmartMergeChoice.mergeLocalWithCloud,
                groupValue: _choice,
                activeColor: p.violet,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _isFa
                      ? 'ادغام لیست محلی با حساب ابری (پیشنهادی)'
                      : 'Merge local peers into cloud account (Recommended)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.fg),
                ),
                onChanged: (v) => setState(() => _choice = v!),
              ),
              RadioListTile<InjaSmartMergeChoice>(
                key: const ValueKey('smart_merge_radio_cloud_only'),
                value: InjaSmartMergeChoice.keepCloudOnly,
                groupValue: _choice,
                activeColor: p.violet,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _isFa
                      ? 'فقط استفاده از لیست ابری (نادیده گرفتن لیست مهمان)'
                      : 'Use cloud list only (discard guest local list)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.fg),
                ),
                onChanged: (v) => setState(() => _choice = v!),
              ),
              Divider(height: 18, color: p.border),
              CheckboxListTile(
                key: const ValueKey('smart_merge_e2ee_checkbox'),
                value: _enableVault,
                activeColor: p.emerald,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _isFa
                      ? 'فعال‌سازی خزانه رمزنگاری سرتاسری (Zero-Knowledge E2EE)'
                      : 'Enable Zero-Knowledge E2EE Password Vault',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.fg),
                ),
                subtitle: Text(
                  _isFa
                      ? 'کلید رمزنگاری صرفاً روی دستگاه شما می‌ماند و سرور هرگز رمزها را نمی‌بیند.'
                      : 'Encrypted strictly client-side; servers never see your saved credentials.',
                  style: TextStyle(fontSize: 11, color: p.fgMuted),
                ),
                onChanged: (v) => setState(() => _enableVault = v ?? false),
              ),
              if (_enableVault) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('smart_merge_vault_pass_input'),
                  controller: _vaultPassCtrl,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: _isFa ? 'عبارت کلید خزانه E2EE' : 'E2EE Vault Passphrase',
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            key: const ValueKey('smart_merge_confirm_btn'),
            style: FilledButton.styleFrom(backgroundColor: p.violet),
            onPressed: () => Navigator.of(context).pop(
              InjaSmartMergeResult(
                choice: _choice,
                enableE2eeVault: _enableVault,
                vaultPassphrase: _enableVault ? _vaultPassCtrl.text : null,
              ),
            ),
            child: Text(_isFa ? 'تایید و اعمال همگام‌سازی' : 'Confirm & Sync'),
          ),
        ],
      ),
    );
  }
}
