import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

class SearchPreview {
  final Uri page;
  final Uri preview;
  final String title;
  final String layout;
  final String? videoId;

  const SearchPreview._(this.page, this.preview, this.title, this.layout, this.videoId);

  static SearchPreview? parse(dynamic row) {
    if (row is! Map || row['media'] is! Map) return null;
    final media = row['media'] as Map;
    Uri? safe(dynamic raw) {
      if (raw is! String || raw.length > 2048) return null;
      final uri = Uri.tryParse(raw);
      if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty ||
          uri.port != 443 || !RegExp(r'^[a-z0-9.-]+\.[a-z]{2,24}$').hasMatch(uri.host) ||
          RegExp(r'\.(local|localhost|internal|home|onion|test)$').hasMatch(uri.host)) {
        return null;
      }
      return uri;
    }

    final page = safe(row['url']);
    final preview = safe(media['preview']);
    if (page == null || preview == null) return null;
    String? id;
    if (media['kind'] == 'video') {
      if (page.host != 'www.youtube.com' || page.path != '/watch') return null;
      id = page.queryParameters['v'];
      if (id == null || !RegExp(r'^[\w-]{11}$').hasMatch(id) ||
          preview.toString() != 'https://i.ytimg.com/vi/$id/hqdefault.jpg') return null;
    } else if (media['kind'] != 'image' ||
        !RegExp(r'^encrypted-tbn[0-9]\.gstatic\.com$').hasMatch(preview.host)) {
      return null;
    }
    final layout = media['layout'];
    final title = row['title'];
    return SearchPreview._(page, preview,
        title is String && title.trim().isNotEmpty ? title : page.host,
        layout == 'left' || layout == 'right' ? layout as String : 'wide', id);
  }
}

class SearchMedia extends StatelessWidget {
  final List<dynamic>? sources;
  const SearchMedia({super.key, this.sources});

  @override
  Widget build(BuildContext context) {
    final items = <Uri, SearchPreview>{};
    for (final row in sources ?? const []) {
      final item = SearchPreview.parse(row);
      if (item != null) items[item.page] = item;
      if (items.length == 3) break;
    }
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(children: [
      for (final item in items.values)
        _Result(item, key: ValueKey((item.page, item.preview))),
    ]);
  }
}

class _Result extends StatelessWidget {
  final SearchPreview item;
  const _Result(this.item, {super.key});

  Future<void> _source(BuildContext context) async {
    try {
      if (await launchUrl(item.page, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Some devices have no browser.
    }
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: SelectableText(item.page.toString())),
      );
    }
  }

  void _open(BuildContext context) {
    final id = item.videoId;
    if (id == null || kIsWeb ||
        ![TargetPlatform.android, TargetPlatform.iOS].contains(defaultTargetPlatform)) {
      _source(context);
      return;
    }
    // Never pass a search-result URL to a script-enabled WebView.
    final embed = Uri.https('www.youtube.com', '/embed/$id', {'playsinline': '1'});
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(onNavigationRequest: (request) {
        if (!request.isMainFrame || request.url == embed.toString()) {
          return NavigationDecision.navigate;
        }
        return NavigationDecision.prevent;
      }))
      ..loadRequest(embed, headers: const {'Referer': 'https://com.vertex.cortex/'});
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              title: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: IconButton(
                icon: const Icon(Icons.open_in_new),
                tooltip: item.page.host,
                onPressed: () => _source(sheet),
              ),
            ),
            SizedBox(
              height: (MediaQuery.sizeOf(sheet).width * 9 / 16).clamp(200.0, 480.0).toDouble(),
              child: WebViewWidget(controller: controller),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Build the whole row on the first decoded frame, including cache hits.
    // Pending images occupy no space and expose no invisible tap targets.
    return Image.network(
      item.preview.toString(),
      fit: BoxFit.cover,
      cacheWidth: 800,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) =>
          _reveal(context, const Icon(Icons.open_in_new)),
      frameBuilder: (_, image, frame, _) => frame == null
          ? const SizedBox.shrink()
          : _reveal(context, image),
    );
  }

  Widget _reveal(BuildContext context, Widget image) {
    final row = Padding(
      padding: const EdgeInsets.only(top: 14),
      child: _card(context, image),
    );
    if (MediaQuery.disableAnimationsOf(context)) return row;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 520),
      child: row,
      builder: (_, t, child) => ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: Curves.easeOutCubic.transform(t),
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                for (var i = 0; i <= 8; i++)
                  Colors.white.withValues(
                    alpha: (t * 2 - i / 8).clamp(0.0, 1.0).toDouble(),
                  ),
              ],
            ).createShader(rect),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, Widget image) {
    final theme = Theme.of(context);
    final caption = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.title, maxLines: 3, overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(item.page.host.replaceFirst('www.', ''), maxLines: 1,
            overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
      ],
    );
    final picture = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: theme.colorScheme.surfaceContainerHighest,
        child: Stack(fit: StackFit.expand, children: [
          image,
          if (item.videoId != null)
            const Center(child: CircleAvatar(backgroundColor: Colors.black54,
              child: Icon(Icons.play_arrow_rounded, color: Colors.white))),
        ]),
      ),
    );
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(context),
        child: LayoutBuilder(builder: (_, bounds) {
          if (item.layout == 'wide') {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AspectRatio(aspectRatio: 16 / 9, child: picture),
              const SizedBox(height: 8),
              caption,
            ]);
          }
          return Row(
            textDirection: item.layout == 'left' ? TextDirection.ltr : TextDirection.rtl,
            children: [
              SizedBox.square(dimension: bounds.maxWidth * .36, child: picture),
              const SizedBox(width: 14),
              Expanded(child: caption),
            ],
          );
        }),
      ),
    );
  }
}
