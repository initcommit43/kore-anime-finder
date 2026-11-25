import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/anilist/media_store.dart';
import '../../domain/match_view.dart';
import '../../domain/media.dart';
import '../match_views.dart';
import '../widgets/add_to_anilist.dart';
import '../widgets/revealable_image.dart';

/// One AniList media, from the Media store.
class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({super.key, required this.anilistId});

  final int anilistId;

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  int get anilistId => widget.anilistId;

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
                    child: RevealableImage(
                      anilistId: anilistId,
                      url: view.coverUrl,
                      blurred: view.blurred,
                      compact: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(child: _Header(view)),
            ],
          ),
          const SizedBox(height: 16),
          AddToAniListButton(
            anilistId: anilistId,
            title: view.title,
            add: view.add,
          ),
          const SizedBox(height: 24),
          if (view.lookup != MediaLookup.found)
            _Unavailable(view.lookup, onRetry: _lookup)
          else if (view.synopsis case final synopsis?)
            Text(synopsis, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.view);

  final MatchView view;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(view.title, style: textTheme.titleLarge),
        if (view.info.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(view.info, style: textTheme.bodyMedium),
        ],
        if (view.positionAndSimilarity case final line?) ...[
          const SizedBox(height: 4),
          Text(line, style: textTheme.bodySmall),
        ],
        if (view.genres.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final genre in view.genres)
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
