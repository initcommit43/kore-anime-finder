import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/blur.dart';

void main() {
  // isAdult, blur setting on, tapped "Tap to show" -> blurred
  const cases = <(bool?, bool, bool, bool)>[
    (false, true, false, false),
    (false, true, true, false),
    (false, false, false, false),
    (false, false, true, false),
    (true, true, false, true),
    (true, true, true, false),
    (true, false, false, false),
    (true, false, true, false),
    (null, true, false, true),
    (null, true, true, false),
    (null, false, false, false),
    (null, false, true, false),
  ];

  for (final (isAdult, setting, revealed, blurred) in cases) {
    test('isAdult $isAdult, blur setting ${setting ? 'on' : 'off'}, '
        '${revealed ? 'tapped' : 'not tapped'} -> '
        '${blurred ? 'blurred' : 'shown'}', () {
      expect(
        shouldBlur(isAdult: isAdult, blurSetting: setting, revealed: revealed),
        blurred,
      );
    });
  }
}
