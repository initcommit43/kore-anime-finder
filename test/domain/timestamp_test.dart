import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/timestamp.dart';

void main() {
  group('formatTimestamp', () {
    test('minutes and seconds, fractions dropped', () {
      expect(formatTimestamp(754.6), '12:34');
    });

    test('under ten minutes has no leading zero', () {
      expect(formatTimestamp(65), '1:05');
    });

    test('an hour or more (movies) shows hours', () {
      expect(formatTimestamp(3600), '1:00:00');
      expect(formatTimestamp(5025.2), '1:23:45');
    });
  });
}
