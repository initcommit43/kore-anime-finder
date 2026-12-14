/// Which of an anime's titles the detail page leads with.
enum TitleLanguage {
  english('English'),
  romaji('Japanese (romaji)'),
  native('Japanese');

  const TitleLanguage(this.label);

  final String label;
}

/// The detail page's big title and the smaller one under it.
typedef DetailTitles = ({String primary, String? secondary});

/// Leads with [language] and shows the next one in line under it: romaji
/// under English, Japanese under romaji, romaji under Japanese. A title
/// AniList doesn't have is skipped, and the next in line takes its place.
DetailTitles detailTitles(
  TitleLanguage language, {
  required String romaji,
  String? english,
  String? native,
}) {
  final inLine = switch (language) {
    TitleLanguage.english => [english, romaji, native],
    TitleLanguage.romaji => [romaji, native, english],
    TitleLanguage.native => [native, romaji, english],
  };
  final known = <String>[];
  for (final title in inLine) {
    final trimmed = title?.trim();
    if (trimmed == null || trimmed.isEmpty || known.contains(trimmed)) {
      continue;
    }
    known.add(trimmed);
  }
  return (primary: known.first, secondary: known.length > 1 ? known[1] : null);
}
