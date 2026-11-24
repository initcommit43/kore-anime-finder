import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/anilist/media_store.dart';
import '../../domain/match_view.dart';
import '../../domain/media.dart';
import '../../domain/media_labels.dart';
import '../../domain/search_outcome.dart';
import '../../search/search_flow.dart';
import '../widgets/add_to_anilist.dart';
import '../widgets/revealable_image.dart';

/// One AniList media, from the Media store.
class DetailScreen extends ConsumerWidget {
  const DetailScreen({super.key, required this.anilistId});

  final int anilistId;

  /// The trace.moe match for this id in the current result, if any.
  TraceMatch? _match(WidgetRef ref) {
    final search = ref.watch(searchFlowProvider);
    if (search is! SearchDone) return null;
    final outcome = search.result.outcome;
    if (outcome is! Matched) return null;
    for (final m in [outcome.main, ...outcome.alternatives]) {
      if (m.anilistId == anilistId) return m;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = ref.watch(mediaStoreProvider).media(anilistId);
    final match = _match(ref);
    final view = MatchViews.watch(ref).forId(anilistId, match);
    return Scaffold(
      appBar: AppBar(title: const Text('Details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 120,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: AspectRatio(
                    aspectRatio: 2 / 3,
                    // Without AniList, the trace.moe still is the only
                    // picture there is.
                    child: RevealableImage(
                      anilistId: anilistId,
                      url: media?.coverUrl ?? match?.imageUrl,
                      blurred: view.blurred,
                      compact: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _Header(media: media, view: view),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AddToAniListButton(
            anilistId: anilistId,
            title: view.title,
            add: view.add,
          ),
          const SizedBox(height: 24),
          if (media == null)
            const _Unavailable()
          else if (media.description case final description?)
            Text(
              plainDescription(description),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.media, required this.view});

  final Media? media;
  final MatchView view;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final media = this.media;
    final info = media == null ? '' : mediaInfo(media);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(view.title, style: textTheme.titleLarge),
        if (info.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(info, style: textTheme.bodyMedium),
        ],
        if (view.positionAndSimilarity case final line?) ...[
          const SizedBox(height: 4),
          Text(line, style: textTheme.bodySmall),
        ],
        if (media != null && media.genres.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final genre in media.genres)
                Chip(
                  label: Text(genre),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.cloud_off, size: 18, color: colors.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            "Details unavailable: AniList couldn't be reached.",
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
