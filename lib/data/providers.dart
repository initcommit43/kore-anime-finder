import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'anilist/anilist_repository.dart';
import 'tracemoe/tracemoe_repository.dart';

final traceMoeRepositoryProvider = Provider<TraceMoeRepository>(
  (ref) => TraceMoeRepository.create(),
);

/// One instance for the app, so its session cache also serves the detail
/// screen.
final aniListRepositoryProvider = Provider<AniListRepository>(
  (ref) => AniListRepository.create(),
);
