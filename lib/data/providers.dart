import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'anilist/anilist.dart';
import 'anilist/anilist_repository.dart';
import 'anilist/login.dart';
import 'tracemoe/tracemoe_repository.dart';

final traceMoeRepositoryProvider = Provider<TraceMoeRepository>(
  (ref) => TraceMoeRepository.create(),
);

final aniListDioProvider = Provider<Dio>(
  (ref) => AniListRepository.createDio(),
);

final aniListProvider = Provider<AniList>(
  (ref) => AniListRepository(
    ref.watch(aniListDioProvider),
    token: () => ref.read(loginProvider.notifier).token,
    onRejected: (token) => ref.read(loginProvider.notifier).rejected(token),
  ),
);
