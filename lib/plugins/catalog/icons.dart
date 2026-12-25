part of '../catalog.dart';

// Store only public logo bytes, never account data or authentication headers.
class _Logo {
  _Logo(this.bytes, this.vector, this.luminance);
  final double? luminance;
  Color? frame(Color surface) {
    final l = luminance;
    if (l == null) return null;
    final bg = surface.computeLuminance();
    if ((math.max(l, bg) + .05) / (math.min(l, bg) + .05) >= 3) return null;
    final accent = AppColors.action;
    final a = accent.computeLuminance();
    return (math.max(a, bg) + .05) / (math.min(a, bg) + .05) >= 3
        ? accent
        : AppColors.primaryColor.inverted;
  }

  static Future<double?> _sample(Uint8List bytes, bool svgImage) async {
    ui.Image? thumb;
    try {
      if (svgImage) {
        final p = await vg.loadPicture(SvgBytesLoader(bytes), null);
        try {
          final recorder = ui.PictureRecorder();
          ui.Canvas(recorder)
            ..scale(16 / p.size.width, 16 / p.size.height)
            ..drawPicture(p.picture);
          final picture = recorder.endRecording();
          try {
            thumb = await picture.toImage(16, 16);
          } finally {
            picture.dispose();
          }
        } finally {
          p.picture.dispose();
        }
      } else {
        final codec = await ui.instantiateImageCodec(
          bytes,
          targetWidth: 16,
          targetHeight: 16,
        );
        try {
          thumb = (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      }
      final data = await thumb.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      if (data == null) return null;
      var sum = 0.0, count = 0;
      for (int i = 0; i < data.lengthInBytes; i += 4) {
        if (data.getUint8(i + 3) < 128) continue;
        sum += Color.fromARGB(
          255,
          data.getUint8(i),
          data.getUint8(i + 1),
          data.getUint8(i + 2),
        ).computeLuminance();
        count++;
      }
      return count == 0 ? null : sum / count;
    } catch (_) {
      return null;
    } finally {
      thumb?.dispose();
    }
  }

  final Uint8List bytes;
  final bool vector;
  static final _failed = <String>{};
  static final _ready = <String, _Logo>{};
  static final _pending = <String, Future<_Logo?>>{};
  static final _http = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 4),
      receiveTimeout: const Duration(seconds: 5),
    ),
  );
  static Future<_Logo?> load(String url) {
    if (_pending.length >= 160 && !_pending.containsKey(url)) {
      final oldest = _pending.keys.first;
      _pending.remove(oldest);
      _ready.remove(oldest);
      _failed.remove(oldest);
    }
    return _pending.putIfAbsent(url, () async {
      final token = CancelToken();
      final logo = await _read(url, token).timeout(
        const Duration(seconds: 8),
        onTimeout: () {
          token.cancel();
          return null;
        },
      );
      if (_pending.containsKey(url)) {
        if (logo == null) {
          _failed.add(url);
        } else {
          _ready[url] = logo;
        }
      }
      return logo;
    });
  }

  static Future<_Logo?> _read(String url, CancelToken token) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    try {
      final response = await _http.get<ResponseBody>(
        url,
        cancelToken: token,
        options: Options(responseType: ResponseType.stream),
      );
      final data = BytesBuilder(copy: false);
      await for (final chunk in response.data!.stream) {
        if (data.length + chunk.length > 1048576) return null;
        data.add(chunk);
      }
      final bytes = data.takeBytes();
      final vector = utf8
          .decode(bytes.take(512).toList(), allowMalformed: true)
          .contains('<svg');
      if (vector) {
        final loader = SvgBytesLoader(bytes);
        await svg.cache.putIfAbsent(
          loader.cacheKey(null),
          () => loader.loadBytes(null),
        );
      } else {
        final provider = ResizeImage.resizeIfNeeded(
          192,
          null,
          MemoryImage(bytes),
        );
        final stream = provider.resolve(ImageConfiguration.empty);
        final ready = Completer<void>();
        final listener = ImageStreamListener(
          (info, _) {
            info.dispose();
            if (!ready.isCompleted) ready.complete();
          },
          onError: (Object e, StackTrace? st) {
            if (!ready.isCompleted) ready.completeError(e);
          },
        );
        try {
          stream.addListener(listener);
          await ready.future.timeout(const Duration(seconds: 4));
        } finally {
          stream.removeListener(listener);
        }
      }
      return _Logo(bytes, vector, await _sample(bytes, vector));
    } catch (_) {
      return null;
    }
  }

  static Future<void> prepare(Iterable<Plugin> plugins) async {
    for (final plugin in plugins) {
      if (_activityIcons.length >= 160) {
        _activityIcons.remove(_activityIcons.keys.first);
      }
      _activityIcons[plugin.name] = Plugin(
        plugin.slug,
        plugin.name,
        logo: plugin.logo,
      );
    }
    final urls = plugins
        .map((p) => p.logo)
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .toSet();
    // Retry failed icons only on a new catalog request, never on rebuild.
    for (final url in urls) {
      if (_failed.remove(url)) _pending.remove(url);
    }
    await Future.wait(urls.take(6).map(load));
  }
}

