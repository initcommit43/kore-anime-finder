import 'package:flutter/material.dart';

import '../../domain/search_failure.dart';

/// A failed search: the message from [messageFor], with Retry where allowed.
class FailureCard extends StatelessWidget {
  const FailureCard({super.key, required this.message, required this.onRetry});

  final FailureMessage message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              message.text,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onErrorContainer),
            ),
            if (message.canRetry) ...[
              const SizedBox(height: 8),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ],
        ),
      ),
    );
  }
}
