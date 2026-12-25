import '../sources.dart' show Source;
import 'package:cortex/overflow.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/design.dart';
import "package:cortex/app.dart";
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:provider/provider.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/chat/messages/markdown/utils.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/l10n/app_localizations.dart';

class WebSearchSourcesWidget extends StatelessWidget {
  final double scale;
  final List<Source> sources;

  const WebSearchSourcesWidget({
    super.key,
    required this.scale,
    required this.sources,
  });

  @override
  Widget build(BuildContext context) {
    if (sources.isEmpty) return const SizedBox.shrink();

    final ink = AppColors.primaryColor.inverted;
    return Material(
      color: ink.withValues(alpha: .085),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const StadiumBorder(),
        splashFactory: InkRipple.splashFactory,
        splashColor: ink.withValues(alpha: .10),
        highlightColor: ink.withValues(alpha: .045),
        onTap: () => _showSourcesBottomSheet(context),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 10 * scale, vertical: 7 * scale),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _SiteIcon(host: Uri.parse(sources.first.url).host, size: 17 * scale),
              SizedBox(width: 7 * scale),
              Flexible(
                child: Text(
                  AppLocalizations.of(context)?.webSearchSources ?? 'Sources',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13 * scale,
                    color: ink.withValues(alpha: .78),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSourcesBottomSheet(BuildContext context) {
    if (sources.isEmpty) return;

    final ScrollController scrollController = ScrollController();

    showCortexSheet(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(24 * scale)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag Handle
              Padding(
                padding: EdgeInsets.only(top: 12 * scale, bottom: 8 * scale),
                child: Container(
                  width: 40 * scale,
                  height: 4 * scale,
                  decoration: BoxDecoration(
                    color: AppColors.secondaryColor,
                    borderRadius: BorderRadius.circular(2 * scale),
                  ),
                ),
              ),
              // Header
              Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: 20 * scale, vertical: 8 * scale),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppLocalizations.of(context)!.webSearchSources,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 18 * scale,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryColor.inverted,
                      ),
                    ),
                  ],
                ),
              ),
              // List
              Flexible(
                child: ScrollFog(
                  scrollController: scrollController,
                  child: ListView.builder(
                    controller: scrollController,
                    padding: EdgeInsets.symmetric(
                        horizontal: 16 * scale, vertical: 8 * scale),
                    shrinkWrap: true,
                    itemCount: sources.length,
                    itemBuilder: (context, index) {
                      final item = sources[index];
                      final url = item.url;
                      var title = item.title;
                      try {
                        final uri = Uri.parse(url);
                        final host = uri.host;
                        if (title.isEmpty) {
                          title = host.startsWith('www.')
                              ? host.substring(4)
                              : host;
                        }

                        return Padding(
                          padding: EdgeInsets.symmetric(vertical: 4 * scale),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                Navigator.pop(context);
                                openLink(context, url);
                              },
                              borderRadius: BorderRadius.circular(12 * scale),
                              splashColor: AppColors.primaryColor.inverted
                                  .withValues(alpha: 0.1),
                              highlightColor: AppColors.primaryColor.inverted
                                  .withValues(alpha: 0.05),
                              child: Container(
                                  padding: EdgeInsets.all(12 * scale),
                                  decoration: BoxDecoration(
                                    color: Colors.transparent,
                                    border: Border.all(
                                        color: AppColors.border
                                            .withValues(alpha: 0.5)),
                                    borderRadius:
                                        BorderRadius.circular(12 * scale),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 28 * scale,
                                        height: 28 * scale,
                                        decoration: BoxDecoration(
                                          color: AppColors.quaternaryColor,
                                          borderRadius:
                                              BorderRadius.circular(6 * scale),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '${index + 1}',
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 12 * scale,
                                            fontWeight: FontWeight.w600,
                                            color:
                                                AppColors.primaryColor.inverted,
                                          ),
                                        ),
                                      ),
                                      SizedBox(width: 12 * scale),
                                      _SiteIcon(host: host, size: 20 * scale),
                                      SizedBox(width: 12 * scale),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            OverflowText(
                                              text: title,
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                fontSize: 15 * scale,
                                                color: AppColors
                                                    .primaryColor.inverted,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              maxLines: 1,
                                            ),
                                            SizedBox(height: 2 * scale),
                                            OverflowText(
                                              text: host,
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                fontSize: 12 * scale,
                                                color: AppColors
                                                    .primaryColor.inverted
                                                    .withValues(alpha: 0.6),
                                                fontWeight: FontWeight.w400,
                                              ),
                                              maxLines: 1,
                                            ),
                                          ],
                                        ),
                                      ),
                                      VertexIcon(
                                        Icons.arrow_forward_ios,
                                        size: CortexDesign.icon,
                                        color: AppColors.primaryColor.inverted
                                            .withValues(alpha: 0.5),
                                      ),
                                    ],
                                  )),
                            ),
                          ),
                        );
                      } catch (e) {
                        return const SizedBox.shrink();
                      }
                    },
                  ),
                ),
              ),
              SizedBox(
                  height: MediaQuery.of(context).padding.bottom + 8 * scale),
            ],
          ),
        );
      },
    );
  }
}

class _SiteIcon extends StatelessWidget {
  const _SiteIcon({required this.host, required this.size});
  final String host;
  final double size;

  @override
  Widget build(BuildContext context) {
    final globe = SvgPicture.asset(
      'assets/icons/world.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(AppColors.primaryColor.inverted, BlendMode.srcIn),
    );
    // Only pass public hostnames to the existing favicon service, never paths
    // or query strings from potentially private links.
    final online = context.watch<InternetProvider?>()?.isConnected == true;
    if (!online || !RegExp(r'^[a-z0-9.-]+[.][a-z]{2,}$').hasMatch(host) ||
        host.endsWith('.local') || host.endsWith('.internal')) return globe;
    final icon = Uri.https('www.google.com', '/s2/favicons', {'domain': host, 'sz': '64'});
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .25),
      child: Image.network(
        icon.toString(),
        width: size,
        height: size,
        excludeFromSemantics: true,
        frameBuilder: (_, image, frame, _) => frame == null ? globe : image,
        errorBuilder: (_, _, _) => globe,
      ),
    );
  }
}
