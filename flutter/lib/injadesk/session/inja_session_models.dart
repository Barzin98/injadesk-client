import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';

enum InjaAddTabResult { added, requiresLoginPrompt, maxLoggedInTabsReached }

enum InjaRelayBadge { directP2p, iranRelayPrimary, iranRelayBackup }

class InjaRemoteTab {
  final String tabId;
  final String peerId;
  final String displayTitle;
  final bool viewOnly;
  final bool isRecording;
  final bool isRecordingPaused;
  final bool isPrivacyMode;
  final bool isRemoteInputLocked;
  final bool isVoiceCallActive;
  final bool isViewCameraActive;
  final bool isClipboardEnabled;
  final int pingMs;
  final InjaRelayBadge relayBadge;
  final bool isReconnecting;
  final int monitorCount;
  final int activeMonitorIndex;

  const InjaRemoteTab({
    required this.tabId,
    required this.peerId,
    required this.displayTitle,
    this.viewOnly = false,
    this.isRecording = false,
    this.isRecordingPaused = false,
    this.isPrivacyMode = false,
    this.isRemoteInputLocked = false,
    this.isVoiceCallActive = false,
    this.isViewCameraActive = false,
    this.isClipboardEnabled = true,
    this.pingMs = 24,
    this.relayBadge = InjaRelayBadge.directP2p,
    this.isReconnecting = false,
    this.monitorCount = 1,
    this.activeMonitorIndex = 0,
  });

  InjaRemoteTab copyWith({
    String? displayTitle,
    bool? viewOnly,
    bool? isRecording,
    bool? isRecordingPaused,
    bool? isPrivacyMode,
    bool? isRemoteInputLocked,
    bool? isVoiceCallActive,
    bool? isViewCameraActive,
    bool? isClipboardEnabled,
    int? pingMs,
    InjaRelayBadge? relayBadge,
    bool? isReconnecting,
    int? monitorCount,
    int? activeMonitorIndex,
  }) {
    return InjaRemoteTab(
      tabId: tabId,
      peerId: peerId,
      displayTitle: displayTitle ?? this.displayTitle,
      viewOnly: viewOnly ?? this.viewOnly,
      isRecording: isRecording ?? this.isRecording,
      isRecordingPaused: isRecordingPaused ?? this.isRecordingPaused,
      isPrivacyMode: isPrivacyMode ?? this.isPrivacyMode,
      isRemoteInputLocked: isRemoteInputLocked ?? this.isRemoteInputLocked,
      isVoiceCallActive: isVoiceCallActive ?? this.isVoiceCallActive,
      isViewCameraActive: isViewCameraActive ?? this.isViewCameraActive,
      isClipboardEnabled: isClipboardEnabled ?? this.isClipboardEnabled,
      pingMs: pingMs ?? this.pingMs,
      relayBadge: relayBadge ?? this.relayBadge,
      isReconnecting: isReconnecting ?? this.isReconnecting,
      monitorCount: monitorCount ?? this.monitorCount,
      activeMonitorIndex: activeMonitorIndex ?? this.activeMonitorIndex,
    );
  }
}

class InjaChatMessage {
  final String id;
  final bool fromMe;
  final String senderLabel;
  final String text;
  final DateTime timestamp;
  final bool isRead;

  const InjaChatMessage({
    required this.id,
    required this.fromMe,
    required this.senderLabel,
    required this.text,
    required this.timestamp,
    this.isRead = false,
  });

  InjaChatMessage copyWith({bool? isRead}) => InjaChatMessage(
        id: id,
        fromMe: fromMe,
        senderLabel: senderLabel,
        text: text,
        timestamp: timestamp,
        isRead: isRead ?? this.isRead,
      );
}

/// Manages single-window tabbed remote sessions, Guest(1)/Logged-In(3) tab caps,
/// fullscreen state, recording + pause/resume, support chat with 1-min repeating chime,
/// and 5-minute Quick Support one-time tokens (Spec §9 & §10).
class InjaSessionController extends ChangeNotifier {
  final VoidCallback? onAllSessionsClosed;
  final VoidCallback? onChatChime;
  final Duration chatChimeInterval;

  final List<InjaRemoteTab> _tabs = [];
  final List<InjaChatMessage> _messages = [];
  int _activeIndex = 0;
  bool _isFullscreen = false;
  bool _isChatDrawerOpen = false;
  bool _isDestinationChatBubble = false;
  Timer? _unreadChimeTimer;
  String? _quickSupportCode;
  DateTime? _quickSupportExpiresAt;

  InjaSessionController({
    this.onAllSessionsClosed,
    this.onChatChime,
    this.chatChimeInterval = const Duration(minutes: 1),
  });

  List<InjaRemoteTab> get tabs => List.unmodifiable(_tabs);
  bool get hasActiveSessions => _tabs.isNotEmpty;
  int get activeIndex => _activeIndex;
  InjaRemoteTab? get activeTab =>
      _tabs.isNotEmpty && _activeIndex >= 0 && _activeIndex < _tabs.length
          ? _tabs[_activeIndex]
          : null;
  bool get isFullscreen => _isFullscreen;
  bool get isChatDrawerOpen => _isChatDrawerOpen;
  bool get isDestinationChatBubble => _isDestinationChatBubble;
  List<InjaChatMessage> get messages => List.unmodifiable(_messages);
  int get unreadCount => _messages.where((m) => !m.fromMe && !m.isRead).length;
  String? get quickSupportCode => _quickSupportCode;
  DateTime? get quickSupportExpiresAt => _quickSupportExpiresAt;

