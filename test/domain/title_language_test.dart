import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/title_language.dart';

void main() {
  const romaji = 'Shingeki no Kyojin';
  const english = 'Attack on Titan';
  const native = '進撃の巨人';

  DetailTitles titles(
    TitleLanguage language, {
    String? english = english,
    String? native = native,
  }) =>
      detailTitles(language, romaji: romaji, english: english, native: native);

  test('English leads with romaji under it', () {
    expect(titles(TitleLanguage.english), (
      primary: english,
      secondary: romaji,
    ));
  });

  test('romaji leads with Japanese under it', () {
    expect(titles(TitleLanguage.romaji), (primary: romaji, secondary: native));
  });

  test('Japanese leads with romaji under it', () {
    expect(titles(TitleLanguage.native), (primary: native, secondary: romaji));
  });

  test('a missing title gives way to the next in line', () {
    expect(titles(TitleLanguage.english, english: null), (
      primary: romaji,
      secondary: native,
    ));
    expect(titles(TitleLanguage.romaji, native: null), (
      primary: romaji,
      secondary: english,
    ));
    expect(titles(TitleLanguage.native, native: '  '), (
      primary: romaji,
      secondary: english,
    ));
  });

  test('a title equal to the one above is not repeated', () {
    expect(titles(TitleLanguage.english, english: romaji, native: null), (
      primary: romaji,
      secondary: null,
    ));
  });
}
