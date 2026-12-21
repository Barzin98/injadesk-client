import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart' hide Dialog;
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/injadesk/auth/inja_dpapi_vault.dart';
import 'package:flutter_hbb/injadesk/auth/inja_unified_auth_modal.dart';
import 'package:flutter_hbb/injadesk/i18n/inja_strings.dart';
import 'package:flutter_hbb/injadesk/mobile/inja_mobile_shell.dart';
import 'package:flutter_hbb/injadesk/state/inja_app_controller.dart';
import 'package:flutter_hbb/injadesk/utils/damm.dart';
import 'package:flutter_hbb/mobile/pages/server_page.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// Production Mobile Host bridging [InjaMobileShell] to Android/iOS FFI (`gFFI`/`bind`),
/// Android Screen Share Service control (`ServerPage`), and unified auth/identity.
class InjaMobileHost extends StatefulWidget {
  const InjaMobileHost({super.key});

  @override
  State<InjaMobileHost> createState() => _InjaMobileHostState();
}

class _InjaMobileHostState extends State<InjaMobileHost> {
  late final InjaAppController _controller;
  final InjaDpapiVault _vault = const InjaDpapiVault();
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    final savedLang = bind.mainGetLocalOption(key: kCommConfKeyLang);
    final savedTheme = bind.mainGetLocalOption(key: 'theme');

    final rawServerId = gFFI.serverModel.serverId.text;
    _controller = InjaAppController(
      initialLang: savedLang == 'en' ? InjaLang.en : InjaLang.fa,
      initialThemeMode: savedTheme == 'dark' ? ThemeMode.dark : ThemeMode.light,
      isPortable: false,
      myNumericId: isValidRawNumericId(rawServerId)
          ? normalizeNumericId(rawServerId)
          : '',
      onConnectPeer: (targetId, {displayTitle, viewOnly = false}) async {
        await connect(context, targetId);
      },
      onPersistOption: (key, value) async {
        try {
          if (key == 'lang' || key == 'theme') {
            await bind.mainSetLocalOption(
              key: key == 'lang' ? kCommConfKeyLang : key,
              value: value,
            );
          } else {
            await bind.mainSetOption(key: key, value: value);
          }
        } catch (_) {}
      },
      onOpenExternalUrl: (url) async {
        if (await canLaunchUrlString(url)) {
          await launchUrlString(url, mode: LaunchMode.externalApplication);
        }
      },
    );

    _bootstrapAsync();
    _syncTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final raw = gFFI.serverModel.serverId.text;
      if (isValidRawNumericId(raw)) {
        final normalized = normalizeNumericId(raw);
        if (normalized != _controller.myNumericId) {
          _controller.updateMyIdentity(
            numericId: normalized,
            serviceReady: gFFI.serverModel.connectStatus == 1,
          );
        }
      }
    });
  }

  Future<void> _bootstrapAsync() async {
    try {
      await gFFI.serverModel.fetchID();
    } catch (_) {}
    final restored = await _vault.loadSession();
    if (restored != null && mounted) {
      _controller.setAuthenticatedUser(
        token: restored.accessToken,
        name: restored.userName,
        email: restored.userEmail,
        aliasPhraseFa: restored.aliasPhraseFa,
      );
    }
    var uuid = '';
    try {
      uuid = (await bind.mainGetUuid()).trim();
    } catch (_) {}
    if (uuid.isEmpty) {
      try {
        uuid = (await bind.mainGetMyId()).trim();
      } catch (_) {}
    }
    await _controller.bootstrapFromServer(
      deviceFingerprint: uuid.isNotEmpty ? uuid : 'android-host',
    );
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InjaMobileShell(
      controller: _controller,
      onOpenLoginModal: () {
        showDialog<void>(
          context: context,
          builder: (_) => InjaUnifiedAuthModal(
            api: _controller.api,
            lang: _controller.lang,
            onLaunchGoogleOAuth: (url) async {
              if (await canLaunchUrlString(url)) {
                await launchUrlString(url, mode: LaunchMode.externalApplication);
              }
            },
            onAuthenticated: (session) async {
              await _vault.saveSession(session);
              _controller.setAuthenticatedUser(
                token: session.accessToken,
                name: session.userName,
                email: session.userEmail,
                aliasPhraseFa: session.aliasPhraseFa,
              );
            },
          ),
        );
      },
      onOpenAndroidServiceControl: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('inJaDesk Service')),
              body: ServerPage(),
            ),
          ),
        );
      },
    );
  }
}
