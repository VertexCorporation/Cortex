import 'package:cortex/brand/icon.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/design.dart';
// lib/notifications/introvert.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/funds/backend/service.dart';

enum NotificationType { success, error, warning, neutral }

class _NotificationStyle {
  final Color backgroundColor;
  final IconData? icon;

  _NotificationStyle({required this.backgroundColor, this.icon});

  factory _NotificationStyle.fromType(NotificationType type) {
    switch (type) {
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
  final bool isAxonMode;

  _ActiveNotificationHandle({
    required this.entry,
    required this.dismiss,
    required this.isAxonMode,
  });
}

class IntrovertNotificationService {
  final GlobalKey<NavigatorState> navigatorKey;

  IntrovertNotificationService({required this.navigatorKey});

  _ActiveNotificationHandle? _activeNotification;

  final _pending = <({String message, VoidCallback show, bool action})>[];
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
    bool isChatMode = false,
    bool isAxonMode = false,
    double axonWidth = 0,
    double bottomOffset = .1,
  }) {
    if (message.trim().isEmpty || navigatorKey.currentState?.overlay == null) {
      return;
    }
    if (onTap == null &&
        (_visible == message || _pending.any((e) => e.message == message))) {
      return;
    }
    if (_pending.length >= 4) {
      final i = _pending.indexWhere((e) => !e.action);
      if (i >= 0) {
        _pending.removeAt(i);
      } else if (onTap == null) {
        return;
      }
    }
    _pending.add((
      message: message,
      action: onTap != null,
      show: () => _showOverlayNotification(
        message: message,
        type: type,
        label: label,
        bottomOffset: bottomOffset,
        duration: duration,
        oneLine: oneLine,
        onTap: onTap,
        isAxonMode: isAxonMode,
        axonWidth: axonWidth,
        isChatMode: isChatMode,
      ),
    ));
    _next();
  }

  void _next() {
    if (_visible != null || _pending.isEmpty) return;
    if (navigatorKey.currentState?.overlay == null) {
      _pending.clear();
      return;
    }
    final item = _pending.removeAt(0);
    _visible = item.message;
    item.show();
  }

  void showNotification({
    required String message,
    NotificationType type = NotificationType.neutral,
    double bottomOffset = 0.1,
    double fontSize = 0.038,
    bool oneLine = false,
    Duration duration = const Duration(seconds: 3),
    VoidCallback? onTap,
    bool isAxonMode = false,
    double axonWidth = 0.0,
    bool isChatMode = false,
  }) {
    _enqueue(
      message,
      type: type,
      bottomOffset: bottomOffset,

      duration: duration,
      oneLine: oneLine,
      onTap: onTap,
      isAxonMode: isAxonMode,
      axonWidth: axonWidth,
      isChatMode: isChatMode,
    );
  }

