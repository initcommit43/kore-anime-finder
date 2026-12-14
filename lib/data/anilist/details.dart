import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/media_details.dart';
import '../providers.dart';

/// The detail page's extras for one anime, asked for once per session. A
/// failure stays until the page asks again (AniList allows 30 requests a
/// minute, so nothing retries on its own).
final mediaDetailsProvider = FutureProvider.family<MediaDetails, int>(
  (ref, id) => ref.watch(aniListProvider).details(id),
  retry: (_, _) => null,
);
