import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_events.dart';
import 'router.dart';
import 'settings/appearance_settings.dart';
import 'theme.dart';

class KoreApp extends ConsumerStatefulWidget {
  const KoreApp({super.key});

  @override
  ConsumerState<KoreApp> createState() => _KoreAppState();
}

class _KoreAppState extends ConsumerState<KoreApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final StreamSubscription<AppEvent> _events;

  @override
  void initState() {
    super.initState();
    _events = ref.read(appEventsProvider).listen(_on);
  }

  @override
  void dispose() {
    unawaited(_events.cancel());
    super.dispose();
  }

  void _on(AppEvent event) => switch (event) {
    OpenResults() => ref.read(routerProvider).go(Routes.results),
    ShowMessage(:final text) =>
      _messenger.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text))),
  };

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Kore',
      scaffoldMessengerKey: _messenger,
      theme: koreTheme(Brightness.light),
      darkTheme: koreTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
