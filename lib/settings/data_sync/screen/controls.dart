part of '../screen.dart';

// ============================================================== status card

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sync = context.watch<SyncController>();
    final width = MediaQuery.sizeOf(context).width;
    final locale = Localizations.localeOf(context).toLanguageTag();

    final (label, color, icon) = switch (sync.phase) {
      SyncPhase.disabled => (
        l10n.dataSyncStateDisabled,
        AppColors.quinaryColor,
        Icons.cloud_off,
      ),
      SyncPhase.signedOut => (
        l10n.dataSyncStateSignedOut,
        AppColors.quinaryColor,
        Icons.person_off,
      ),
      SyncPhase.syncing => (
        l10n.dataSyncStateSyncing,
        StoragePalette.chats,
        Icons.sync,
      ),
      SyncPhase.idle => (
        sync.pendingChanges > 0 ? l10n.dataSyncPending(sync.pendingChanges) : l10n.dataSyncStateIdle,
        StoragePalette.documents,
        sync.pendingChanges > 0 ? Icons.cloud_queue : Icons.cloud_done,
      ),
      SyncPhase.waitingForWifi => (
        l10n.dataSyncStateWaitingWifi,
        StoragePalette.images,
        Icons.wifi_off,
      ),
      SyncPhase.offline => (
        l10n.dataSyncStateOffline,
        StoragePalette.images,
        Icons.cloud_queue,
      ),
      SyncPhase.error => (
        switch (sync.lastError) {
          'unauthenticated' => l10n.dataSyncStateSignedOut,
          'unavailable' ||
          'network-request-failed' => l10n.dataSyncNeedsConnection,
          'permission-denied' ||
          'invalid-argument' ||
          'resource-exhausted' ||
          'unauthorized' ||
          'failed-precondition' =>
            '${l10n.dataSyncStateError} (${sync.lastError})',
          _ => l10n.dataSyncStateError,
        },
        StoragePalette.otherMedia,
        Icons.error_outline,
      ),
    };
    final last = sync.lastSuccessAt;
    final lastText = last == null
        ? l10n.dataSyncNever
        : DateFormat.yMMMd(locale).add_Hm().format(last);
    final canSync = sync.enabled && sync.syncChats && !sync.isBusy;

    return CortexSwap(
      child: SettingsGroupedColumn(
        key: ValueKey((sync.phase, canSync, last, sync.enabled)),
        scale: scale,
        children: [
          _Padded(
            scale: scale,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SheetBusy(sync.isBusy),
                Row(
                  children: [
                    VertexIcon(
                      icon,
                      color: color,
                      size: CortexDesign.iconSize(width),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            children: [
                              _RowLabel(l10n.dataSyncStatus, muted: true),
                              _DialogText(
                                '${l10n.dataSyncLastSuccess}: $lastText',
                                muted: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            label,
                            style: TextStyle(
                              color: AppColors.primaryColor.inverted,
                              fontSize: width * 0.04,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (sync.phase == SyncPhase.syncing)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                if (sync.enabled && sync.pendingChanges > 0 && sync.phase != SyncPhase.idle) ...[
                  const SizedBox(height: 8),
                  _DialogText(
                    l10n.dataSyncPending(sync.pendingChanges),
                    muted: true,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          _NavRow(
            title: sync.canCancel ? l10n.cancel : l10n.dataSyncNow,
            icon: sync.canCancel ? Icons.close : Icons.sync,
            enabled: canSync || sync.canCancel,
            onTap: sync.canCancel ? sync.cancelSync : () => unawaited(sync.syncNow(manual: true)),
          ),
        ],
      ),
    );
  }
}

// ================================================================ widgets

class _Description extends StatelessWidget {
  const _Description({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 2, top: 4),
    child: _DialogText(text, muted: true),
  );
}

class _RowLabel extends StatelessWidget {
  const _RowLabel(this.text, {this.muted = false});
  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Text(
      text,
      style: TextStyle(
        color: muted ? AppColors.quinaryColor : AppColors.primaryColor.inverted,
        fontSize: muted ? width * 0.033 : width * 0.041,
        fontWeight: muted ? FontWeight.w400 : FontWeight.w500,
      ),
    );
  }
}

class _Padded extends StatelessWidget {
  const _Padded({required this.child, required this.scale});
  final Widget child;
  final double scale;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: 16 * scale, vertical: 12 * scale),
    child: child,
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final enabled = onChanged != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 16 * (width / 375).clamp(0.85, 1.25),
            vertical: 6,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _RowLabel(title),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      _RowLabel(subtitle!, muted: true),
                    ],
                  ],
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged == null
                    ? null
                    : (v) {
                        HapticFeedback.selectionClick();
                        onChanged!(v);
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.title,
    required this.onTap,
    this.icon,
    this.trailing,
    this.destructive = false,
    this.enabled = true,
  });

  final String title;
  final VoidCallback onTap;
  final IconData? icon;
  final String? trailing;
  final bool destructive;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final scale = (width / 375).clamp(0.85, 1.25).toDouble();
    final color = destructive
        ? Colors.red.shade400
        : AppColors.primaryColor.inverted;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                onTap();
              }
            : null,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 16 * scale,
            vertical: 11 * scale,
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                VertexIcon(
                  icon,
                  color: color,
                  size: CortexDesign.iconSize(width),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontSize: width * 0.041,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    trailing!,
                    style: TextStyle(
                      color: AppColors.quinaryColor,
                      fontSize: width * 0.035,
                    ),
                  ),
                ),
              VertexIcon(
                Icons.arrow_forward_ios,
                color: AppColors.quinaryColor,
                size: CortexDesign.iconSize(width, tier: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CortexDialog extends StatelessWidget {
  const _CortexDialog({
    required this.title,
    required this.body,
    required this.actions,
    this.vertical = false,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: LiquidGlassPanel(
        borderRadius: BorderRadius.circular(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  width * 0.05,
                  width * 0.05,
                  width * 0.05,
                  width * 0.03,
                ),
                child: Text(
                  title,
                  style: TextStyle(
                    color: AppColors.primaryColor.inverted,
                    fontSize: width * 0.046,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: width * 0.05),
                  child: body,
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: vertical
                    ? Column(spacing: 6, children: actions)
                    : Row(
                        spacing: 8,
                        children: [
                          for (final action in actions) Expanded(child: action),
                        ],
                      ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _DialogAction extends StatelessWidget {
  const _DialogAction(
    this.label,
    this.onTap, {
    this.emphasized = false,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool emphasized;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final color = destructive
        ? Colors.red.shade400
        : emphasized
        ? AppColors.senaryColor
        : AppColors.septenaryColor;
    return InkWell(
      splashColor: color.withValues(alpha: .1),
      highlightColor: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(vertical: width * 0.04),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: color,
            fontSize: width * 0.04,
            fontWeight: emphasized ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _DialogHeading extends StatelessWidget {
  const _DialogHeading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.primaryColor.inverted,
          fontSize: width * 0.038,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _DialogText extends StatelessWidget {
  const _DialogText(this.text, {this.muted = false});
  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Text(
      text,
      style: TextStyle(
        color: muted ? AppColors.quinaryColor : AppColors.primaryColor.inverted,
        fontSize: width * 0.035,
        height: 1.4,
      ),
    );
  }
}
