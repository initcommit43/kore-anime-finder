import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/match_view.dart';
import '../router.dart';
import '../widgets/images.dart';
import '../widgets/revealable_image.dart';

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
    required this.meta,
  });

  final int anilistId;
  final MatchView view;
  final String? bannerUrl;

  /// "Airing · Ep 12 in 4 days"; null when nothing is coming up.
  final String? airing;

  /// "ONA · 2026 · テムパル".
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
                        view.title,
                        style: textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 30,
                          height: 1.1,
                          color: colors.onSurface,
                        ),
                      ),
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
                  _RoundButton(
                    tooltip: 'Back',
                    icon: Icons.chevron_left,
                    onPressed: () => context.canPop()
                        ? context.pop()
                        : context.go(Routes.home),
                  ),
                  _RoundButton(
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

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        backgroundColor: colors.surface.withValues(alpha: 0.72),
        foregroundColor: colors.onSurface,
      ),
    );
  }
}
