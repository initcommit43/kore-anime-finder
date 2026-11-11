import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/media.dart';
import 'package:kore/domain/media_labels.dart';

Media withInfo({String? format, int? episodes, String? status}) => Media(
  id: 1,
  title: 'T',
  coverUrl: null,
  isAdult: false,
  description: null,
  genres: const [],
  status: status,
  episodes: episodes,
  format: format,
);

void main() {
  group('mediaInfo', () {
    test('format, episodes and status', () {
      expect(
        mediaInfo(withInfo(format: 'TV', episodes: 12, status: 'FINISHED')),
        'TV · 12 episodes · Finished',
      );
    });

    test('one episode, a movie', () {
      expect(
        mediaInfo(withInfo(format: 'MOVIE', episodes: 1, status: 'FINISHED')),
        'Movie · 1 episode · Finished',
      );
    });

    test('airing with unknown episode count leaves it out', () {
      expect(
        mediaInfo(withInfo(format: 'TV', status: 'RELEASING')),
        'TV · Airing',
      );
    });

    test('nothing known is empty', () {
      expect(mediaInfo(withInfo()), '');
    });
  });

  group('plainDescription', () {
    test('<br> becomes a line break, a double one a paragraph', () {
      expect(
        plainDescription('Gold Roger.<br><br>\nExample synopsis.'),
        'Gold Roger.\n\nExample synopsis.',
      );
    });

    test('other tags are dropped, their text kept', () {
      expect(
        plainDescription('<i>Note:</i> a <b>bold</b> <a href="x">link</a>'),
        'Note: a bold link',
      );
    });

    test('entities are decoded', () {
      expect(
        plainDescription(
          'Tom &amp; Jerry &quot;hi&quot; &#039;s&#039; &mdash;',
        ),
        'Tom & Jerry "hi" \'s\' —',
      );
    });

    test('a bare newline is a space, not glued words', () {
      expect(plainDescription('end.\nNext'), 'end. Next');
    });

    test('runs of breaks collapse to one blank line', () {
      expect(plainDescription('a<br><br><br><br>b<br/>'), 'a\n\nb');
    });
  });
}
