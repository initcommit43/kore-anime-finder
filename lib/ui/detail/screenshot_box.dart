import 'dart:typed_data';

import 'package:flutter/material.dart';

/// The viewer's own screenshot beside where it was found, and how close the
/// match is. The corners are concentric: the thumbnail's radius is the box's
/// minus the padding between them.
class ScreenshotBox extends StatelessWidget {
  const ScreenshotBox({
    super.key,
    required this.image,
    required this.position,
    required this.similarity,
    required this.similarityLabel,
  });

  final Uint8List image;

  /// "Episode 5 · 12:34".
  final String position;

  /// 0.0 to 1.0.
  final double similarity;

  /// "94 %".
  final String similarityLabel;

  static const _radius = 16.0;
  static const _padding = 8.0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(_radius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(_padding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(_radius - _padding),
                  child: SizedBox(
                    width: 136,
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.memory(
                        image,
                        fit: BoxFit.cover,
                        semanticLabel: 'Your screenshot',
                        errorBuilder: (context, error, stack) =>
                            ColoredBox(color: colors.surfaceContainerHighest),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'YOUR SCREENSHOT',
                        style: TextStyle(
                          color: colors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        position,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w500,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                _padding,
                14,
                _padding,
                _padding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Similarity',
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text(
                        similarityLabel,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 4,
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: FractionallySizedBox(
                      widthFactor: similarity.clamp(0, 1),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
