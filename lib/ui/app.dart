import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/anilist/login.dart';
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

  Future<void> _onShare(File image) async {
    if (!mounted) return;
    final start = await ref
        .read(searchFlowProvider.notifier)
        .startSearch(image);
    if (start == SearchStart.busy) _showMessage('A search is already running');
  }

  void _showMessage(String text) => _messenger.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    // Here rather than on Home: searches also start from share and crop retry.
    ref.listen(searchFlowProvider, (previous, next) {
      // A swap on Results is SearchDone again; only a new result navigates.
      if (next is SearchDone && previous is! SearchDone) {
        router.go(Routes.results);
      }
    });
    ref.listen(loginProvider, (previous, next) {
      if (next is! LoggedOut) return;
      if (next.rejected && previous is! LoggedOut) {
        _showMessage('Logged out, log in again');
      } else if (next.loginFailed &&
          !(previous is LoggedOut && previous.loginFailed)) {
        _showMessage("Couldn't log in to AniList");
      }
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
