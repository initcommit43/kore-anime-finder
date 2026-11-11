import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'search/search_flow.dart';

class KoreApp extends ConsumerWidget {
  const KoreApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // Here rather than on Home: searches also start from share and crop retry.
    ref.listen(searchFlowProvider, (_, next) {
      if (next is SearchDone) router.go(Routes.results);
    });
    return MaterialApp.router(
      title: 'Kore',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
