import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/match_view.dart';
import '../../domain/search_outcome.dart';
import '../router.dart';
import '../../search/search_flow.dart';
import '../widgets/failure_card.dart';
import '../widgets/images.dart';
import '../widgets/revealable_image.dart';
import 'crop.dart';

class ResultsScreen extends ConsumerWidget {
  const ResultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final search = ref.watch(searchFlowProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Result')),
      body: switch (search) {
        // Keyed so a new search starts with no swaps.
        SearchDone(:final result) => _ResultView(
          key: ObjectKey(result),
          result: result,
        ),
        SearchRunning() => const Center(child: CircularProgressIndicator()),
        // A crop retry that failed.
        SearchFailed(:final message) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: FailureCard(
              message: message,
              onRetry: () => ref.read(searchFlowProvider.notifier).retry(),
            ),
          ),
        ),
        SearchIdle() => const SizedBox.shrink(),
      },
    );
  }
}

class _ResultView extends ConsumerStatefulWidget {
  const _ResultView({super.key, required this.result});

  final SearchResult result;

  @override
  ConsumerState<_ResultView> createState() => _ResultViewState();
}

class _ResultViewState extends ConsumerState<_ResultView> {
  late SearchOutcome _outcome = widget.result.outcome;

  /// Read once per build; also used inside lazy list builders.
  late MatchViews _views;

  @override
  Widget build(BuildContext context) {
    _views = MatchViews.watch(ref);
    final yourImage = Image.memory(
      widget.result.uploaded,
      fit: BoxFit.contain,
      semanticLabel: 'Your image',
    );
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _Frame(
          color: Colors.black,
          onTap: () => openFullScreen(context, yourImage),
          child: yourImage,
        ),
        ...switch (_outcome) {
          NoMatch() => [const _NoMatch(), _cropButton()],
          final Matched matched => _matched(matched),
        },
      ],
    );
  }

  /// Only on "not sure" and "no match"; never a required first step.
  Widget _cropButton() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: OutlinedButton.icon(
      onPressed: _cropAndRetry,
      icon: const Icon(Icons.crop),
      label: const Text('Crop and try again'),
    ),
  );

  /// Crops this result's image and searches again through the same path as
  /// any other search. Cancelling leaves the result as it is.
  Future<void> _cropAndRetry() async {
    final crop = ref.read(cropImageProvider);
    final flow = ref.read(searchFlowProvider.notifier);
    final cropped = await crop(widget.result.image);
    if (cropped != null) await flow.startSearch(cropped);
  }

  List<Widget> _matched(Matched matched) {
    final main = matched.main;
    final view = _views.of(main);
    final confident = matched.confidence == Confidence.confident;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    return [
      AspectRatio(
        aspectRatio: 16 / 9,
        child: RevealableImage(
          anilistId: main.anilistId,
          url: main.imageUrl,
          blurred: view.blurred,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!confident) ...[
              Text(
                'Not sure, possible matches',
                style: textTheme.titleSmall?.copyWith(color: colors.tertiary),
              ),
              const SizedBox(height: 4),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    view.title,
                    style: confident
                        ? textTheme.headlineSmall
                        : textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: 12),
                _SimilarityBadge(view.similarity!, confident: confident),
              ],
            ),
            const SizedBox(height: 4),
            Text(view.position!, style: textTheme.titleMedium),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        context.push(Routes.detail(main.anilistId)),
                    child: const Text('Details'),
                  ),
                ),
                const SizedBox(width: 12),
                // Enabled by ticket 16 (or "Open on AniList" if OAuth is cut).
                const Expanded(
                  child: FilledButton(
                    onPressed: null,
                    child: Text('Add to AniList'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      if (!confident) _cropButton(),
      if (matched.alternatives.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
          child: Text(
            confident ? 'Other possible matches' : 'Also possible',
            style: textTheme.titleSmall,
          ),
        ),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: matched.alternatives.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final alternative = matched.alternatives[i];
              return _AlternativeCard(
                match: alternative,
                view: _views.of(alternative),
                // Swaps even when blurred; revealing happens in the main slot.
                onTap: () =>
                    setState(() => _outcome = matched.swap(alternative)),
              );
            },
          ),
        ),
      ],
    ];
  }
}

/// Full width, 16:9, tappable.
class _Frame extends StatelessWidget {
  const _Frame({required this.child, required this.onTap, this.color});

  final Widget child;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: GestureDetector(
        onTap: onTap,
        child: ColoredBox(
          color: color ?? Colors.transparent,
          child: SizedBox.expand(child: child),
        ),
      ),
    );
  }
}

class _SimilarityBadge extends StatelessWidget {
  const _SimilarityBadge(this.similarity, {required this.confident});

  final String similarity;
  final bool confident;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = confident
        ? (colors.primaryContainer, colors.onPrimaryContainer)
        : (colors.tertiaryContainer, colors.onTertiaryContainer);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          similarity,
          style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _AlternativeCard extends StatelessWidget {
  const _AlternativeCard({
    required this.match,
    required this.view,
    required this.onTap,
  });

  final TraceMatch match;
  final MatchView view;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      width: 160,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Blur(
                  blurred: view.blurred,
                  showLabel: false,
                  child: StillImage(match.imageUrl, compact: true),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              view.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium,
            ),
            Text(view.similarity!, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _NoMatch extends StatelessWidget {
  const _NoMatch();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text('No match found', style: textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Screenshots straight from the episode work best: no captions, '
            'borders or edits.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
