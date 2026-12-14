import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/match_view.dart';
import '../../domain/title_language.dart';
import '../router.dart';
import '../widgets/images.dart';
import '../widgets/revealable_image.dart';
import '../widgets/round_icon_button.dart';

/// The banner's height; the cover rises [_coverRise] into it.
const _bannerHeight = 250.0;
const _coverRise = 96.0;
const _coverWidth = 118.0;

/// Banner fading into the page, the cover overlapping it, and the title
/// block beside the cover.
class DetailHeader extends StatelessWidget {
  const DetailHeader({
    super.key,
    required this.anilistId,
    required this.view,
    required this.bannerUrl,
    required this.airing,
    required this.titles,
    required this.meta,
  });

  final int anilistId;
  final MatchView view;
  final String? bannerUrl;

  /// "Airing · Ep 12 in 4 days"; null when nothing is coming up.
  final String? airing;

  /// In the viewer's title language, the next one in line under it.
  final DetailTitles titles;

  /// "ONA · 2026".
  final String meta;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: _bannerHeight,
          child: _Banner(url: bannerUrl, blurred: view.blurred),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            20,
            _bannerHeight - _coverRise,
            20,
            0,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 32,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: _coverWidth,
                    child: AspectRatio(
                      aspectRatio: 2 / 3,
                      child: RevealableImage(
                        anilistId: anilistId,
                        url: view.coverUrl,
                        blurred: view.blurred,
                        compact: true,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (airing case final airing?) ...[
                        _AiringPill(airing),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        titles.primary,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 30,
                          height: 1.1,
                          color: colors.onSurface,
                        ),
                      ),
                      if (titles.secondary case final secondary?) ...[
                        const SizedBox(height: 4),
                        Text(
                          secondary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyLarge?.copyWith(
                            color: colors.onSurface.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          meta,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RoundIconButton(
                    overImage: true,
                    tooltip: 'Back',
                    icon: Icons.chevron_left,
                    onPressed: () => context.canPop()
                        ? context.pop()
                        : context.go(Routes.home),
                  ),
                  RoundIconButton(
                    overImage: true,
                    tooltip: 'Open on AniList',
                    icon: Icons.open_in_new,
                    onPressed: () => launchUrl(
                      Uri.parse('https://anilist.co/anime/$anilistId'),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.url, required this.blurred});

  final String? url;

  /// Follows the cover: an adult show's banner is blurred with it.
  final bool blurred;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final url = this.url;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (url == null)
          ColoredBox(color: colors.surfaceContainerHigh)
        else
          Blur(
            blurred: blurred,
            showLabel: false,
            child: Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) =>
                  ColoredBox(color: colors.surfaceContainerHigh),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 110,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [colors.surface.withValues(alpha: 0), colors.surface],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AiringPill extends StatelessWidget {
  const _AiringPill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Text(
          '● $text',
          style: TextStyle(
            color: colors.onSecondaryContainer,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
