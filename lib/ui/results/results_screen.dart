import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/search_outcome.dart';
import '../router.dart';
import '../../search/search_flow.dart';
import '../widgets/add_to_anilist.dart';
import '../widgets/failure_card.dart';
import '../widgets/images.dart';
import '../match_views.dart';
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
        SearchDone(:final result) => _ResultView(result: result),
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

class _ResultView extends ConsumerWidget {
  const _ResultView({required this.result});

  final SearchResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yourImage = Image.memory(
      result.uploaded,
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
        ...switch (result.outcome) {
          NoMatch() => [const _NoMatch(), _CropButton(result.image)],
          final Matched matched => [
            _Main(matched),
            if (matched.confidence == Confidence.notSure)
              _CropButton(result.image),
            if (matched.alternatives.isNotEmpty) _Alternatives(matched),
          ],
        },
      ],
    );
  }
}

/// Only on "not sure" and "no match"; never a required first step.
class _CropButton extends ConsumerWidget {
  const _CropButton(this.image);

  final File image;

  /// Crops this result's image and searches again through the same path as
  /// any other search. Cancelling leaves the result as it is.
  Future<void> _cropAndRetry(WidgetRef ref) async {
    final crop = ref.read(cropImageProvider);
    final flow = ref.read(searchFlowProvider.notifier);
    final cropped = await crop(image);
    if (cropped != null) await flow.startSearch(cropped);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: OutlinedButton.icon(
      onPressed: () => _cropAndRetry(ref),
      icon: const Icon(Icons.crop),
      label: const Text('Crop and try again'),
    ),
  );
}

class _Main extends ConsumerWidget {
  const _Main(this.matched);

  final Matched matched;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = matched.main.anilistId;
    final view = ref.watch(matchViewProvider(id));
    final confident = matched.confidence == Confidence.confident;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: RevealableImage(
            anilistId: id,
            url: view.stillUrl,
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
                      onPressed: () => context.push(Routes.detail(id)),
                      child: const Text('Details'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AddToAniListButton(
                      anilistId: id,
                      title: view.title,
                      add: view.add,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Alternatives extends ConsumerWidget {
  const _Alternatives(this.matched);

  final Matched matched;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final confident = matched.confidence == Confidence.confident;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
          child: Text(
            confident ? 'Other possible matches' : 'Also possible',
            style: Theme.of(context).textTheme.titleSmall,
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
                anilistId: alternative.anilistId,
                // Swaps even when blurred; revealing happens in the main slot.
                onTap: () =>
                    ref.read(searchFlowProvider.notifier).swap(alternative),
              );
            },
          ),
        ),
      ],
    );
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

class _AlternativeCard extends ConsumerWidget {
  const _AlternativeCard({required this.anilistId, required this.onTap});

  final int anilistId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(matchViewProvider(anilistId));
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
                  child: StillImage(view.stillUrl!, compact: true),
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
