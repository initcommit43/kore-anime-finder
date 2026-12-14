import 'package:flutter/material.dart';

/// A 44 pt round icon button. [overImage] makes it translucent, for buttons
/// floating over a banner.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.overImage = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool overImage;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        backgroundColor: overImage
            ? colors.surface.withValues(alpha: 0.72)
            : colors.surfaceContainer,
        foregroundColor: colors.onSurface,
      ),
    );
  }
}
