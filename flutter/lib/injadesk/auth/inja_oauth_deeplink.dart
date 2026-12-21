import 'dart:async';

/// Lightweight cross-platform bus forwarding `injadesk://auth-callback?...`
/// OAuth deep-links from native OS URL handlers (`uni_links` / `main.cpp`)
/// directly to the active [InjaDesktopHost] or [InjaMobileHost].
class InjaOAuthDeepLinkBus {
  InjaOAuthDeepLinkBus._();
  static final InjaOAuthDeepLinkBus instance = InjaOAuthDeepLinkBus._();

  final StreamController<Uri> _controller = StreamController<Uri>.broadcast();
  Uri? _pendingUri;

  Stream<Uri> get stream => _controller.stream;

  /// Returns and clears any deep-link that arrived before the host mounted.
  Uri? takePending() {
    final uri = _pendingUri;
    _pendingUri = null;
    return uri;
  }

  /// Dispatches an incoming `injadesk://auth-callback?...` URI to listeners.
  void dispatch(Uri uri) {
    if (uri.scheme.toLowerCase() != 'injadesk' ||
        uri.host.toLowerCase() != 'auth-callback') {
      return;
    }
    if (_controller.hasListener) {
      _controller.add(uri);
    } else {
      _pendingUri = uri;
    }
  }
}