  /// Enforces Guest (1 tab) vs Logged-In (3 tabs) limits without dropping active tabs (Spec §9.1).
  InjaAddTabResult openTab({
    required String peerId,
    required String displayTitle,
    required bool isLoggedIn,
    bool viewOnly = false,
  }) {
    final existingIdx = _tabs.indexWhere((t) => t.peerId == peerId);
    if (existingIdx >= 0) {
      _activeIndex = existingIdx;
      notifyListeners();
      return InjaAddTabResult.added;
    }

    final maxTabs = isLoggedIn ? 3 : 1;
    if (_tabs.length >= maxTabs) {
      return isLoggedIn
          ? InjaAddTabResult.maxLoggedInTabsReached
          : InjaAddTabResult.requiresLoginPrompt;
    }

    _tabs.add(
      InjaRemoteTab(
        tabId: 'tab_${DateTime.now().microsecondsSinceEpoch}_$peerId',
        peerId: peerId,
        displayTitle: displayTitle.trim().isNotEmpty ? displayTitle.trim() : peerId,
        viewOnly: viewOnly,
      ),
    );
    _activeIndex = _tabs.length - 1;
    notifyListeners();
    return InjaAddTabResult.added;
  }

  void selectTab(int index) {
    if (index < 0 || index >= _tabs.length) return;
    _activeIndex = index;
    notifyListeners();
  }

  void closeTab(int index) {
    if (index < 0 || index >= _tabs.length) return;
    _tabs.removeAt(index);
    if (_tabs.isEmpty) {
      _activeIndex = 0;
      _isFullscreen = false;
      _stopUnreadChime();
      notifyListeners();
      onAllSessionsClosed?.call();
      return;
    }
    if (_activeIndex >= _tabs.length) {
      _activeIndex = _tabs.length - 1;
    }
    notifyListeners();
  }

  void closeAllTabs() {
    _tabs.clear();
    _activeIndex = 0;
    _isFullscreen = false;
    _stopUnreadChime();
    notifyListeners();
    onAllSessionsClosed?.call();
  }

  void updateActiveTab(InjaRemoteTab Function(InjaRemoteTab current) updater) {
    final cur = activeTab;
    if (cur == null) return;
    _tabs[_activeIndex] = updater(cur);
    notifyListeners();
  }

  void setFullscreen(bool value) {
    if (_isFullscreen == value) return;
    _isFullscreen = value;
    notifyListeners();
  }

  void toggleChatDrawer() {
    _isChatDrawerOpen = !_isChatDrawerOpen;
    if (_isChatDrawerOpen) {
      _isDestinationChatBubble = false;
      markAllChatRead();
    }
    notifyListeners();
  }

  void minimizeChatToBubble() {
    _isChatDrawerOpen = false;
    _isDestinationChatBubble = true;
    notifyListeners();
  }

  void sendChatMessage(String text, {String senderLabel = 'شما'}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _messages.add(
      InjaChatMessage(
        id: 'm_${DateTime.now().microsecondsSinceEpoch}',
        fromMe: true,
        senderLabel: senderLabel,
        text: trimmed,
        timestamp: DateTime.now(),
        isRead: true,
      ),
    );
    notifyListeners();
  }

  /// Incoming support chat message: triggers chime immediately and repeats every 1 min
  /// until the user reads the message or interacts with the chat panel (Spec §9.2).
  void receiveChatMessage(String text, {required String senderLabel}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final autoRead = _isChatDrawerOpen;
    _messages.add(
      InjaChatMessage(
        id: 'm_${DateTime.now().microsecondsSinceEpoch}',
        fromMe: false,
        senderLabel: senderLabel,
        text: trimmed,
        timestamp: DateTime.now(),
        isRead: autoRead,
      ),
    );
    if (!autoRead) {
      _isDestinationChatBubble = true;
      onChatChime?.call();
      _startUnreadChime();
    }
    notifyListeners();
  }

  void markAllChatRead() {
    var changed = false;
    for (var i = 0; i < _messages.length; i++) {
      if (!_messages[i].isRead) {
        _messages[i] = _messages[i].copyWith(isRead: true);
        changed = true;
      }
    }
    _stopUnreadChime();
    if (changed) notifyListeners();
  }

  /// Generates a 5-minute single-use Quick Support token (High-Value Differentiator #1).
  String generateQuickSupportToken() {
    const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    final code = List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
    _quickSupportCode = 'QS-$code';
    _quickSupportExpiresAt = DateTime.now().add(const Duration(minutes: 5));
    notifyListeners();
    return _quickSupportCode!;
  }

  void _startUnreadChime() {
    _unreadChimeTimer?.cancel();
    _unreadChimeTimer = Timer.periodic(chatChimeInterval, (_) {
      if (unreadCount > 0) {
        onChatChime?.call();
      } else {
        _stopUnreadChime();
      }
    });
  }

  void _stopUnreadChime() {
    _unreadChimeTimer?.cancel();
    _unreadChimeTimer = null;
  }

  @override
  void dispose() {
    _stopUnreadChime();
    super.dispose();
  }
}
