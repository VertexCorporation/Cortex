import 'package:cortex/sheet_motion.dart';
import 'package:cortex/axon/inbox/panel/view.dart';
import 'package:cortex/main.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/design.dart';
// lib/notifications/introvert.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

part 'introvert/animation.dart';

enum NotificationType { success, error, warning, neutral, memoryUpdated, review }

class _NotificationStyle {
  final Color backgroundColor;
  final IconData? icon;

  _NotificationStyle({required this.backgroundColor, this.icon});

  factory _NotificationStyle.fromType(NotificationType type) {
    switch (type) {
      case NotificationType.review:
        return _NotificationStyle(
          backgroundColor: CortexGlass.ink,
          icon: Icons.notifications_none_rounded,
        );
      case NotificationType.memoryUpdated:
        return _NotificationStyle(
          backgroundColor: CortexGlass.ink,
          icon: Icons.auto_stories_rounded,
        );
      case NotificationType.success:
        return _NotificationStyle(
          backgroundColor: Colors.green.shade500,
          icon: Icons.check_circle,
        );
      case NotificationType.error:
        return _NotificationStyle(
          backgroundColor: Colors.red.shade500,
          icon: Icons.cancel,
        );
      case NotificationType.warning:
        return _NotificationStyle(
          backgroundColor: Colors.orange.shade700,
          icon: Icons.error_rounded,
        );
      case NotificationType.neutral:
        return _NotificationStyle(
          backgroundColor: const Color(0xFF222222),
          icon: Icons.info_outline,
        );
    }
  }
}

class _ActiveNotificationHandle {
  final OverlayEntry entry;
  final VoidCallback dismiss;

  _ActiveNotificationHandle({
    required this.entry,
    required this.dismiss,
  });
}

class NoticeRoutes extends NavigatorObserver {
  static final instance = NoticeRoutes();
  Route<dynamic>? top;
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    top = topRoute;
  }
}

class IntrovertNotificationService {
  static final _panels = <Object>{};
  static void registerPanel(Object panel) => _panels.add(panel);
  static void unregisterPanel(Object panel) => _panels.remove(panel);
  static final composer = GlobalKey(debugLabel: 'notice composer');
  static final footer = GlobalKey(debugLabel: 'notice footer');

  static final spaceSearch = GlobalKey(debugLabel: 'Space search');
  static final pluginsSearch = GlobalKey(debugLabel: 'Plugins search');

  static Rect? _bounds(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
  }

  @visibleForTesting
  static ({bool fromTop, bool drawer, Rect? bounds}) axonPlacement() {
    return (fromTop: false, drawer: true, bounds: _bounds(footer));
  }

  static ({bool fromTop, bool drawer, Rect? bounds}) _placement() {
    final route = NoticeRoutes.instance.top;
    if (route is WelcomeRoute) {
      final panel = route.noticeAnchor.currentContext?.findRenderObject();
      if (panel is RenderBox && panel.attached && panel.hasSize) {
        return (
          fromTop: false,
          drawer: false,
          bounds: panel.localToGlobal(Offset.zero) & panel.size,
        );
      }
    }
    final sheet = route is ModalBottomSheetRoute || route is WelcomeRoute;
    final main = mainScreenKey.currentState;
    final drawer = main != null && main.axonAnimation.value > 0;
    if (drawer && route?.isFirst != false) return axonPlacement();
    if (main == null ||
        sheet ||
        route is PopupRoute ||
        ActionPanelController.visible ||
        _panels.isNotEmpty ||
        route?.isFirst == false) {
      return (fromTop: sheet, drawer: false, bounds: null);
    }
    return (
      fromTop: main.noticesFromTop,
      drawer: false,
      bounds: _bounds(main.noticeAnchor),
    );
  }

  final GlobalKey<NavigatorState> navigatorKey;

  IntrovertNotificationService({required this.navigatorKey});

  _ActiveNotificationHandle? _activeNotification;

  ({String message, VoidCallback show})? _pending;
  String? _visible;
  static void show(
    BuildContext context,
    String message, {
    NotificationType type = NotificationType.neutral,
    String? label,
    VoidCallback? onPressed,
  }) {
    final service = context.read<IntrovertNotificationService>();
    service._enqueue(
      message,
      type: type,
      label: label,
      onTap: onPressed == null
          ? null
          : () {
              if (context.mounted) onPressed();
            },
      duration: Duration(
        seconds: label != null
            ? 7
            : type == NotificationType.error
            ? 4
            : 3,
      ),
    );
  }

  void _enqueue(
    String message, {
    required NotificationType type,
    String? label,
    VoidCallback? onTap,
    required Duration duration,
    bool oneLine = false,
  }) {
    if (message.trim().isEmpty || navigatorKey.currentState?.overlay == null) {
      return;
    }
    if (onTap == null && (_pending?.message == message ||
        (_pending == null && _visible == message))) {
      return;
    }
    // Keep only the latest replacement, including bursts before the first frame.
    _pending = (
      message: message,
      show: () => _showOverlayNotification(
        message: message,
        type: type,
        label: label,

        duration: duration,
        oneLine: oneLine,
        onTap: onTap,
      ),
    );
    if (_visible != null) {
      dismissCurrentNotification();
    } else {
      _next();
    }
  }

