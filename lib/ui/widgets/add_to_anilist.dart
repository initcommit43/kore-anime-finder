import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/anilist/login.dart';
import '../../data/anilist/media_store.dart';
import '../../domain/add_action.dart';
import '../../domain/anilist_failure.dart';
import '../../domain/match_view.dart';

class AddToAniListButton extends ConsumerStatefulWidget {
  const AddToAniListButton({
    super.key,
    required this.anilistId,
    required this.title,
    required this.add,
  });

  final int anilistId;
  final String title;
  final AddButton add;

  @override
  ConsumerState<AddToAniListButton> createState() => _AddToAniListButtonState();
}

class _AddToAniListButtonState extends ConsumerState<AddToAniListButton> {
  bool _loggingIn = false;

  Future<void> _login() async {
    setState(() => _loggingIn = true);
    final result = await ref.read(loginProvider.notifier).login();
    if (!mounted) return;
    setState(() => _loggingIn = false);
    if (result == LoginResult.failed) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text("Couldn't log in to AniList")),
        );
    }
  }

  void _openSheet(AddOpensSheet start) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => AddSheet(
      anilistId: widget.anilistId,
      title: widget.title,
      start: start,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final add = widget.add;
    return FilledButton(
      onPressed: switch (add) {
        AddDisabled() => null,
        AddLogsIn() => _loggingIn ? null : _login,
        AddOpensSheet() => () => _openSheet(add),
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
  late ListStatus _status = widget.start.status;
  late int? _progress = widget.start.progress;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(mediaStoreProvider.notifier)
          .save(widget.anilistId, status: _status, progress: _progress);
      if (mounted) Navigator.of(context).pop();
    } on AniListLoggedOut {
      // The app already says "Logged out, log in again".
      if (mounted) Navigator.of(context).pop();
    } on AniListFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = failure is AniListBusy
            ? 'Busy, try again in a minute'
            : "Couldn't save. Try again.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final progress = _progress;
    final max = widget.start.maxProgress;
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
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status'),
            items: [
              for (final status in ListStatus.values)
                DropdownMenuItem(
                  value: status,
                  child: Text(statusLabel(status)),
                ),
            ],
            onChanged: _saving
                ? null
                : (status) => setState(() => _status = status!),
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
                  onPressed: _saving || progress <= 0
                      ? null
                      : () => setState(() => _progress = progress - 1),
                  icon: const Icon(Icons.remove),
                ),
                Text(
                  max == null ? '$progress' : '$progress / $max',
                  style: textTheme.titleMedium,
                ),
                IconButton(
                  tooltip: 'One more',
                  onPressed: _saving || (max != null && progress >= max)
                      ? null
                      : () => setState(() => _progress = progress + 1),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ],
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            Text(error, style: TextStyle(color: colors.error)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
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
