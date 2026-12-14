import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/anilist/login.dart';
import '../../domain/title_language.dart';
import 'appearance_settings.dart';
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
          const _AniListLogin(),
          const Divider(),
          const _ThemeChoice(),
          const _TitleLanguageChoice(),
          const Divider(),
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

class _AniListLogin extends ConsumerWidget {
  const _AniListLogin();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final login = ref.watch(loginProvider);
    final configured = ref.watch(aniListClientIdProvider).isNotEmpty;
    const progress = SizedBox.square(
      dimension: 24,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
    return switch (login) {
      LoginLoading() => const ListTile(
        leading: Icon(Icons.account_circle),
        title: Text('AniList'),
        trailing: progress,
      ),
      LoggedOut(:final rejected, :final loggingIn) => ListTile(
        leading: const Icon(Icons.account_circle),
        title: const Text('Log in to AniList'),
        subtitle: Text(
          !configured
              ? "Login isn't set up in this build"
              : rejected
              ? 'Logged out, log in again'
              : 'See which shows are on your list',
        ),
        enabled: configured && !loggingIn,
        trailing: loggingIn ? progress : null,
        onTap: () => ref.read(loginProvider.notifier).login(),
      ),
      LoggedIn(:final viewer) => ListTile(
        leading: _Avatar(viewer?.avatarUrl),
        title: Text(viewer?.name ?? 'AniList'),
        subtitle: const Text('Logged in to AniList'),
        trailing: TextButton(
          onPressed: () => ref.read(loginProvider.notifier).logout(),
          child: const Text('Log out'),
        ),
      ),
    };
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.url);

  final String? url;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return CircleAvatar(
      foregroundImage: url == null ? null : NetworkImage(url),
      onForegroundImageError: url == null ? null : (_, _) {},
      child: const Icon(Icons.person),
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

class _ThemeChoice extends ConsumerWidget {
  const _ThemeChoice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Theme', style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('System'),
                  icon: Icon(Icons.brightness_auto_outlined),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text('Light'),
                  icon: Icon(Icons.light_mode_outlined),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text('Dark'),
                  icon: Icon(Icons.dark_mode_outlined),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (picked) =>
                  ref.read(themeModeProvider.notifier).set(picked.single),
            ),
          ),
        ],
      ),
    );
  }
}

class _TitleLanguageChoice extends ConsumerWidget {
  const _TitleLanguageChoice();

  /// What shows under the leading title.
  static String _under(TitleLanguage language) => switch (language) {
    TitleLanguage.english => 'Romaji underneath',
    TitleLanguage.romaji => 'Japanese underneath',
    TitleLanguage.native => 'Romaji underneath',
  };

  void _pick(BuildContext context, WidgetRef ref, TitleLanguage current) =>
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final language in TitleLanguage.values)
                ListTile(
                  title: Text(language.label),
                  subtitle: Text(_under(language)),
                  trailing: language == current
                      ? const Icon(Icons.check)
                      : null,
                  selected: language == current,
                  onTap: () {
                    ref.read(titleLanguageProvider.notifier).set(language);
                    Navigator.of(sheet).pop();
                  },
                ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(titleLanguageProvider);
    return ListTile(
      title: const Text('Title language'),
      subtitle: Text('${language.label} · ${_under(language)}'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _pick(context, ref, language),
    );
  }
}
