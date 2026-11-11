import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether adult (or not-yet-known) images are blurred. Always on until the
/// Settings switch (ticket 12) makes it changeable and persistent.
final blurAdultProvider = Provider<bool>((ref) => true);
