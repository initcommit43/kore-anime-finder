import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/search_failure.dart';
import '../router.dart';
import '../../search/search_flow.dart';
import '../widgets/failure_card.dart';
import '../widgets/round_icon_button.dart';

/// Opens the system photo picker; null when the user backs out.
typedef PickImage = Future<File?> Function();

final pickImageProvider = Provider<PickImage>(
  (ref) => () async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    return picked == null ? null : File(picked.path);
  },
);

/// The logo and name in the middle; what to do sits at the bottom, in reach
/// of the thumb.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final search = ref.watch(searchFlowProvider);
    final quota = ref.watch(quotaProvider).value;
    final running = search is SearchRunning;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: RoundIconButton(
                            tooltip: 'Settings',
                            icon: Icons.settings_outlined,
                            onPressed: () => context.push(Routes.settings),
                          ),
                        ),
                        const Spacer(),
                        const _Brand(),
                        const Spacer(),
                        const SizedBox(height: 32),
                        if (search is SearchFailed) ...[
                          FailureCard(
                            message: search.message,
                            onRetry: () =>
                                ref.read(searchFlowProvider.notifier).retry(),
                          ),
                          const SizedBox(height: 16),
                        ],
                        SizedBox(
                          height: 56,
                          // An outline, not a fill: the amber tile above is
                          // enough amber for one screen.
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.onSurface,
                              side: BorderSide(
                                color: colors.primaryContainer,
                                width: 2,
                              ),
                              textStyle: theme.textTheme.labelLarge?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: running
                                ? null
                                : () => _pickAndSearch(ref),
                            icon: running
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.photo_library_outlined),
                            label: const Text('Pick from gallery'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Or share a screenshot to Kore from any app.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                        if (quota != null) ...[
                          // Set apart from the share hint: a status line,
                          // not part of what to do.
                          const SizedBox(height: 36),
                          Text(
                            quotaText(
                              quota: quota.quota,
                              quotaUsed: quota.quotaUsed,
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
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

/// The app icon's amber tile over the name and tagline.
class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      children: [
        Image.asset(
          'assets/images/logo_tile.png',
          width: 144,
          height: 144,
          excludeFromSemantics: true,
        ),
        const SizedBox(height: 28),
        Text(
          'Kore',
          style: theme.textTheme.displayMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'What anime is this?',
          style: theme.textTheme.titleMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
