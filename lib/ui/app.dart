import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_events.dart';
import 'router.dart';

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
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      routerConfig: ref.watch(routerProvider),
    );
  }
}

/// Roboto for body and UI text, Lora for display, headline and large titles.
/// Both are bundled in assets/fonts, so no font is fetched at runtime.
ThemeData _theme(Brightness brightness) {
  final base = ThemeData(
    colorSchemeSeed: Colors.indigo,
    brightness: brightness,
    useMaterial3: true,
    fontFamily: 'Roboto',
  );
  TextStyle? lora(TextStyle? style) => style?.copyWith(fontFamily: 'Lora');
  final text = base.textTheme;
  return base.copyWith(
    textTheme: text.copyWith(
      displayLarge: lora(text.displayLarge),
      displayMedium: lora(text.displayMedium),
      displaySmall: lora(text.displaySmall),
      headlineLarge: lora(text.headlineLarge),
      headlineMedium: lora(text.headlineMedium),
      headlineSmall: lora(text.headlineSmall),
      titleLarge: lora(text.titleLarge),
    ),
  );
}