// Public branding only. Never retain credentials or connected account IDs.
final _activityIcons = <String, Plugin>{};
Widget pluginActivityIcon(String step) {
  final name = step.substring(7).split(' | ').first;
  return PluginIcon(_activityIcons[name] ?? Plugin('', name), size: 20, inline: true);
}

class PluginIcon extends StatelessWidget {
  const PluginIcon(this.plugin, {super.key, this.size = 40, this.inline = false});
  final bool inline;
  final Plugin plugin;
  final double size;
  // Reopened messages have a display name but no account or logo URL.
  // Resolve common brands offline without refreshing any connections.
  Widget _fallback() {
    if (inline) {
      final name = plugin.name.trim().toLowerCase();
      final brand = switch (name) {
        'github' => FontAwesomeIcons.github,
        'google drive' => FontAwesomeIcons.googleDrive,
        'slack' => FontAwesomeIcons.slack,
        'discord' => FontAwesomeIcons.discord,
        'notion' => FontAwesomeIcons.notion,
        'dropbox' => FontAwesomeIcons.dropbox,
        'figma' => FontAwesomeIcons.figma,
        'jira' => FontAwesomeIcons.jira,
        'trello' => FontAwesomeIcons.trello,
        'youtube' => FontAwesomeIcons.youtube,
        'spotify' => FontAwesomeIcons.spotify,
        _ => null,
      };
      if (brand != null) {
        return Center(child: FaIcon(brand, size: size * .88, color: _ink));
      }
      final icon = switch (name) {
        'gmail' || 'outlook' => Icons.mail_outline,
        'google calendar' => Icons.calendar_month_outlined,
        'google sheets' => Icons.table_chart_outlined,
        'google docs' => Icons.description_outlined,
        _ => Icons.extension_outlined,
      };
      return Icon(icon, size: size * .94, color: _muted);
    }
    return VertexIcon(Icons.extension_outlined, color: _muted, size: size * .56);
  }

  @override
  Widget build(BuildContext context) {
    final url = plugin.logo;
    final fallback = _fallback();
    Widget tile(Widget child, Color? frame) => inline
        ? SizedBox.square(dimension: size, child: child)
        : Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .16),
      decoration: BoxDecoration(
        color: CortexGlass.raised,
        borderRadius: BorderRadius.circular(size * .29),
        border: frame == null ? null : Border.all(color: frame),
      ),
      child: child,
    );
    if (url == null || url.isEmpty) return tile(fallback, null);
    return FutureBuilder<_Logo?>(
      key: ValueKey(url),
      initialData: _Logo._ready[url],
      future: _Logo.load(url),
      builder: (context, result) {
        final image = result.data;
        final child = image == null
            ? fallback
            : image.vector
            ? SvgPicture.memory(
                image.bytes,
                placeholderBuilder: (_) => fallback,
                errorBuilder: (_, _, _) => fallback,
              )
            : Image.memory(
                image.bytes,
                cacheWidth: 192,
                fit: BoxFit.contain,
                frameBuilder: (_, child, frame, _) =>
                    frame == null ? fallback : child,
                errorBuilder: (_, _, _) => fallback,
              );
        return tile(
          AnimatedSwitcher(
            duration: _duration(context),
            child: KeyedSubtree(key: ValueKey(image), child: child),
          ),
          image?.frame(CortexGlass.raised),
        );
      },
    );
  }
}

class _Glass extends StatelessWidget {
  const _Glass(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(CortexDesign.cardRadius);
    return GlassClip(
      radius: corners,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CortexGlass.fill,
          borderRadius: corners,
          border: Border.all(color: CortexGlass.line),
        ),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}
