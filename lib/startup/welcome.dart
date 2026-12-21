import 'package:cortex/brand/icon.dart';

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../sheet_motion.dart';
import 'face.dart';
import 'splash.dart';

/// Per-presentation interaction state. No credentials leave the form.
class WelcomeMotion extends ChangeNotifier {
  Expression pose = Expression.idle;
  double caret = .5;
  Timer? _reset;
  void show(Expression next, [double x = .5]) {
    _reset?.cancel();
    pose = next;
    caret = x.clamp(0.0, 1.0);
    notifyListeners();
    if (next == Expression.surprised) {
      _reset = Timer(
        const Duration(milliseconds: 950),
        () => show(Expression.idle),
      );
    }
  }

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }
}

class Welcome extends StatefulWidget {
  const Welcome({
    super.key,
    required this.motion,
    required this.intro,
    required this.invitation,
    required this.form,
    required this.busy,
  });
  final WelcomeMotion motion;
  final String intro, invitation;
  final Widget form;
  final bool busy;
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> with SingleTickerProviderStateMixin {
  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1540),
  );
  bool _started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if ((ModalRoute.of(context) as WelcomeRoute).compact ||
        MediaQuery.disableAnimationsOf(context)) {
      _time.value = 1;
    } else if (!_started) {
      _time.forward();
    }
    _started = true;
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context)! as WelcomeRoute;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final mq = MediaQuery.of(context);
    final keyboard = mq.viewInsets.bottom;
    final screen = mq.size.height;
    final available = math.max(0.0, screen - keyboard - mq.padding.top);
    final collapse = available < 480 && keyboard == 0
        ? 1.0
        : (keyboard / 186).clamp(0.0, 1.0);
    final compact = collapse >= 1;
    final faceSize = lerpDouble(64, 46, collapse)!;
    final header = math.min(
      available * .40,
      lerpDouble(math.max(230.0, available * .31), 68, collapse)!,
    );
    final height = math.max(48.0, available - header);
    final width = math.min(520.0, mq.size.width);
    final top = mq.padding.top;
    final centerY = top + header * lerpDouble(.26, .5, collapse)!;
    final form = Material(
      color: const Color(0xff141416),
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      child: Column(
        children: [
          Semantics(
            button: true,
            label: MaterialLocalizations.of(context).closeButtonLabel,
            onTap: widget.busy ? null : () => Navigator.maybePop(context),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.busy ? null : () => Navigator.maybePop(context),
              child: Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white38,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              primary: false,
              physics: const ClampingScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                22,
                0,
                22,
                math.max(14, mq.padding.bottom),
              ),
              child: AnimatedBuilder(
                animation: _time,
                child: widget.form,
                builder: (_, child) => _reveal(
                  child!,
                  const Interval(
                    .35,
                    .72,
                    curve: Curves.easeOut,
                  ).transform(_time.value),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (route.compact) {
      final h = math.min(available, math.min(640.0, screen * .79));
      return PopScope(
        canPop: !widget.busy,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(bottom: keyboard),
            child: SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0, 1),
                    end: Offset.zero,
                  ).animate(
                    route.animation!.drive(
                      CurveTween(curve: Curves.easeOutCubic),
                    ),
                  ),
              child: GestureDetector(
                onVerticalDragUpdate: (d) => route.drag(d.delta.dy, h),
                onVerticalDragEnd: (d) => route.settle(d.primaryVelocity ?? 0),
                onVerticalDragCancel: () => route.settle(),
                child: SizedBox(width: width, height: h, child: form),
              ),
            ),
          ),
        ),
      );
    }
    final intro = Text(widget.intro, textAlign: TextAlign.center);
    final invitation = Text(widget.invitation, textAlign: TextAlign.center);
    return PopScope(
      canPop: !widget.busy,
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: Listenable.merge([_time, widget.motion, route.animation!]),
          child: form,
          builder: (context, form) {
            double part(double start, double end) => Interval(
              start,
              end,
              curve: Curves.easeOutCubic,
            ).transform(_time.value);
            final t = Interval(
              0,
              .53,
              curve: Curves.easeInOutCubic,
            ).transform(_time.value);
            final a = route.animation!;
            final back = route.arriving && a.status != AnimationStatus.reverse
                ? 1.0
                : a.value;
            final fade = back;
            final side = lerpDouble(120, faceSize, t)!;
            final y = lerpDouble(screen / 2, centerY, t)!;
            final wink = reduced ? 0.0 : part(.50, .56) - part(.58, .69);
            final slide = part(.24, .83);
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: CortexStartupSplash.background.withValues(
                      alpha: fade,
                    ),
                  ),
                ),
                Positioned(
                  top: y - side / 2,
                  left: (mq.size.width - side) / 2,
                  width: side,
                  height: side,
                  child: Opacity(
                    opacity: fade,
                    child: RepaintBoundary(
                      child: WelcomeFace(
                        pose: widget.motion.pose,
                        caret: widget.motion.caret,
                        reveal: part(.2, .69),
                        wink: wink,
                        reduced: reduced,
                      ),
                    ),
                  ),
                ),
                if (!compact && collapse < .65)
                  Positioned(
                    top: top + header * .40,
                    height: header * .50,
                    left: 18,
                    right: 18,
                    child: Opacity(
                      opacity: fade * (1 - collapse / .65),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: width - 48),
                          child: DefaultTextStyle(
                            style: TextStyle(
                              fontSize: mq.size.width < 370 ? 13 : 14.5,
                              height: 1.28,
                              color: Colors.white,
                            ),
                            child: SingleChildScrollView(
                              primary: false,
                              child: Column(
                                children: [
                                  _reveal(intro, part(.36, .71)),
                                  const SizedBox(height: 14),
                                  _reveal(invitation, part(.62, 1)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  key: const ValueKey('welcome-panel'),
                  top: top + header + height * (1 - slide * back),
                  height: height,
                  left: (mq.size.width - width) / 2,
                  width: width,
                  child: GestureDetector(
                    excludeFromSemantics: true,
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragUpdate: (d) => route.drag(d.delta.dy, height),
                    onVerticalDragEnd: (d) =>
                        route.settle(d.primaryVelocity ?? 0),
                    onVerticalDragCancel: () => route.settle(),
                    child: IgnorePointer(
                      ignoring: slide < .85 || route.popGestureInProgress,
                      child: form,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _reveal(Widget child, double p) {
    final blur = 8 * (1 - p);
    return Transform.translate(
      offset: Offset(0, 8 * (1 - p)),
      child: Opacity(
        opacity: p,
        child: ImageFiltered(
          enabled: p < 1,
          imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: child,
        ),
      ),
    );
  }
}

/// Use the actual caret after layout, including selection changes, RTL and
/// horizontal scrolling. Never read the password to animate the face.
class WelcomeFields extends StatefulWidget {
  final String? initialEmail;
  const WelcomeFields({
    this.initialEmail,
    super.key,
    required this.motion,
    required this.emailLabel,
    required this.passwordLabel,
    required this.forgot,
    required this.login,
    required this.submit,
    required this.reset,
    required this.changed,
    required this.error,
    required this.busy,
    required this.invalidEmail,
    required this.emptyPassword,
  });
  final WelcomeMotion motion;
  final String emailLabel,
      passwordLabel,
      forgot,
      login,
      invalidEmail,
      emptyPassword;
  final String? error;
  final bool busy;
  final VoidCallback reset, changed;
  final void Function(String, String) submit;
  @override
  State<WelcomeFields> createState() => _WelcomeFieldsState();
}

class _WelcomeFieldsState extends State<WelcomeFields> {
  final _key = GlobalKey();
  final _email = TextEditingController(), _password = TextEditingController();
  final _mailFocus = FocusNode(), _passFocus = FocusNode();
  bool _hidden = true;
  String? _problem;
  @override
  void initState() {
    super.initState();
    _email.text = widget.initialEmail ?? '';
    _email.addListener(_track);
    _mailFocus.addListener(_track);
    _passFocus.addListener(_track);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _mailFocus.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  void _track() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.busy || widget.motion.pose == Expression.happy) {
        return;
      }
      if (_passFocus.hasFocus) {
        widget.motion.show(Expression.private);
        return;
      }
      if (!_mailFocus.hasFocus) {
        if (widget.motion.pose != Expression.surprised) {
          widget.motion.show(Expression.idle);
        }
        return;
      }
      RenderEditable? found;
      void search(Element e) {
        if (found != null) return;
        if (e is RenderObjectElement && e.renderObject is RenderEditable) {
          found = e.renderObject as RenderEditable;
        } else {
          e.visitChildren(search);
        }
      }

      _key.currentContext?.visitChildElements(search);
      final box = found;
      if (box == null || !box.hasSize || !_email.selection.isValid) return;
      final dx = box.getLocalRectForCaret(_email.selection.extent).center.dx;
      widget.motion.show(Expression.email, dx / math.max(1, box.size.width));
    });
  }

  void _send() {
    if (widget.busy) return;
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    _problem = !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
        ? widget.invalidEmail
        : _password.text.isEmpty
        ? widget.emptyPassword
        : null;
    if (_problem != null) {
      setState(() {});
      widget.motion.show(Expression.surprised);
      return;
    }
    widget.motion.show(Expression.idle);
    widget.submit(email, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    Widget field(bool pass) => TextField(
      key: pass ? null : _key,
      controller: pass ? _password : _email,
      focusNode: pass ? _passFocus : _mailFocus,
      enabled: !widget.busy,
      obscureText: pass && _hidden,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: pass
          ? TextInputType.visiblePassword
          : TextInputType.emailAddress,
      autofillHints: [pass ? AutofillHints.password : AutofillHints.username],
      textInputAction: pass ? TextInputAction.done : TextInputAction.next,
      onSubmitted: (_) {
        if (pass) {
          _send();
        } else {
          _passFocus.requestFocus();
        }
      },
      onChanged: (_) {
        if (_problem != null) setState(() => _problem = null);
        widget.changed();
      },
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xff242426),
        hintText: pass ? widget.passwordLabel : widget.emailLabel,
        hintStyle: const TextStyle(color: Colors.white60),
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        prefixIcon: VertexIcon(
          pass ? Icons.lock_outline : Icons.mail_outline,
          size: 20,
          color: Colors.white70,
        ),
        suffixIcon: pass
            ? IconButton(
                icon: VertexIcon(
                  _hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                ),
                onPressed: () => setState(() => _hidden = !_hidden),
              )
            : null,
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.white10),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.white10),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.white54),
        ),
      ),
    );
    final error = _problem ?? widget.error;
    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: Column(
        children: [
          field(false),
          const SizedBox(height: 10),
          field(true),
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: const TextStyle(color: Color(0xffff9292)),
              ),
            ),
          TextButton(
            onPressed: widget.busy ? null : widget.reset,
            child: Text(widget.forgot),
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
                minimumSize: const Size(0, 46),
                textStyle: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: widget.busy ? null : _send,
              child: Text(widget.login),
            ),
          ),
        ],
      ),
    );
  }
}
