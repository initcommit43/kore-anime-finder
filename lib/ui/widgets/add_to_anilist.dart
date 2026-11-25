import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/anilist/login.dart';
import '../../data/anilist/media_store.dart';
import '../../domain/list_entry.dart';
import '../../data/anilist/list_entry_edit.dart';
import '../../domain/add_button.dart';

class AddToAniListButton extends ConsumerWidget {
  const AddToAniListButton({
    super.key,
    required this.anilistId,
    required this.title,
    required this.add,
  });

  final int anilistId;
  final String title;
  final AddButton add;

  void _openSheet(BuildContext context, AddOpensSheet start) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) =>
            AddSheet(anilistId: anilistId, title: title, start: start),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final add = this.add;
    return FilledButton(
      onPressed: switch (add) {
        AddDisabled() => null,
        AddLogsIn() => () => ref.read(loginProvider.notifier).login(),
        AddOpensSheet() => () => _openSheet(context, add),
      },
      child: Text(add.label, textAlign: TextAlign.center),
    );
  }
}

/// Status and progress for one show on the viewer's list.
class AddSheet extends ConsumerStatefulWidget {
  const AddSheet({
    super.key,
    required this.anilistId,
    required this.title,
    required this.start,
  });

  final int anilistId;
  final String title;
  final AddOpensSheet start;

  @override
  ConsumerState<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends ConsumerState<AddSheet> {
  late final _edit = ListEntryEdit(widget.anilistId, widget.start);

  Future<void> _save() async {
    final saving = _edit.save(ref.read(mediaStoreProvider.notifier));
    setState(() {});
    final outcome = await saving;
    if (!mounted) return;
    switch (outcome) {
      case Saved() || SaveLoggedOut():
        Navigator.of(context).pop();
      case SaveFailed():
        setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final edit = _edit;
    final progress = edit.progress;
    final max = edit.maxProgress;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: textTheme.titleLarge),
          const SizedBox(height: 20),
          DropdownButtonFormField<ListStatus>(
            initialValue: edit.status,
            decoration: const InputDecoration(labelText: 'Status'),
            items: [
              for (final status in ListStatus.values)
                DropdownMenuItem(
                  value: status,
                  child: Text(statusLabel(status)),
                ),
            ],
            onChanged: edit.saving
                ? null
                : (status) => setState(() => edit.status = status!),
          ),
          if (progress != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text('Episodes watched', style: textTheme.bodyLarge),
                ),
                IconButton(
                  tooltip: 'One less',
                  onPressed: edit.canStepDown
                      ? () => setState(edit.stepDown)
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                Text(
                  max == null ? '$progress' : '$progress / $max',
                  style: textTheme.titleMedium,
                ),
                IconButton(
                  tooltip: 'One more',
                  onPressed: edit.canStepUp
                      ? () => setState(edit.stepUp)
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ],
          if (edit.error case final error?) ...[
            const SizedBox(height: 12),
            Text(error, style: TextStyle(color: colors.error)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: edit.saving ? null : _save,
            child: edit.saving
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
    );
  }
}
