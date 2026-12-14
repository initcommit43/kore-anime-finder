import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/media.dart';
import 'package:kore/domain/media_details.dart';
import 'package:kore/domain/title_language.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/router.dart';
import 'package:kore/ui/settings/appearance_settings.dart';
import 'package:kore/ui/widgets/images.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes.dart';

Media onePiece({bool isAdult = false}) => Media(
  id: 21,
  title: 'ONE PIECE',
  coverUrl: 'https://img.anili.st/21.jpg',
  isAdult: isAdult,
  description: 'Gold Roger was known as the Pirate King.<br><br>Example.',
  genres: const ['Action', 'Adventure'],
  status: 'RELEASING',
  episodes: null,
  format: 'TV',
);

void main() {
  late FakeAniList aniList;

  /// [failing]: AniList is unreachable during the search; with [recovers] it
  /// is back by the time Details opens.
  Future<void> pumpDetail(
    WidgetTester tester, {
    Media? known,
    bool failing = false,
    bool recovers = true,
    MediaDetails? details,
    bool detailsFailing = false,
    int open = 21,
    TitleLanguage? language,
  }) async {
    SharedPreferences.setMockInitialValues({
      if (language != null) TitleLanguageSetting.key: language.name,
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    aniList = FakeAniList()..failing = failing;
    if (known != null) aniList.known[known.id] = known;
    if (details != null) aniList.extras[details.id] = details;
    aniList.detailsFailing = detailsFailing;
    final traceMoe = FakeTraceMoe();
    final container = ProviderContainer(
      overrides: fakeRepositories(traceMoe, aniList),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KoreApp()),
    );
    await search(container, traceMoe, response([match(21, 0.95)]));
    await tester.pumpAndSettle();
    if (recovers) aniList.failing = false;
    container.read(routerProvider).go(Routes.detail(open));
    await tester.pumpAndSettle();
  }

  testWidgets('shows title, info, genres and plain synopsis', (tester) async {
    await pumpDetail(tester, known: onePiece());

    expect(find.text('ONE PIECE'), findsOneWidget);
    expect(find.text('TV'), findsWidgets);
    expect(find.text('Episode 7 · 12:34'), findsOneWidget);
    expect(find.text('95 %'), findsOneWidget);
    expect(find.text('YOUR SCREENSHOT'), findsOneWidget);
    expect(find.text('Action'), findsOneWidget);
    expect(find.text('Adventure'), findsOneWidget);
    expect(
      find.text('Gold Roger was known as the Pirate King.\n\nExample.'),
      findsOneWidget,
    );
    expect(find.text('Tap to show'), findsNothing);
    expect(find.text('Add to AniList'), findsOneWidget);
    expect(aniList.lookedUp, hasLength(1), reason: 'only the search asked');
    expect(aniList.detailsAsked, [21]);
  });

  testWidgets('adult: cover blurred until tapped', (tester) async {
    await pumpDetail(tester, known: onePiece(isAdult: true));

    expect(find.text('ONE PIECE'), findsOneWidget);
    expect(find.text('Tap to show'), findsOneWidget);

    await tester.tap(find.text('Tap to show'));
    await tester.pumpAndSettle();
    expect(find.text('Tap to show'), findsNothing);
  });

  testWidgets('AniList doesn\'t know it: a note instead of the synopsis', (
    tester,
  ) async {
    await pumpDetail(tester);

    expect(find.text('show-21.mkv'), findsOneWidget);
    expect(find.text('AniList has no details for this anime.'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('AniList unreachable during the search: Details asks again', (
    tester,
  ) async {
    await pumpDetail(tester, known: onePiece(), failing: true);

    expect(aniList.lookedUp, hasLength(2));
    expect(find.text('ONE PIECE'), findsOneWidget);
  });

  testWidgets('still unreachable: Try again asks once more', (tester) async {
    await pumpDetail(tester, known: onePiece(), failing: true, recovers: false);

    expect(
      find.text("Details unavailable: AniList couldn't be reached."),
      findsOneWidget,
    );

    aniList.failing = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('ONE PIECE'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  const extras = MediaDetails(
    id: 21,
    bannerUrl: 'https://img.anili.st/banner/21.jpg',
    nativeTitle: 'ワンピース',
    seasonYear: 1999,
    duration: 24,
    studios: ['Studio One'],
    characters: [
      Character(
        person: Person(name: 'Captain One'),
        role: 'MAIN',
        voiceActor: Person(name: 'Voice One'),
      ),
    ],
    staff: [
      StaffMember(
        person: Person(name: 'Author One'),
        role: 'Creator',
      ),
    ],
    relations: [
      RelatedAnime(
        id: 459,
        title: 'The Movie',
        isAdult: false,
        format: 'MOVIE',
        relation: 'SIDE_STORY',
      ),
    ],
  );

  Finder blurred() => find.byWidgetPredicate((w) => w is Blur && w.blurred);

  testWidgets(
    'extras: Japanese title under romaji, airing pill and info rows',
    (tester) async {
      await pumpDetail(
        tester,
        known: onePiece(),
        details: MediaDetails(
          id: 21,
          nativeTitle: 'ワンピース',
          seasonYear: 1999,
          duration: 24,
          studios: const ['Studio One'],
          nextAiring: NextAiring(
            episode: 1160,
            airingAt: DateTime.now().add(const Duration(days: 4, hours: 1)),
          ),
        ),
      );

      expect(find.text('TV · 1999'), findsOneWidget);
      expect(find.text('ワンピース'), findsOneWidget);
      expect(find.text('● Airing · Ep 1160 in 4 days'), findsOneWidget);
      expect(find.text('24 min'), findsOneWidget);
      expect(find.text('Studio One'), findsOneWidget);
    },
  );

  testWidgets('English leads when picked, romaji under it', (tester) async {
    await pumpDetail(
      tester,
      known: onePiece(),
      language: TitleLanguage.english,
      details: const MediaDetails(
        id: 21,
        nativeTitle: 'ワンピース',
        englishTitle: 'One Piece (English)',
      ),
    );

    expect(find.text('One Piece (English)'), findsOneWidget);
    expect(find.text('ONE PIECE'), findsOneWidget);
    expect(find.text('ワンピース'), findsNothing);
  });

  testWidgets('People: characters with voice actors, then staff', (
    tester,
  ) async {
    await pumpDetail(tester, known: onePiece(), details: extras);

    expect(find.text('Captain One'), findsNothing, reason: 'Info comes first');
    await tester.ensureVisible(find.text('People'));
    await tester.tap(find.text('People'));
    await tester.pumpAndSettle();

    expect(find.text('Captain One'), findsOneWidget);
    expect(find.text('Main'), findsOneWidget);
    expect(find.text('Voice One'), findsOneWidget);
    expect(find.text('Author One'), findsOneWidget);
  });

  testWidgets('Related: a tap opens that anime', (tester) async {
    await pumpDetail(tester, known: onePiece(), details: extras);
    aniList.known[459] = media(459);

    await tester.ensureVisible(find.text('Related'));
    await tester.tap(find.text('Related'));
    await tester.pumpAndSettle();
    expect(find.text('Side story · Movie'), findsOneWidget);

    await tester.ensureVisible(find.text('The Movie'));
    await tester.tap(find.text('The Movie'));
    await tester.pumpAndSettle();

    expect(find.text('Show 459'), findsOneWidget);
    expect(aniList.detailsAsked, [21, 459]);
    expect(
      find.text('YOUR SCREENSHOT'),
      findsNothing,
      reason: 'that anime is not in the result',
    );
  });

  testWidgets('no tab switch without People or Related', (tester) async {
    await pumpDetail(tester, known: onePiece());

    expect(find.text('Info'), findsNothing);
    expect(find.text('People'), findsNothing);
    expect(find.text('Related'), findsNothing);
  });

  testWidgets('adult: the banner is blurred with the cover', (tester) async {
    await pumpDetail(tester, known: onePiece(isAdult: true), details: extras);

    expect(blurred(), findsNWidgets(2));

    await tester.tap(find.text('Tap to show'));
    await tester.pumpAndSettle();
    expect(blurred(), findsNothing);
  });

  testWidgets('extras failing: the Media rows stay, Try again asks again', (
    tester,
  ) async {
    await pumpDetail(tester, known: onePiece(), detailsFailing: true);

    expect(find.text('ONE PIECE'), findsOneWidget);
    expect(find.text("More details couldn't be loaded."), findsOneWidget);

    aniList
      ..detailsFailing = false
      ..extras[21] = extras;
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text("More details couldn't be loaded."), findsNothing);
    expect(find.text('24 min'), findsOneWidget);
    expect(aniList.detailsAsked, [21, 21]);
  });
}
