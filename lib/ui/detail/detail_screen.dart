import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/anilist/details.dart';
import '../../data/anilist/media_store.dart';
import '../../domain/detail_labels.dart';
import '../../domain/media.dart';
import '../../domain/media_details.dart';
import '../../domain/title_language.dart';
import '../../search/search_flow.dart';
import '../match_views.dart';
import '../settings/appearance_settings.dart';
import '../widgets/add_to_anilist.dart';
import 'detail_header.dart';
import 'detail_tabs.dart';
import 'screenshot_box.dart';

/// One anime: its Media from the Media store, the extras from AniList, and
/// the viewer's screenshot when the anime is in the current result.
class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({super.key, required this.anilistId});

  final int anilistId;

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  int get anilistId => widget.anilistId;

  DetailTab _tab = DetailTab.info;

  void _lookup() =>
      unawaited(ref.read(mediaStoreProvider.notifier).lookup([anilistId]));

  @override
  void initState() {
    super.initState();
    // Asks again if the search's lookup failed; free when it's known.
    _lookup();
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(matchViewProvider(anilistId));
    final media = ref.watch(
      mediaStoreProvider.select((store) => store.media(anilistId)),
    );
    final detailsValue = ref.watch(mediaDetailsProvider(anilistId));
    final details = detailsValue.value;
    final uploaded = ref.watch(
      searchFlowProvider.select(
        (search) => search is SearchDone ? search.result.uploaded : null,
      ),
    );
    final tabs = tabsFor(details);
    final tab = tabs.contains(_tab) ? _tab : DetailTab.info;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: 48 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DetailHeader(
                anilistId: anilistId,
                view: view,
                bannerUrl: details?.bannerUrl,
                airing: switch (details?.nextAiring) {
                  final next? =>
                    'Airing · ${airingLabel(next, DateTime.now())}',
                  null => null,
                },
                titles: media == null
                    ? (primary: view.title, secondary: null)
                    : detailTitles(
                        ref.watch(titleLanguageProvider),
                        romaji: media.title,
                        english: details?.englishTitle,
                        native: details?.nativeTitle,
                      ),
                meta: media == null ? view.info : detailMeta(media, details),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 48,
                      child: AddToAniListButton(
                        anilistId: anilistId,
                        title: view.title,
                        add: view.add,
                      ),
                    ),
                    if ((view.match, view.position, uploaded) case (
                      final match?,
                      final position?,
                      final Uint8List image,
                    )) ...[
                      const SizedBox(height: 20),
                      ScreenshotBox(
                        image: image,
                        position: position,
                        similarity: match.similarity,
                        similarityLabel: view.similarity ?? '',
                      ),
                    ],
                    const SizedBox(height: 22),
                    if (view.lookup != MediaLookup.found)
                      _Unavailable(view.lookup, onRetry: _lookup)
                    else if (view.synopsis case final synopsis?)
                      _Synopsis(synopsis),
                    if (media != null) ...[
                      const SizedBox(height: 24),
                      if (tabs.length > 1)
                        TabSwitch(
                          tabs: tabs,
                          selected: tab,
                          onSelected: (picked) => setState(() => _tab = picked),
                        ),
                      _tabBody(tab, media, details, detailsValue.hasError),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabBody(
    DetailTab tab,
    Media media,
    MediaDetails? details,
    bool detailsFailed,
  ) => switch ((tab, details)) {
    (DetailTab.people, final details?) => PeopleTab(
      details: details,
      blurred: ref.watch(matchViewProvider(anilistId)).blurred,
    ),
    (DetailTab.related, final details?) => RelatedTab(details: details),
    _ => InfoTab(
      genres: media.genres,
      rows: infoRows(media, details),
      detailsFailed: detailsFailed,
      onRetry: () => ref.invalidate(mediaDetailsProvider(anilistId)),
    ),
  };
}

/// Four lines, with Show more when there's more.
class _Synopsis extends StatefulWidget {
  const _Synopsis(this.text);

  final String text;

  @override
  State<_Synopsis> createState() => _SynopsisState();
}

class _SynopsisState extends State<_Synopsis> {
  static const _lines = 4;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(
      fontSize: 15,
      height: 1.6,
      color: colors.onSurface.withValues(alpha: 0.86),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: _lines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        painter.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              style: style,
              maxLines: _expanded ? null : _lines,
              overflow: _expanded ? null : TextOverflow.ellipsis,
            ),
            if (overflows)
              TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(_expanded ? 'Show less' : 'Show more'),
              ),
          ],
        );
      },
    );
  }
}

/// Instead of the synopsis while there is no Media.
class _Unavailable extends StatelessWidget {
  const _Unavailable(this.lookup, {required this.onRetry});

  final MediaLookup lookup;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (lookup == MediaLookup.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final failed = lookup == MediaLookup.failed;
    return Row(
      children: [
        Icon(
          failed ? Icons.cloud_off : Icons.help_outline,
          size: 18,
          color: colors.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            failed
                ? "Details unavailable: AniList couldn't be reached."
                : 'AniList has no details for this anime.',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ),
        if (failed)
          TextButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    );
  }
}
