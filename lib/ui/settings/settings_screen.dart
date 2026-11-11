import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'blur_setting.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blur = ref.watch(blurAdultProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          // The AniList login row goes here (ticket 15).
          SwitchListTile(
            title: const Text('Blur adult images'),
            subtitle: const Text(
              'Stills and covers of adult titles stay blurred until you tap '
              'them',
            ),
            value: blur,
            onChanged: (value) =>
                ref.read(blurAdultProvider.notifier).set(value),
          ),
          const Divider(),
          const _Credits(),
        ],
      ),
    );
  }
}

class _Credits extends StatefulWidget {
  const _Credits();

  @override
  State<_Credits> createState() => _CreditsState();
}

class _CreditsState extends State<_Credits> {
  late final _links = [
    for (final url in ['https://trace.moe', 'https://anilist.co'])
      TapGestureRecognizer()..onTap = () => _open(url),
  ];

  @override
  void dispose() {
    for (final link in _links) {
      link.dispose();
    }
    super.dispose();
  }

  static Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final link = base?.copyWith(
      color: theme.colorScheme.primary,
      decoration: TextDecoration.underline,
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text.rich(
        TextSpan(
          style: base,
          children: [
            const TextSpan(text: 'Scene search by '),
            TextSpan(text: 'trace.moe', style: link, recognizer: _links[0]),
            const TextSpan(text: ', anime data from '),
            TextSpan(text: 'AniList', style: link, recognizer: _links[1]),
            const TextSpan(
              text:
                  '. Kore is a non-commercial project and not affiliated '
                  'with either.',
            ),
          ],
        ),
      ),
    );
  }
}
