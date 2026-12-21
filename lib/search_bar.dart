import 'package:flutter/material.dart';

import 'brand/icon.dart';
import 'glass.dart';

/// Shared search surface. The caller owns the query, focus and filtering.
class CortexSearchBar extends StatelessWidget {
  const CortexSearchBar({
    super.key,
    required this.controller,
    required this.hintText,
    this.focusNode,
    this.onChanged,
    this.onClear,
    this.trailing,
    this.onClose,
  });

  final TextEditingController controller;
  final String hintText;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final Widget? trailing;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final ink = CortexGlass.ink;
    final muted = ink.withValues(alpha: .65);
    final labels = MaterialLocalizations.of(context);
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, minHeight: 48),
        child: GlassSearchSurface(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            style: TextStyle(color: ink, fontSize: 16),
            cursorColor: ink,
            textAlignVertical: TextAlignVertical.center,
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(color: muted),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              prefixIcon: VertexIcon(Icons.search_rounded, color: muted, size: 21),
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (onClose != null || value.text.isNotEmpty)
                      IconButton(
                        tooltip: onClose == null
                            ? labels.deleteButtonTooltip
                            : labels.closeButtonTooltip,
                        icon: VertexIcon(Icons.close, color: ink, size: 20),
                        onPressed: onClose ?? () {
                          controller.clear();
                          if (onClear != null) {
                            onClear!();
                          } else {
                            onChanged?.call('');
                          }
                        },
                      ),
                    if (trailing != null) trailing!,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
