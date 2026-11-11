import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'detail/detail_screen.dart';
import 'home/home_screen.dart';
import 'results/results_screen.dart';
import 'settings/settings_screen.dart';

abstract final class Routes {
  static const home = '/';
  static const results = '/results';
  static const settings = '/settings';

  /// Detail screen for one AniList media id.
  static String detail(int anilistId) => '/detail/$anilistId';
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: Routes.home,
        builder: (context, state) => const HomeScreen(),
        // Nested so going to Results keeps Home underneath for Back.
        routes: [
          GoRoute(
            path: 'results',
            builder: (context, state) => const ResultsScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/detail/:id',
        builder: (context, state) =>
            DetailScreen(anilistId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: Routes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
