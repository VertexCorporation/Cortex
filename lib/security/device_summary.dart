import 'package:cortex/brand/icon.dart';
import 'package:flutter/material.dart';

import '../glass.dart';
import '../settings/widgets/panel.dart';
import 'lock.dart';

/// Device settings only. Never imply account protection from a local lock.
class DeviceSummary extends StatelessWidget {
  const DeviceSummary({
    super.key,
    required this.lockedOnExit,
    required this.privatePreview,
  });
  final int? lockedOnExit;
  final bool privatePreview;

  @override
  Widget build(BuildContext context) {
    final minutes = lockedOnExit;
    final title = minutes == null
        ? securityText(context, 'Uygulama kilidi kapalı', 'App lock is off')
        : minutes == 0
        ? securityText(
            context,
            'Ayrıldığında kilitlenir',
            'Locks when you leave',
          )
        : securityText(
            context,
            '$minutes dakika sonra kilitlenir',
            'Locks after $minutes ${minutes == 1 ? "minute" : "minutes"}',
          );
    final detail = privatePreview
        ? securityText(
            context,
            'Son uygulamalarda sohbetler gizli.',
            'Chats are hidden in recent apps.',
          )
        : securityText(
            context,
            'Son uygulamalarda sohbetler görünebilir.',
            'Chats may appear in recent apps.',
          );
    return SettingGroup([
      Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            VertexIcon(
              minutes == null
                  ? Icons.lock_open_rounded
                  : Icons.lock_outline,
              color: CortexGlass.ink,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: CortexGlass.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    detail,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: CortexGlass.ink.withValues(alpha: .75),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ]);
  }
}
