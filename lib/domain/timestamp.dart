/// Formats a position in an episode (seconds) as `m:ss`, or `h:mm:ss` from
/// one hour up.
String formatTimestamp(double seconds) {
  final total = seconds.floor();
  final h = total ~/ 3600;
  final m = total % 3600 ~/ 60;
  final s = total % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}