  void _showOverlayNotification({
    required String message,
    required NotificationType type,
    required double bottomOffset,
    String? label,
    bool oneLine = false,
    required Duration duration,
    VoidCallback? onTap,
    required bool isAxonMode,
    required double axonWidth,
    required bool isChatMode,
  }) {
    final overlay = navigatorKey.currentState?.overlay;
    if (overlay == null) return;

    final style = _NotificationStyle.fromType(type);

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) {
        final double screenH = MediaQuery.sizeOf(context).height;
        final double screenW = MediaQuery.sizeOf(context).width;

        return Builder(
          builder: (context) {
            // --- POSITIONING LOGIC (Restored from your working code) ---
            double? leftPos;
            double? rightPos;
            double? explicitWidth;
            double bottomPosition;
            double maxWidthConstraint;

            bool centerInAxon = false;

            if (isAxonMode && axonWidth > 0) {
              // --- AXON MODE ---
              // Left = 0, Width = AxonWidth, Right = NULL
              leftPos = 0;
              rightPos = null;
              explicitWidth = axonWidth;

              // Footer Height (~10.5%) + Banner Height
              final double footerHeight = screenH * 0.08;
              bottomPosition = footerHeight * (2 / 3);

              // If the login button or an offer button is present, push notifications higher
              try {
                final isAnonymous = Provider.of<UserProvider>(
                  context,
                  listen: false,
                ).isAnonymous;
                final fundsBackend = Provider.of<FundsBackend>(
                  context,
                  listen: false,
                );
                final hasOfferButton =
                    fundsBackend.hasFreeTrial ||
                    fundsBackend.isSpecialOfferActive;

                if (isAnonymous || hasOfferButton) {
                  bottomPosition = screenH * 0.15;
                  centerInAxon = true;
                }
              } catch (_) {}

              maxWidthConstraint = axonWidth * 0.90;
            } else {
              // --- DEFAULT / CHAT MODE ---
              // Left = 0 AND Right = 0. This forces the container to span the full screen.
              leftPos = 0;
              rightPos = 0;
              explicitWidth = null;

              final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
              double baseOffset;

              if (isChatMode) {
                final double chatInputHeight = screenH * 0.11;
                final double padding = screenH * 0.025;
                baseOffset = chatInputHeight + padding;
              } else {
                baseOffset = bottomOffset * screenH;
              }

              bottomPosition = keyboardInset + baseOffset;
              maxWidthConstraint = screenW * 0.95;
            }

            final media = MediaQuery.of(context);
            final inset = media.viewInsets.bottom + media.padding.bottom;
            bottomPosition =
                (isAxonMode
                        ? bottomPosition + inset
                        : bottomPosition + media.padding.bottom)
                    .clamp(0, screenH * .85)
                    .toDouble();
            return Stack(
              children: [
                Positioned(
                  bottom: bottomPosition,
                  left: leftPos,
                  right: rightPos,
                  width: explicitWidth,
                  child: Align(
                    alignment: (isAxonMode && !centerInAxon)
                        ? Alignment.centerLeft
                        : Alignment.center,
                    child: Padding(
                      padding: (isAxonMode && !centerInAxon)
                          ? const EdgeInsets.only(left: 16.0)
                          : EdgeInsets.zero,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: maxWidthConstraint.clamp(0, 440).toDouble(),
                          maxHeight:
                              (screenH - bottomPosition - media.padding.top - 8)
                                  .clamp(0, screenH)
                                  .toDouble(),
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: _AnimatedNotification(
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
                              _activeNotification = _ActiveNotificationHandle(
                                entry: entry,
                                dismiss: dismissFn,
                                isAxonMode: isAxonMode,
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

  void dismissAxonNotification() {
    if (_activeNotification?.isAxonMode == true) {
      dismissCurrentNotification();
    }
  }
}

class _AnimatedNotification extends StatefulWidget {
  final String message;
  final String? label;
  final Color iconColor;
  final Color backgroundColor;
  final IconData? icon;
  final Color textColor;
  final Duration duration;
  final double fontSize;
  final bool oneLine;
  final void Function(VoidCallback dismiss) registerDismiss;
  final VoidCallback onRemove;
  final VoidCallback onTap;

  const _AnimatedNotification({
    required this.message,
    required this.label,
    required this.iconColor,
    required this.backgroundColor,
    this.icon,
    required this.textColor,
    required this.duration,
    required this.fontSize,
    required this.oneLine,
    required this.registerDismiss,
    required this.onRemove,
    required this.onTap,
  });

  @override
  _AnimatedNotificationState createState() => _AnimatedNotificationState();
}

class _AnimatedNotificationState extends State<_AnimatedNotification>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  Timer? _dismissTimer;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    // Slide up animation (Same as Code 3)
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );

    widget.registerDismiss(dismiss);
    _controller.forward();
    if (widget.label == null ||
        !WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .accessibleNavigation) {
      _dismissTimer = Timer(widget.duration, dismiss);
    }
  }

  void dismiss() {
    if (!mounted || _isDismissing) return;
    _isDismissing = true;
    _dismissTimer?.cancel();

    _controller.reverse().then((_) {
      widget.onRemove();
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // --- STYLING CONSTANTS (From Code 2) ---
    const double borderRadius = 24.0;
    const double gapSize = 10.0;

    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: GestureDetector(
          onTap: widget.label == null ? widget.onTap : dismiss,
          onPanUpdate: (details) {
            if (details.delta.distance > 10) {
              dismiss();
            }
          },
          child: Material(
            color: Colors.transparent,
            elevation: 4.0,
            shadowColor: Colors.black.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(borderRadius),
            child: Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(
                vertical: 12.0,
                horizontal: 16.0,
              ),
              decoration: BoxDecoration(
                color: widget.backgroundColor,
                borderRadius: BorderRadius.circular(borderRadius),
                border: Border.all(color: CortexGlass.line, width: 0.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min, // Wrap content width
                children: [
                  if (widget.icon != null) ...[
                    VertexIcon(
                      widget.icon,
                      color: widget.iconColor,
                      size: CortexDesign.icon,
                    ),
                    const SizedBox(width: gapSize),
                  ],
                  Flexible(
                    child: SingleChildScrollView(
                      primary: false,
                      child: Text(
                        widget.message,
                        style: TextStyle(
                          color: widget.textColor,
                          fontSize: 13.5, // Fixed Style
                          fontWeight: FontWeight.w500, // Fixed Style
                          height: 1.2,
                        ),
                        maxLines: widget.oneLine ? 1 : null,
                        overflow: widget.oneLine ? TextOverflow.ellipsis : null,
                      ),
                    ),
                  ),
                  if (widget.label != null)
                    Flexible(
                      child: TextButton(
                        onPressed: widget.onTap,
                        child: Text(widget.label!),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
