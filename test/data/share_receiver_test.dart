import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/data/share_receiver.dart';

const channel = MethodChannel('kore/share');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<File> received;
  late int initialCalls;

  /// Native side answering `getInitialShare` with [initial].
  void native({String? initial}) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'getInitialShare') throw MissingPluginException();
      initialCalls++;
      return initial;
    });
  }

  /// Native side pushing a share while the app runs (warm start).
  Future<void> push(String path) => messenger.handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(MethodCall('onShare', path)),
    (_) {},
  );

  setUp(() {
    received = [];
    initialCalls = 0;
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('cold start: the launching image is delivered', () async {
    native(initial: '/cache/shared/a.png');

    await ShareReceiver().start(received.add);

    expect(received.map((f) => f.path), ['/cache/shared/a.png']);
    expect(initialCalls, 1);
  });

  test('a normal launch delivers nothing', () async {
    native();

    await ShareReceiver().start(received.add);

    expect(received, isEmpty);
  });

  test('warm start: pushed images are delivered, in order', () async {
    native();
    await ShareReceiver().start(received.add);

    await push('/cache/shared/b.jpg');
    await push('/cache/shared/c.webp');

    expect(received.map((f) => f.path), [
      '/cache/shared/b.jpg',
      '/cache/shared/c.webp',
    ]);
  });

  test('cold then warm: each image once', () async {
    native(initial: '/cache/shared/a.png');
    await ShareReceiver().start(received.add);
    await push('/cache/shared/b.jpg');

    expect(received.map((f) => f.path), [
      '/cache/shared/a.png',
      '/cache/shared/b.jpg',
    ]);
  });

  test('without a native side it does nothing and does not throw', () async {
    await ShareReceiver().start(received.add);

    expect(received, isEmpty);
  });
}
