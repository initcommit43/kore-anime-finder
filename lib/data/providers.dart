import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'anilist/anilist_repository.dart';
import 'tracemoe/tracemoe_repository.dart';

final traceMoeRepositoryProvider = Provider<TraceMoeRepository>(
  (ref) => TraceMoeRepository.create(),
);

/// Only the Media store talks to it; screens read the store.
final aniListRepositoryProvider = Provider<AniListRepository>(
  (ref) => AniListRepository.create(),
);
