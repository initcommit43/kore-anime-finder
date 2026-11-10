/// Whether a still or cover is blurred. Only images are blurred; title,
/// episode and similarity are always shown.
///
/// [isAdult] is null while unknown (AniList loading or unreachable), and then
/// the image stays blurred: fail closed. [blurSetting] is the Settings switch;
/// [revealed] means the user tapped "Tap to show" on this item.
bool shouldBlur({
  required bool? isAdult,
  required bool blurSetting,
  required bool revealed,
}) => isAdult != false && blurSetting && !revealed;
