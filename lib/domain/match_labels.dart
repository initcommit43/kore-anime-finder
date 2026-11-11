import 'media.dart';
import 'search_outcome.dart';
import 'timestamp.dart';

/// Romaji title from AniList; the trace.moe filename while it's unknown.
String matchTitle(TraceMatch match, Media? media) =>
    media?.title ?? match.filename;

/// "Episode 7 · 12:34", or just the timestamp when there's no episode.
String matchPosition(TraceMatch match) =>
    [?match.episode.label, formatTimestamp(match.from)].join(' · ');

/// "94 %". Rounded down, so a not-sure match never shows "90 %".
String similarityLabel(double similarity) =>
    // The epsilon keeps 0.29 * 100 = 28.999… from showing as 28.
    '${(similarity * 100 + 1e-9).floor()} %';
