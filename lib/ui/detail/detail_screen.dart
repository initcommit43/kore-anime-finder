import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/anilist/media_store.dart';
import '../../domain/blur.dart';
import '../../domain/match_labels.dart';
import '../../domain/media.dart';
import '../../domain/media_labels.dart';
import '../../domain/search_outcome.dart';
import '../../search/search_flow.dart';
import '../settings/blur_setting.dart';
import '../widgets/images.dart';

/// One AniList media, from the Media store: no request of its own.
class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({super.key, required this.anilistId});

  final int anilistId;

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  bool _revealed = false;

  /// The trace.moe match for this id in the current result, if any.
  TraceMatch? _match() {
    final search = ref.watch(searchFlowProvider);
    if (search is! SearchDone) return null;
    final outcome = search.result.outcome;
    if (outcome is! Matched) return null;
    for (final m in [outcome.main, ...outcome.alternatives]) {
      if (m.anilistId == widget.anilistId) return m;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final media = ref.watch(
      mediaStoreProvider.select((store) => store.media(widget.anilistId)),
    );
    final match = _match();
    final blurred = shouldBlur(
      isAdult: media?.isAdult,
      blurSetting: ref.watch(blurAdultProvider),
      revealed: _revealed,
    );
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
                    child: _Cover(
                      media: media,
                      match: match,
                      blurred: blurred,
                      onReveal: () => setState(() => _revealed = true),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _Header(media: media, match: match),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Enabled by ticket 16 (or "Open on AniList" if OAuth is cut).
          const FilledButton(onPressed: null, child: Text('Add to AniList')),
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

class _Cover extends StatelessWidget {
  const _Cover({
    required this.media,
    required this.match,
    required this.blurred,
    required this.onReveal,
  });

  final Media? media;
  final TraceMatch? match;
  final bool blurred;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    // Without AniList, the trace.moe still is the only picture there is.
    final url = media?.coverUrl ?? match?.imageUrl;
    final image = url == null
        ? const ImagePlaceholder()
        : StillImage(url, compact: true);
    return GestureDetector(
      onTap: blurred
          ? onReveal
          : url == null
          ? null
          : () => openFullScreen(context, StillImage(url)),
      child: Blur(blurred: blurred, child: image),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.media, required this.match});

  final Media? media;
  final TraceMatch? match;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final media = this.media;
    final match = this.match;
    final info = media == null ? '' : mediaInfo(media);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          match == null
              ? media?.title ?? 'Unknown anime'
              : matchTitle(match, media),
          style: textTheme.titleLarge,
        ),
        if (info.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(info, style: textTheme.bodyMedium),
        ],
        if (match != null) ...[
          const SizedBox(height: 4),
          Text(
            '${matchPosition(match)} · ${similarityLabel(match.similarity)}',
            style: textTheme.bodySmall,
          ),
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
