import 'package:cortex/design.dart';
import 'package:flutter/material.dart';

import '../../brand/icon.dart';

/// Fit the form as a unit after the surrounding panel has compacted for the IME.
/// Keep a finite layout width so text can wrap before the scale-down fallback.
class FixedAuthLayout extends StatelessWidget {
  const FixedAuthLayout({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.topCenter,
      child: SizedBox(width: box.maxWidth, child: child),
    ),
  );
}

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
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String label;
  final AccountFieldKind kind;
  final bool enabled, registering;
  final VoidCallback changed;
  final VoidCallback? submit;
  final int? maxLength;

  @override
  State<AccountField> createState() => _AccountFieldState();
}

enum AccountFieldKind { username, email, password }

class _AccountFieldState extends State<AccountField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : Colors.black;
    final pass = widget.kind == AccountFieldKind.password;
    final (icon, keyboard, hint) = switch (widget.kind) {
      AccountFieldKind.username => (
        Icons.alternate_email, TextInputType.text, AutofillHints.newUsername,
      ),
      AccountFieldKind.email => (
        Icons.mail_outline, TextInputType.emailAddress,
        widget.registering ? AutofillHints.email : AutofillHints.username,
      ),
      AccountFieldKind.password => (
        Icons.lock_outline, TextInputType.visiblePassword,
        widget.registering ? AutofillHints.newPassword : AutofillHints.password,
      ),
    };
    OutlineInputBorder border(double opacity) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: ink.withValues(alpha: opacity)),
    );
    return TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      obscureText: pass && _hidden,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: keyboard,
      autofillHints: [hint],
      maxLength: widget.maxLength,
      textInputAction: pass ? TextInputAction.done : TextInputAction.next,
      onSubmitted: pass ? (_) => widget.submit?.call() : null,
      onChanged: (_) => widget.changed(),
      style: TextStyle(color: ink, fontSize: 15),
      cursorColor: ink,
      decoration: InputDecoration(
        counterText: '',
        filled: true,
        fillColor: dark ? const Color(0xff242426) : const Color(0xfff2f2f4),
        hintText: widget.label,
        hintStyle: TextStyle(color: ink.withValues(alpha: .60)),
        contentPadding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
        prefixIcon: VertexIcon(icon, size: 20, color: ink.withValues(alpha: .72)),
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
                        scale: Tween<double>(begin: .65, end: 1).animate(animation),
                        child: child,
                      ),
                    ),
                    child: VertexIcon(
                      _hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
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
    );
  }
}

/// Give the message its own animated height so following controls move with it.
class AccountError extends StatelessWidget {
  const AccountError(this.message, {super.key});
  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = message?.trim() ?? '';
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => SizeTransition(
        sizeFactor: animation,
        alignment: Alignment.topCenter,
        child: FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -.35),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
      ),
      child: text.isEmpty
          ? const SizedBox.shrink()
          : Semantics(
              key: ValueKey(text),
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xffff9292)
                        : const Color(0xffac2323),
                  ),
                ),
              ),
            ),
    );
  }
}

class AccountSubmit extends StatelessWidget {
  const AccountSubmit(this.label, this.onPressed, {super.key});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: dark ? Colors.white : Colors.black,
          foregroundColor: dark ? Colors.black : Colors.white,
          minimumSize: const Size(0, 46),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        onPressed: onPressed,
        child: Text(label),
      ),
    );
  }
}

class AccountHeading extends StatelessWidget {
  const AccountHeading(this.title, this.subtitle, {super.key});
  final String title, subtitle;

  @override
  Widget build(BuildContext context) {
    final keyboard = KeyboardInset.heightOf(context);
    if (keyboard > 0 && MediaQuery.sizeOf(context).height - keyboard < 430) {
      return const SizedBox(height: 4);
    }
    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.bold,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .65),
            fontSize: 15,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 17),
      ],
    );
  }
}
