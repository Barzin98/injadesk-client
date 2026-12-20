import 'package:flutter/material.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/theme/inja_theme.dart';

/// Custom vector icon for "Close to System Tray" (Spec §7.1):
/// A clear `X` whose bottom-right leg extends into an arrowhead pointing
/// toward the Windows System Tray, making background behavior intuitive without dialogs.
class InjaCloseToTrayIcon extends StatelessWidget {
  final Color color;
  final double size;

  const InjaCloseToTrayIcon({
    super.key,
    required this.color,
    this.size = 16,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _CloseToTrayPainter(color),
    );
  }
}

class _CloseToTrayPainter extends CustomPainter {
  final Color color;
  const _CloseToTrayPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final pad = size.width * 0.18;
    final endX = size.width - pad;
    final endY = size.height - pad;

    // Main diagonal (top-left -> bottom-right pointing toward tray)
    canvas.drawLine(Offset(pad, pad), Offset(endX, endY), paint);
    // Cross diagonal (top-right -> bottom-left)
    canvas.drawLine(Offset(endX, pad), Offset(pad, endY), paint);

    // Arrowhead at the bottom-right tip
    final head = size.width * 0.25;
    canvas.drawLine(Offset(endX, endY), Offset(endX - head, endY), paint);
    canvas.drawLine(Offset(endX, endY), Offset(endX, endY - head), paint);
  }

  @override
  bool shouldRepaint(covariant _CloseToTrayPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Four bespoke window control buttons for InjaDesk Main Window (Spec §7.1):
/// 1. Clean Restart (Pastel Green)
/// 2. Full Exit & Stop Service (Pastel Red -> opens warm orange-bordered warning dialog)
/// 3. Minimize
/// 4. Close-to-Tray (`X` with arrow tip -> zero-dialog hide to tray)
class InjaWindowControlsBar extends StatelessWidget {
  final InjaStrings strings;
  final InjaPalette palette;
  final VoidCallback onCloseToTray;
  final VoidCallback onMinimize;
  final Future<void> Function() onFullExitConfirmed;
  final Future<void> Function() onCleanRestart;

  const InjaWindowControlsBar({
    super.key,
    required this.strings,
    required this.palette,
    required this.onCloseToTray,
    required this.onMinimize,
    required this.onFullExitConfirmed,
    required this.onCleanRestart,
  });

  Future<void> _showFullExitDialog(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: strings.direction,
        child: AlertDialog(
          backgroundColor: palette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: palette.warningBorder, width: 2.0),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: palette.amberSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: palette.amber,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.t('exit_confirm_title'),
                  style: TextStyle(
                    fontFamily: InjaTheme.fontFamilyFa,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: palette.fg,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            strings.t('exit_confirm_body'),
            style: TextStyle(
              fontFamily: InjaTheme.fontFamilyFa,
              fontSize: 13,
              height: 1.7,
              color: palette.fgSecondary,
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: palette.borderStrong),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                strings.t('exit_confirm_cancel'),
                style: TextStyle(color: palette.fg),
              ),
            ),
            FilledButton.icon(
              key: const ValueKey('confirm_full_exit_btn'),
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: palette.coral,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.power_settings_new_rounded, size: 17),
              label: Text(strings.t('exit_confirm_yes')),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await onFullExitConfirmed();
    }
  }

  Widget _ctrlBtn({
    required Key key,
    required String tooltip,
    required Color bg,
    required Color borderColor,
    required Widget child,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor, width: 1.0),
            ),
            alignment: Alignment.center,
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      // Window control buttons keep a consistent physical corner order
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Clean Restart (Pastel Green)
          _ctrlBtn(
            key: const ValueKey('win_ctrl_restart'),
            tooltip: strings.t('btn_clean_restart'),
            bg: palette.restartPastelBg,
            borderColor: palette.emerald.withOpacity(0.35),
            onTap: () => onCleanRestart(),
            child: Icon(
              Icons.refresh_rounded,
              size: 16,
              color: palette.restartPastelFg,
            ),
          ),
          const SizedBox(width: 6),
          // 2. Full Exit & Stop Service (Pastel Red)
          _ctrlBtn(
            key: const ValueKey('win_ctrl_full_exit'),
            tooltip: strings.t('btn_full_exit'),
            bg: palette.exitPastelBg,
            borderColor: palette.coral.withOpacity(0.4),
            onTap: () => _showFullExitDialog(context),
            child: Icon(
              Icons.power_settings_new_rounded,
              size: 16,
              color: palette.exitPastelFg,
            ),
          ),
          const SizedBox(width: 6),
          // 3. Minimize
          _ctrlBtn(
            key: const ValueKey('win_ctrl_minimize'),
            tooltip: strings.t('btn_minimize'),
            bg: palette.surfaceGlass,
            borderColor: palette.border,
            onTap: onMinimize,
            child: Icon(
              Icons.remove_rounded,
              size: 16,
              color: palette.fgSecondary,
            ),
          ),
          const SizedBox(width: 6),
          // 4. Close-to-Tray (X with arrow tip pointing bottom-right)
          _ctrlBtn(
            key: const ValueKey('win_ctrl_close_to_tray'),
            tooltip: strings.t('btn_close_to_tray'),
            bg: palette.surfaceGlass,
            borderColor: palette.borderStrong,
            onTap: onCloseToTray,
            child: InjaCloseToTrayIcon(
              color: palette.fg,
              size: 15,
            ),
          ),
        ],
      ),
    );
  }
}
