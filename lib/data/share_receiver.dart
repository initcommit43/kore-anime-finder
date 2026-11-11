import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Images shared to Kore from other apps, from `MainActivity` over the
/// `kore/share` channel. Each arrives as a file in the app cache.
class ShareReceiver {
  ShareReceiver([this._channel = const MethodChannel('kore/share')]);

  final MethodChannel _channel;

  /// Calls [onShare] for the image that launched the app, if any, and for
  /// every image shared while it runs. Call once, when the app is ready.
  Future<void> start(void Function(File image) onShare) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onShare' && call.arguments is String) {
        onShare(File(call.arguments as String));
      }
    });
    try {
      final initial = await _channel.invokeMethod<String>('getInitialShare');
      if (initial != null) onShare(File(initial));
    } on MissingPluginException {
      // No native side (tests, other platforms): nothing can be shared.
    }
  }
}

final shareReceiverProvider = Provider<ShareReceiver>((ref) => ShareReceiver());
