import 'package:flutter/material.dart';

/// Equal-width actions for compact confirmation and edit dialogs.
class CortexDialogActions extends StatelessWidget {
  const CortexDialogActions({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
    child: Row(
      children: [
        for (final (index, action) in children.indexed) ...[
          if (index > 0) const SizedBox(width: 4),
          if (action is Expanded)
            Expanded(
              flex: action.flex,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: action.child,
              ),
            )
          else
            action,
        ],
      ],
    ),
  );
}
