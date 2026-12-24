import 'package:cortex/design.dart';
import 'package:cortex/counted_field.dart';
import 'package:flutter/material.dart';

import '../../brand/icon.dart';

/// Measure at the sheet width before scaling, so fields retain bounded widths.
/// Compact layouts drop the heading before reducing the whole form.
class FixedAuthLayout extends StatelessWidget {
  const FixedAuthLayout({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: box.maxWidth,
          child: _AuthViewport(compact: box.maxHeight < 465, child: child),
        ),
      ),
    ),
  );
}

class ProviderLabel extends StatelessWidget {
  const ProviderLabel(this.icon, this.label, {super.key, this.style});
  final Widget icon;
  final String label;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    textDirection: TextDirection.ltr,
    children: [
      SizedBox.square(dimension: 22, child: Center(child: icon)),
      const SizedBox(width: 8),
      Flexible(child: Text(label, textAlign: TextAlign.center, style: style)),
    ],
  );
}

/// Keep short consent labels on one line. On narrow screens consider every
/// word boundary and allow a second line only when both lines have similar ink.
class ConsentLabel extends StatelessWidget {
  const ConsentLabel(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final style = DefaultTextStyle.of(context).style.copyWith(fontSize: 13);
      final painter = TextPainter(
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      );
      double measure(String value) {
        painter.text = TextSpan(text: value, style: style);
        painter.layout();
        return painter.width;
      }

      final line = label.trim().replaceAll(RegExp(r'\s+'), ' ');
      var display = line;
      if (measure(line) > box.maxWidth &&
          MediaQuery.sizeOf(context).width < 360) {
        var best = .85;
        for (final split in RegExp(' ').allMatches(line)) {
          final a = line.substring(0, split.start);
          final b = line.substring(split.end);
          final x = measure(a);
          final y = measure(b);
          final ratio = x < y ? x / y : y / x;
          if (x <= box.maxWidth && y <= box.maxWidth && ratio >= best) {
            display = '$a\n$b';
            best = ratio;
          }
        }
      }
      painter.dispose();
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          display,
          style: style,
          softWrap: false,
          textAlign: TextAlign.center,
          semanticsLabel: label,
        ),
      );
    },
  );
}

class _AuthViewport extends InheritedWidget {
  const _AuthViewport({required this.compact, required super.child});
  final bool compact;
  @override
  bool updateShouldNotify(_AuthViewport oldWidget) =>
      oldWidget.compact != compact;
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
    final ink = Theme.of(context).colorScheme.onSurface;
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
    final errorBorder = widget.error == null
        ? null
        : OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
          );
    return CountedField(
      controller: widget.controller,
      limit: widget.maxLength,
      reserveCounterSpace: widget.registering && widget.kind == AccountFieldKind.email,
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
          fillColor: Theme.of(context).inputDecorationTheme.fillColor,
          hintText: widget.label,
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
          enabledBorder: errorBorder,
          focusedBorder: errorBorder,
        ),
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
    if (context.dependOnInheritedWidgetOfExactType<_AuthViewport>()?.compact ==
            true ||
        (keyboard > 0 && MediaQuery.sizeOf(context).height - keyboard < 430)) {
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
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: .65),
            fontSize: 15,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 17),
      ],
    );
  }
}
