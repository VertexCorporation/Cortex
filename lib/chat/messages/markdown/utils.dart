import '../tiles/ai/reveal_text.dart';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/design.dart';
import 'package:cortex/app.dart';
import 'package:cortex/fog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/notifications/introvert.dart';

double baseFs(BuildContext context) {
  final view = View.of(context);
  final physicalWidth = view.physicalSize.width;
  final devicePixelRatio = view.devicePixelRatio;
  return (physicalWidth / devicePixelRatio) * 0.044;
}

final RegExp _multlineOpen = RegExp(r'\\begin\{multline');
final RegExp _multlinePair =
    RegExp(r'\\begin\{(multline\*?)\}([\s\S]*?)(?:\\end\{\1\}|$)');
// A row break immediately before \end{multline} would render an empty last
// row once converted (models often emit one, and it is very common while the
// equation is still streaming). \s* tolerates the trailing newline too.
final RegExp _trailingRowBreak = RegExp(r'(?:\s*\\\\)+\s*$');

const _generatedFileOrigin = 'https://executetool-o5h7dmtija-ew.a.run.app';
const _maxGeneratedFileBytes = 64 * 1024 * 1024;

Uri? _resolveGeneratedFileUri(String rawUrl) {
  final raw = Uri.tryParse(rawUrl.trim());
  if (raw == null || raw.userInfo.isNotEmpty || raw.hasFragment ||
      (raw.hasAuthority && !raw.hasScheme)) {
    return null;
  }
  final uri = Uri.parse(_generatedFileOrigin).resolveUri(raw);
  if (uri.scheme != 'https' || uri.origin != _generatedFileOrigin ||
      uri.pathSegments.length < 2 ||
      !const {'file', 'files'}.contains(uri.pathSegments.first) ||
      uri.pathSegments.any((part) => part.isEmpty || part == '..' ||
          part == '.' || part.contains('/') || part.contains('\\'))) {
    return null;
  }
  return uri;
}

Uri? webDestination(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
  return uri;
}

bool isGeneratedFileLink(String url) => _resolveGeneratedFileUri(url) != null;

String _generatedFileName(Uri uri) =>
    uri.pathSegments.last.replaceAll(RegExp(r'[^A-Za-z0-9._()\- ]'), '_');

Future<void> downloadGeneratedFile(
  BuildContext context,
  String rawUrl,
) async {
  final uri = _resolveGeneratedFileUri(rawUrl);
  if (uri == null) return;

  final client = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 20),
    receiveTimeout: const Duration(minutes: 2),
    followRedirects: false,
  ));
  try {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (user == null || token == null || token.isEmpty ||
        FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw StateError('Session changed');
    }
    final headers = {'Authorization': 'Bearer $token'};
    final response = await client.get<ResponseBody>(
      uri.toString(),
      options: Options(
        responseType: ResponseType.stream,
        headers: headers,
        validateStatus: (status) =>
            status != null && status >= 200 && status < 300,
      ),
    );

    if (response.headers.value('content-disposition') == null &&
        response.headers.value(Headers.contentTypeHeader)?.contains('application/json') == true) {
      throw StateError('File unavailable');
    }
    final declared =
        int.tryParse(response.headers.value(Headers.contentLengthHeader) ?? '');
    if (declared != null && declared > _maxGeneratedFileBytes) {
      throw StateError('Generated file is too large.');
    }

    final body = response.data;
    if (body == null) throw StateError('Empty generated file response.');

    final builder = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in body.stream) {
      total += chunk.length;
      if (total > _maxGeneratedFileBytes) {
        throw StateError('Generated file is too large.');
      }
      builder.add(chunk);
    }

    final bytes = builder.takeBytes();
    if (bytes.isEmpty) throw StateError('Generated file is empty.');

    if (!context.mounted || FirebaseAuth.instance.currentUser?.uid != user.uid) return;
    final savedPath = await FilePicker.saveFile(
      dialogTitle: AppLocalizations.of(context)!.download,
      fileName: _generatedFileName(uri),
      bytes: bytes,
    );

    if (savedPath != null && context.mounted) {
      Provider.of<IntrovertNotificationService>(context, listen: false)
          .showNotification(
        message: AppLocalizations.of(context)!.downloadSuccess,
        type: NotificationType.success,
      );
    }
  } catch (_) {
    if (!context.mounted) return;
    Provider.of<IntrovertNotificationService>(context, listen: false)
        .showNotification(
      message: AppLocalizations.of(context)!.anErrorOccurred,
      type: NotificationType.error,
    );
  } finally {
    client.close(force: true);
  }
}

