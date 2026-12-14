import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/detail_labels.dart';
import '../../domain/match_view.dart';
import '../../domain/media_details.dart';
import '../../domain/media_labels.dart';
import '../match_views.dart';
import '../router.dart';
import '../settings/blur_setting.dart';
import '../widgets/images.dart';

enum DetailTab {
  info('Info'),
  people('People'),
  related('Related');

  const DetailTab(this.label);

  final String label;
}

/// The tabs worth showing: People and Related only when AniList has some.
List<DetailTab> tabsFor(MediaDetails? details) => [
  DetailTab.info,
  if (details != null &&
      (details.characters.isNotEmpty || details.staff.isNotEmpty))
    DetailTab.people,
  if (details != null &&
      (details.relations.isNotEmpty || details.recommendations.isNotEmpty))
    DetailTab.related,
];

/// Pills in a rounded track. The pills' radius is the track's minus its
/// padding, so the corners are concentric.
class TabSwitch extends StatelessWidget {
  const TabSwitch({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  final List<DetailTab> tabs;
  final DetailTab selected;
  final ValueChanged<DetailTab> onSelected;

  static const _radius = 24.0;
  static const _padding = 4.0;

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
        child: Row(
          spacing: _padding,
          children: [
            for (final tab in tabs)
              Expanded(
                child: Semantics(
                  selected: tab == selected,
                  child: TextButton(
                    onPressed: () => onSelected(tab),
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(40),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(_radius - _padding),
                      ),
                      backgroundColor: tab == selected
                          ? colors.onSurface
                          : Colors.transparent,
                      foregroundColor: tab == selected
                          ? colors.surface
                          : colors.onSurfaceVariant,
                      textStyle: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(
                            fontSize: 14,
                            fontWeight: tab == selected
                                ? FontWeight.w500
                                : FontWeight.w400,
                          ),
                    ),
                    child: Text(tab.label),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Genre pills, then one row per known fact.
class InfoTab extends StatelessWidget {
  const InfoTab({
    super.key,
    required this.genres,
    required this.rows,
    required this.detailsFailed,
    required this.onRetry,
  });

  final List<String> genres;
  final List<InfoRow> rows;

  /// The extras couldn't be fetched; only the Media's rows are shown.
  final bool detailsFailed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (genres.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final genre in genres) _Pill(genre)],
            ),
          ),
        const SizedBox(height: 8),
        for (final row in rows)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.outlineVariant)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.label,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(width: 16),
                  Expanded(child: Text(row.value, textAlign: TextAlign.right)),
                ],
              ),
            ),
          ),
        if (detailsFailed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    "More details couldn't be loaded.",
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ),
                TextButton(onPressed: onRetry, child: const Text('Try again')),
              ],
            ),
          ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: colors.outline),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(text, style: const TextStyle(fontSize: 13)),
      ),
    );
  }
}

/// Characters with their Japanese voice actor, then staff. Portraits are
/// blurred with the show's cover.
class PeopleTab extends StatelessWidget {
  const PeopleTab({super.key, required this.details, required this.blurred});

  final MediaDetails details;
  final bool blurred;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (details.characters.isNotEmpty) ...[
          const _SectionTitle('Characters'),
          for (final c in details.characters)
            _PersonRow(
              person: c.person,
              role: characterRoleLabel(c.role),
              blurred: blurred,
              trailing: c.voiceActor,
            ),
        ],
        if (details.staff.isNotEmpty) ...[
          const _SectionTitle('Staff'),
          for (final s in details.staff)
            _PersonRow(person: s.person, role: s.role, blurred: blurred),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w500),
    ),
  );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.person,
    required this.role,
    required this.blurred,
    this.trailing,
  });

  final Person person;
  final String? role;
  final bool blurred;

  /// A second person on the right, e.g. the voice actor.
  final Person? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final trailing = this.trailing;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            _Portrait(person.imageUrl, blurred: blurred),
            const SizedBox(width: 12),
            Expanded(
              child: _NameAndRole(name: person.name, role: role),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              Expanded(
                child: _NameAndRole(
                  name: trailing.name,
                  role: 'Japanese',
                  end: true,
                ),
              ),
              const SizedBox(width: 12),
              _Portrait(trailing.imageUrl, blurred: false),
            ],
          ],
        ),
      ),
    );
  }
}

class _NameAndRole extends StatelessWidget {
  const _NameAndRole({required this.name, this.role, this.end = false});

  final String name;
  final String? role;
  final bool end;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final align = end ? TextAlign.right : TextAlign.left;
    return Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          name,
          textAlign: align,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (role case final role?)
          Text(
            role,
            textAlign: align,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
          ),
      ],
    );
  }
}

class _Portrait extends StatelessWidget {
  const _Portrait(this.url, {required this.blurred});

  final String? url;
  final bool blurred;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 48,
        height: 48,
        child: url == null
            ? const ImagePlaceholder()
            : Blur(
                blurred: blurred,
                showLabel: false,
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) =>
                      const ImagePlaceholder(),
                ),
              ),
      ),
    );
  }
}

/// Anime relations, then recommendations. A tap opens that anime's page.
class RelatedTab extends ConsumerWidget {
  const RelatedTab({super.key, required this.details});

  final MediaDetails details;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blurSetting = ref.watch(blurAdultProvider);
    final revealed = ref.watch(revealedProvider);
    Widget row(RelatedAnime anime) => _RelatedRow(
      anime: anime,
      blurred: isBlurred(
        isAdult: anime.isAdult,
        blurSetting: blurSetting,
        revealed: revealed.contains(anime.id),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (details.relations.isNotEmpty) ...[
          const _SectionTitle('Related'),
          for (final anime in details.relations) row(anime),
        ],
        if (details.recommendations.isNotEmpty) ...[
          const _SectionTitle('Recommended'),
          for (final anime in details.recommendations) row(anime),
        ],
      ],
    );
  }
}

class _RelatedRow extends StatelessWidget {
  const _RelatedRow({required this.anime, required this.blurred});

  final RelatedAnime anime;
  final bool blurred;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final url = anime.coverUrl;
    final kind = [
      if (anime.relation case final relation?) relationLabel(relation),
      ?formatLabel(anime.format),
    ].join(' · ');
    return InkWell(
      onTap: () => context.push(Routes.detail(anime.id)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.outlineVariant)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  width: 48,
                  height: 68,
                  child: url == null
                      ? const ImagePlaceholder()
                      : Blur(
                          blurred: blurred,
                          showLabel: false,
                          child: Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) =>
                                const ImagePlaceholder(),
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
                      anime.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    if (kind.isNotEmpty)
                      Text(
                        kind,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