  void _next() {
    final item = _pending;
    if (_visible != null || item == null) return;
    _pending = null;
    if (navigatorKey.currentState?.overlay == null) return;
    _visible = item.message;
    item.show();
  }

  void showNotification({
    required String message,
    NotificationType type = NotificationType.neutral,

    double fontSize = 0.038,
    bool oneLine = false,
    Duration duration = const Duration(seconds: 3),
    VoidCallback? onTap,
  }) {
    _enqueue(
      message,
      type: type,

      duration: duration,
      oneLine: oneLine,
      onTap: onTap,
    );
  }

  void _showOverlayNotification({
    required String message,
    required NotificationType type,

    String? label,
    bool oneLine = false,
    required Duration duration,
    VoidCallback? onTap,
  }) {
    final overlay = navigatorKey.currentState?.overlay;
    if (overlay == null) return;

    final style = _NotificationStyle.fromType(type);

    final route = NoticeRoutes.instance.top;
    final review = type == NotificationType.review;
    ({bool fromTop, bool drawer, Rect? bounds}) locate() {
      if (!review) return _placement();
      return (fromTop: false, drawer: false, bounds: _bounds(composer));
    }
    var placement = locate();
    late final OverlayEntry entry;
    // Follow the keyboard while the originating panel is current. Keep
    // its last anchor through reverse animation, pop and route replacement.
    void track(Duration _) {
      if (!entry.mounted || placement.drawer ||
          route != NoticeRoutes.instance.top ||
          (route != null && !route.isCurrent)) return;
      final next = locate();
      if (next != placement) {
        placement = next;
        entry.markNeedsBuild();
      }
      WidgetsBinding.instance.addPostFrameCallback(track);
    }
    WidgetsBinding.instance.addPostFrameCallback(track);
    entry = OverlayEntry(
      builder: (context) {
        final double screenH = MediaQuery.sizeOf(context).height;
        final double screenW = MediaQuery.sizeOf(context).width;

        return Builder(
          builder: (context) {
            final media = MediaQuery.of(context);
            final top = placement.fromTop;
            final bounds = placement.bounds;
            final isAxonMode = placement.drawer;
            final aboveSheet = bounds != null && !isAxonMode && !review;

            final inset = media.viewInsets.bottom + media.padding.bottom;
            final bottomPosition = top
                ? inset
                : (screenH - (bounds?.top ?? screenH)).clamp(inset, screenH) +
                      10;
            final maxWidthConstraint = (bounds?.width ?? screenW) * .94;
            return Stack(
              children: [
                Positioned(
                  top: top ? media.viewPadding.top + 10 : null,
                  bottom: top ? null : bottomPosition,
                  left: isAxonMode ? bounds?.left ?? 0 : 0,
                  right: isAxonMode && bounds != null ? null : 0,
                  width: isAxonMode ? bounds?.width : null,
                  child: ClipRect(
                    clipBehavior: aboveSheet ? Clip.hardEdge : Clip.none,
                    child: Align(
                      alignment: Alignment.center,
                      child: Padding(
                        padding: EdgeInsets.zero,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: maxWidthConstraint
                                .clamp(0, 440)
                                .toDouble(),
                            maxHeight:
                                (screenH -
                                        bottomPosition -
                                        media.padding.top -
                                        8)
                                    .clamp(0, screenH)
                                    .toDouble(),
                          ),
                          child: Semantics(
                            liveRegion: true,
                            child: _AnimatedNotification(
                              composerHeight: review ? (bounds?.height ?? 56.0) : null,
                              fromTop: top,
                              aboveSheet: aboveSheet,
                              label: label,
                              iconColor: type == NotificationType.neutral
                                  ? CortexGlass.ink
                                  : style.backgroundColor,
                              message: message,
                              backgroundColor: CortexGlass.dialog,
                              icon: style.icon,
                              textColor: CortexGlass.ink,
                              duration: duration,
                              fontSize: 13.5,
                              // Fixed Style
                              oneLine: oneLine,
                              registerDismiss: (dismissFn) {
                                if (_pending != null) {
                                  WidgetsBinding.instance.addPostFrameCallback((_) {
                                    if (_activeNotification?.entry == entry) dismissFn();
                                  });
                                }
                                _activeNotification = _ActiveNotificationHandle(
                                  entry: entry,
                                  dismiss: dismissFn,
                                );
                              },
                              onRemove: () {
                                try {
                                  entry.remove();
                                  entry.dispose();
                                } catch (_) {}
                                if (_activeNotification?.entry == entry) {
                                  _activeNotification = null;
                                  _visible = null;
                                  _next();
                                }
                              },
                              onTap: () {
                                dismissCurrentNotification();
                                onTap?.call();
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    overlay.insert(entry);
  }

  void dismissCurrentNotification() {
    _activeNotification?.dismiss();
  }
}
