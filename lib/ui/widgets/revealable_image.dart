import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../match_views.dart';
import 'images.dart';

/// Blurred: a tap reveals
/// [anilistId]. Clear: a tap opens it full screen. No [url]: a placeholder.
class RevealableImage extends ConsumerWidget {
  const RevealableImage({
    super.key,
    required this.anilistId,
    required this.url,
    required this.blurred,
    this.compact = false,
  });

  final int anilistId;
  final String? url;
  final bool blurred;

  /// Thumbnail size: placeholder without text.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = this.url;
    if (url == null) return ImagePlaceholder(compact: compact);
    return GestureDetector(
      onTap: blurred
          ? () => ref.read(revealedProvider.notifier).reveal(anilistId)
          : () => openFullScreen(context, StillImage(url)),
      child: Blur(
        blurred: blurred,
        child: StillImage(url, compact: compact),
      ),
    );
  }
}
