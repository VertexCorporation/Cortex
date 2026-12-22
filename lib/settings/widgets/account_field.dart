import 'package:cortex/counted_field.dart';
import 'package:flutter/material.dart';

import '../../brand/icon.dart';

class AccountField extends StatefulWidget {
  const AccountField({
    super.key,
    required this.controller,
    required this.label,
    required this.kind,
    required this.enabled,
    required this.changed,
    this.focusNode,
    this.submit,
    this.maxLength,
    this.registering = false,
    this.lines = 1,
    this.error,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String label;
  final AccountFieldKind kind;
  final bool enabled, registering, autofocus;
  final int lines;
  final String? error;
  final VoidCallback changed;
  final VoidCallback? submit;
  final int? maxLength;

  @override
  State<AccountField> createState() => _AccountFieldState();
}

enum AccountFieldKind { username, email, password, text }

class _AccountFieldState extends State<AccountField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : Colors.black;
    final pass = widget.kind == AccountFieldKind.password;
    final (icon, keyboard, hint) = switch (widget.kind) {
      AccountFieldKind.text => (
        Icons.person_outline,
        widget.lines > 1 ? TextInputType.multiline : TextInputType.text,
        null,
      ),
      AccountFieldKind.username => (
        Icons.alternate_email,
        TextInputType.text,
        AutofillHints.newUsername,
      ),
      AccountFieldKind.email => (
        Icons.mail_outline,
        TextInputType.emailAddress,
        widget.registering ? AutofillHints.email : AutofillHints.username,
      ),
      AccountFieldKind.password => (
        Icons.lock_outline,
        TextInputType.visiblePassword,
        widget.registering ? AutofillHints.newPassword : AutofillHints.password,
      ),
    };
    OutlineInputBorder border(double opacity) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: widget.error == null
            ? ink.withValues(alpha: opacity)
            : Theme.of(context).colorScheme.error,
      ),
    );
    return CountedField(
      controller: widget.controller,
      limit: widget.maxLength,
      child: TextField(
        controller: widget.controller,
        focusNode: widget.focusNode,
        enabled: widget.enabled,
        obscureText: pass && _hidden,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: keyboard,
        autofocus: widget.autofocus,
        minLines: widget.lines,
        maxLines: widget.lines > 1 ? 6 : 1,
        autofillHints: hint == null ? null : [hint],
        maxLength: widget.maxLength,
        textInputAction: widget.lines > 1
            ? TextInputAction.newline
            : pass && widget.submit != null
            ? TextInputAction.done
            : TextInputAction.next,
        onSubmitted: pass && widget.submit != null
            ? (_) => widget.submit?.call()
            : null,
        onChanged: (_) => widget.changed(),
        style: TextStyle(color: ink, fontSize: 15),
        cursorColor: ink,
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: dark ? const Color(0xff242426) : const Color(0xfff2f2f4),
          hintText: widget.label,
          hintStyle: TextStyle(color: ink.withValues(alpha: .60)),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 13,
            horizontal: 12,
          ),
          prefixIcon: widget.kind == AccountFieldKind.text
              ? null
              : VertexIcon(icon, size: 20, color: ink.withValues(alpha: .72)),
          suffixIcon: pass
              ? Semantics(
                  toggled: !_hidden,
                  label: widget.label,
                  child: IconButton(
                    onPressed: widget.enabled
                        ? () => setState(() => _hidden = !_hidden)
                        : null,
                    icon: AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(
                            begin: .65,
                            end: 1,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: VertexIcon(
                        _hidden
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        key: ValueKey(_hidden),
                        color: ink,
                        size: 20,
                      ),
                    ),
                  ),
                )
              : null,
          disabledBorder: border(.10),
          enabledBorder: border(.10),
          focusedBorder: border(.55),
        ),
      ),
    );
  }
}

/// Give the message its own animated height so following controls move with it.
