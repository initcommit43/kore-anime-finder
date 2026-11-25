import 'package:flutter_test/flutter_test.dart';
import 'package:kore/data/anilist/session.dart';

void main() {
  late AniListSession session;
  late int rejections;

  setUp(() {
    session = AniListSession();
    rejections = 0;
    session.rejections.listen((_) => rejections++);
  });

  test('a mark stays current until someone logs in or out', () {
    final loggedOut = session.mark;
    expect(session.isCurrent(loggedOut), isTrue);

    final loggedIn = session.open('abc');
    expect(session.token, 'abc');
    expect(session.isCurrent(loggedOut), isFalse);
    expect(session.isCurrent(loggedIn), isTrue);

    session.close();
    expect(session.token, isNull);
    expect(session.isCurrent(loggedIn), isFalse);
  });

  test('logging in again as the same viewer still starts over', () {
    final first = session.open('abc');
    session.open('abc');

    expect(session.isCurrent(first), isFalse);
  });

  test('rejecting the current token closes the session and says so', () {
    final mark = session.open('abc');

    session.reject('abc');

    expect(session.token, isNull);
    expect(session.isCurrent(mark), isFalse);
    expect(rejections, 1);
  });

  test('rejecting an earlier token changes nothing', () {
    session.open('old');
    final mark = session.open('new');

    session.reject('old');

    expect(session.token, 'new');
    expect(session.isCurrent(mark), isTrue);
    expect(rejections, 0);
  });
}
