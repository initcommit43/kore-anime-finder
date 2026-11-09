/// The episode a trace.moe match points to.
class Episode {
  const Episode._({this.number, this.label});

  /// Parses trace.moe's `episode` field: a number, a list of numbers, text
  /// (a number or something like "OVA"), or null.
  factory Episode.parse(Object? raw) {
    switch (raw) {
      case null || []:
        return const Episode._();
      case final int n:
        return Episode._(number: n, label: 'Episode $n');
      case final List<Object?> list:
        final numbers = list.cast<int>().toList()..sort();
        final (first, last) = (numbers.first, numbers.last);
        return first == last
            ? Episode._(number: first, label: 'Episode $first')
            : Episode._(number: first, label: 'Episodes $first–$last');
      case final String text:
        final n = int.tryParse(text.trim());
        return n == null
            ? Episode._(label: text)
            : Episode._(number: n, label: 'Episode $n');
      default:
        return const Episode._();
    }
  }

  /// Lowest episode number, used for AniList progress; null when unknown.
  final int? number;

  /// Text for the result headline; null when there's nothing to show.
  final String? label;
}
