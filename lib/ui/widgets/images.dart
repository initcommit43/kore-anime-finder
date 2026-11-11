import 'dart:ui';

import 'package:flutter/material.dart';

/// Blurs [child] when [blurred]. With [showLabel] it says "Tap to show";
/// what a tap does is up to the caller.
class Blur extends StatelessWidget {
  const Blur({
    super.key,
    required this.blurred,
    required this.child,
    this.showLabel = true,
  });

  final bool blurred;
  final bool showLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!blurred) return child;
    return ClipRect(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: child,
            ),
          ),
          if (showLabel)
            // Shrinks to fit small images such as the detail cover.
            const Padding(
              padding: EdgeInsets.all(8),
              child: FittedBox(fit: BoxFit.scaleDown, child: _Label()),
            )
          else
            const Icon(Icons.visibility_off, color: Colors.white),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.visibility, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text('Tap to show', style: TextStyle(color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

/// A trace.moe preview still. The URL expires about 300 s after the search,
/// so a load error shows a neutral placeholder.
class StillImage extends StatelessWidget {
  const StillImage(this.url, {super.key, this.compact = false});

  final String url;

  /// Thumbnail size: placeholder without text.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stack) =>
          ImagePlaceholder(compact: compact),
      frameBuilder: (context, child, frame, synchronous) =>
          frame == null && !synchronous ? const ImagePlaceholder() : child,
    );
  }
}

class ImagePlaceholder extends StatelessWidget {
  const ImagePlaceholder({super.key, this.compact = true});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: compact
            ? null
            : Text(
                'Preview unavailable',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
      ),
    );
  }
}

/// Shows [image] full screen, zoomable.
void openFullScreen(BuildContext context, Widget image) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
        ),
        body: Center(child: InteractiveViewer(maxScale: 5, child: image)),
      ),
    ),
  );
}