/// Normalizes the amsmath `multline` environment (and its starred form) to
/// something flutter_math_fork 0.7.4 can actually render.
///
/// flutter_math_fork knows the matrix family, `cases`, `aligned`,
/// `alignedat`, `array`/`darray` and `subarray` — but NOT `multline`
/// (`gathered` is literally commented out in its environment table), so a
/// `$$\begin{multline}…\end{multline}$$` block would hit SafeMathTex's
/// literal-source fallback and dump raw LaTeX into the chat.
///
/// `aligned` is the safe approximation: it shares `multline`'s `\\` row
/// semantics and is already exercised by this pipeline, so the body is
/// preserved verbatim. A still-OPEN `multline` (the stream has not sent
/// `\end{multline}` yet, or the response was truncated) is auto-closed at
/// the end of its body so the rows rendered so far appear as math
/// immediately; if the partial body is still unparseable (an unfinished
/// `\frac` etc.) flutter_math's own error handling degrades to the literal
/// source — never a crash.
///
/// Input without `\begin{multline` is returned untouched (same instance on
/// the fast path), so `aligned`, `cases`, matrices and every other
/// environment keep rendering byte-identically.
String normalizeMultiline(String latex) {
  if (!_multlineOpen.hasMatch(latex)) return latex;
  return latex.replaceAllMapped(_multlinePair, (m) {
    var body = m.group(2) ?? '';
    body = body.replaceFirst(_trailingRowBreak, '');
    return '\\begin{aligned}$body\\end{aligned}';
  });
}

class SafeMathTex extends StatefulWidget {
  final String latex;
  final TextStyle textStyle;

  /// `false` (default, `$…$`) — renders inline, flowing with the text.
  /// `true` (`$$…$$`) — standalone block: vertical padding, full width,
  /// and horizontal scroll behind fog edges when the equation overflows.
  final bool display;

  const SafeMathTex({
    required this.latex,
    required this.textStyle,
    this.display = false,
    super.key,
  });

  @override
  State<SafeMathTex> createState() => _SafeMathTexState();
}

class _SafeMathTexState extends State<SafeMathTex> {
  late final bool _animate = context.findAncestorWidgetOfExactType<RevealText>()
          ?.timeline.isSettled == false;

  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // flutter_math_fork renders malformed input through onErrorFallback
    // (literal source text) — the outer catch is belt and braces so a math
    // span can never crash the whole message pipeline.
    Widget content;
    try {
      // multline is normalized (to aligned) before parsing — see
      // [normalizeMultiline]. The fallback keeps showing the ORIGINAL latex
      // the model emitted, so a malformed span degrades to the honest
      // literal source, never a crash.
      content = Math.tex(
        normalizeMultiline(widget.latex),
        textStyle: widget.textStyle,
        onErrorFallback: (_) => Text(widget.latex, style: widget.textStyle),
      );
    } catch (_) {
      content = Text(widget.latex, style: widget.textStyle);
    }

    if (_animate && !MediaQuery.disableAnimationsOf(context)) {
      content = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        builder: (_, value, child) => Opacity(opacity: value, child: child),
        child: content,
      );
    }

    if (!widget.display) {
      // Inline math: sit in the text flow, no scrolling container (a
      // horizontal ScrollView inside a WidgetSpan would greedily take the
      // full line width and break the paragraph layout).
      return content;
    }

    // Display math: wide equations scroll horizontally behind the shared
    // fade-out fog edges (lib/fog.dart), exactly like code blocks. The
    // LayoutBuilder guard keeps this safe even if some future host hands
    // the span unbounded width (a bare SizedBox(infinity) would crash then).
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: LayoutBuilder(builder: (context, constraints) {
        return SizedBox(
          width: constraints.maxWidth.isFinite ? constraints.maxWidth : null,
          child: ScrollFogHorizontal(
            scrollController: _scrollController,
            child: SingleChildScrollView(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              child: content,
            ),
          ),
        );
      }),
    );
  }
}

class MatchRange {
  final int start, end;
  final String text, type;

  MatchRange(
      {required this.start,
      required this.end,
      required this.text,
      required this.type});
}

void openLink(BuildContext context, String urlString) async {
  if (isGeneratedFileLink(urlString)) {
    await downloadGeneratedFile(context, urlString);
    return;
  }
  final uri = Uri.tryParse(urlString);
  if (uri == null) return;
  final l10n = AppLocalizations.of(context)!;
  final warningMessage =
      l10n.openLinkWarningMessage(urlString).replaceAll(r'\n', '\n');

  showCortexSheet(
    context: context,
    builder: (BuildContext sheetContext) {
      return Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SvgPicture.asset(
                  'assets/icons/world.svg',
                  width: CortexDesign.icon,
                  height: CortexDesign.icon,
                  colorFilter: ColorFilter.mode(
                      AppColors.primaryColor.inverted, BlendMode.srcIn),
                ),
                const SizedBox(width: 12),
                Text(
                  l10n.openLinkWarningTitle,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryColor.inverted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              warningMessage,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.primaryColor.inverted,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text(
                    l10n.openLinkCancel,
                    style: TextStyle(
                        color: AppColors.primaryColor.inverted
                            .withValues(alpha: 0.6)),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryColor.inverted,
                    foregroundColor: AppColors.primaryColor,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    Navigator.pop(sheetContext);
                    final success = await launchUrl(uri,
                        mode: LaunchMode.externalApplication);
                    if (!success && context.mounted) {
                      Provider.of<IntrovertNotificationService>(context,
                              listen: false)
                          .showNotification(
                        message: AppLocalizations.of(context)!.anErrorOccurred,
                        type: NotificationType.success,
                      );
                    }
                  },
                  child: Text(l10n.openLinkConfirm),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
