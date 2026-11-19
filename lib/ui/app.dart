import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/share_receiver.dart';
import 'router.dart';
import '../search/search_flow.dart';

class KoreApp extends ConsumerStatefulWidget {
  const KoreApp({super.key});

  @override
  ConsumerState<KoreApp> createState() => _KoreAppState();
}

class _KoreAppState extends ConsumerState<KoreApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(shareReceiverProvider).start(_onShare));
  }

  void _onShare(File image) {
    if (!mounted) return;
    if (ref.read(searchFlowProvider) is SearchRunning) {
      _messenger.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('A search is already running')),
        );
      return;
    }
    unawaited(ref.read(searchFlowProvider.notifier).startSearch(image));
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    // Here rather than on Home: searches also start from share and crop retry.
    ref.listen(searchFlowProvider, (_, next) {
      if (next is SearchDone) router.go(Routes.results);
    });
    return MaterialApp.router(
      title: 'Kore',
      scaffoldMessengerKey: _messenger,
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
