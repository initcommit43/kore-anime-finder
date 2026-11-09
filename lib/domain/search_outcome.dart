import 'episode.dart';

/// One trace.moe search result.
class TraceMatch {
  const TraceMatch({
    required this.anilistId,
    required this.filename,
    required this.episode,
    required this.from,
    required this.similarity,
    required this.imageUrl,
  });

  final int anilistId;
  final String filename;
  final Episode episode;

  /// Position in the episode, in seconds.
  final double from;

  /// 0.0 to 1.0.
  final double similarity;

  /// Preview still. Expires about 300 s after the search.
  final String imageUrl;
}

/// What the result screen shows for one search.
sealed class SearchOutcome {
  const SearchOutcome();
}

class NoMatch extends SearchOutcome {
  const NoMatch();
}

enum Confidence {
  /// Shown as the answer.
  confident,

  /// Shown as "Not sure, possible matches", never as the answer.
  notSure,
}

class Matched extends SearchOutcome {
  const Matched({
    required this.confidence,
    required this.main,
    required this.alternatives,
  });

  final Confidence confidence;
  final TraceMatch main;

  /// Other shows that might be it, best first.
  final List<TraceMatch> alternatives;

  /// Shows [alternative] in the main slot; the current main takes its place
  /// in the row. Confidence stays as classified.
  Matched swap(TraceMatch alternative) => Matched(
    confidence: confidence,
    main: alternative,
    alternatives: [
      for (final m in alternatives) identical(m, alternative) ? main : m,
    ],
  );
}

const maxAlternatives = 3;

/// Similarity from which the top result counts as the answer (PLAN §9 q5:
/// tune against real searches).
const confidentThreshold = 0.90;

SearchOutcome classify(List<TraceMatch> matches) {
  if (matches.isEmpty) return const NoMatch();
  final sorted = [...matches]
    ..sort((a, b) => b.similarity.compareTo(a.similarity));
  final top = sorted.first;
  final seen = {top.anilistId};
  final alternatives = [
    for (final m in sorted.skip(1))
      if (seen.add(m.anilistId)) m,
  ].take(maxAlternatives).toList();
  return Matched(
    confidence: top.similarity >= confidentThreshold
        ? Confidence.confident
        : Confidence.notSure,
    main: top,
    alternatives: alternatives,
  );
}
