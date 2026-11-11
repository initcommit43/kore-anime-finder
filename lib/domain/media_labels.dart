import 'media.dart';

/// "TV · 12 episodes · Finished", leaving out whatever AniList doesn't know.
String mediaInfo(Media media) => [
  ?_formats[media.format],
  ?switch (media.episodes) {
    null => null,
    1 => '1 episode',
    final n => '$n episodes',
  },
  ?_statuses[media.status],
].join(' · ');

const _formats = {
  'TV': 'TV',
  'TV_SHORT': 'TV short',
  'MOVIE': 'Movie',
  'SPECIAL': 'Special',
  'OVA': 'OVA',
  'ONA': 'ONA',
  'MUSIC': 'Music video',
};

const _statuses = {
  'FINISHED': 'Finished',
  'RELEASING': 'Airing',
  'NOT_YET_RELEASED': 'Not yet aired',
  'CANCELLED': 'Cancelled',
  'HIATUS': 'On hiatus',
};

/// AniList's HTML description as plain text: line breaks kept, other tags
/// dropped, common entities decoded.
String plainDescription(String html) {
  final text = html
      .replaceAll(RegExp(r'\r?\n'), ' ')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAllMapped(RegExp(r'&(#\d+|[a-z]+);'), (m) {
        final entity = m[1]!;
        if (entity.startsWith('#')) {
          return String.fromCharCode(int.parse(entity.substring(1)));
        }
        return _entities[entity] ?? m[0]!;
      });
  return text
      .replaceAll(RegExp(r' *\n *'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

const _entities = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
  'mdash': '—',
  'ndash': '–',
  'hellip': '…',
};
