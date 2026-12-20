import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/installer/inja_installer_page.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:window_manager/window_manager.dart';

/// InjaDesk Single-Window Windows Installer page (INJADESK-SPEC-V1 §3).
/// Replaces RustDesk's legacy multi-option installer with a focused,
/// bilingual (FA RTL default / EN LTR) one-click installation experience.
class InstallPage extends StatefulWidget {
  const InstallPage({Key? key}) : super(key: key);

  @override
  State<InstallPage> createState() => _InstallPageState();
}

class _InstallPageState extends State<InstallPage> with WindowListener {
  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowClose() {
    gFFI.close();
    super.onWindowClose();
    windowManager.setPreventClose(false);
    windowManager.close();
  }

  Future<void> _performInstall(InjaLang selectedLang, String installPath) async {
    final langCode = selectedLang == InjaLang.fa ? 'fa' : 'en';
    await bind.mainSetLocalOption(key: kCommConfKeyLang, value: langCode);
    // Fixed path C:\Program Files\inJaDesk with Start Menu + Desktop icons
    // and automatic Windows Firewall rules + InjaDesk service setup.
    await bind.installInstallMe(
      options: ' startmenu desktopicon',
      path: installPath,
    );
  }

  void _closeInstaller() {
    windowManager.setPreventClose(false);
    windowManager.close();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: InjaInstallerView(
        onPerformInstall: _performInstall,
        onClose: _closeInstaller,
        titleBarWrapper: (child) => DragToMoveArea(child: child),
      ),
    );
  }
}
