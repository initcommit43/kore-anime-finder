import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/search_failure.dart';
import '../router.dart';
import '../search/search_flow.dart';

/// Opens the system photo picker; null when the user backs out.
typedef PickImage = Future<File?> Function();

final pickImageProvider = Provider<PickImage>(
  (ref) => () async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    return picked == null ? null : File(picked.path);
  },
);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final search = ref.watch(searchFlowProvider);
    final quota = ref.watch(quotaProvider).value;
    final running = search is SearchRunning;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: () => context.push(Routes.settings),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Kore', style: textTheme.displayMedium),
              const SizedBox(height: 8),
              Text('これ: what anime is this?', style: textTheme.titleMedium),
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: running ? null : () => _pickAndSearch(ref),
                icon: running
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.photo_library),
                label: const Text('Pick from gallery'),
              ),
              const SizedBox(height: 16),
              if (quota != null)
                Text(
                  quotaText(quota: quota.quota, quotaUsed: quota.quotaUsed),
                  style: textTheme.bodySmall,
                ),
              if (search is SearchFailed) ...[
                const SizedBox(height: 24),
                _FailureCard(
                  message: search.message,
                  onRetry: () => ref.read(searchFlowProvider.notifier).retry(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndSearch(WidgetRef ref) async {
    final pick = ref.read(pickImageProvider);
    final flow = ref.read(searchFlowProvider.notifier);
    final image = await pick();
    if (image != null) await flow.startSearch(image);
  }
}

class _FailureCard extends StatelessWidget {
  const _FailureCard({required this.message, required this.onRetry});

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
