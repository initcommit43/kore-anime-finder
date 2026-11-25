import '../../domain/add_button.dart';
import '../../domain/anilist_failure.dart';
import '../../domain/list_entry.dart';
import 'media_store.dart';

/// How a save ended.
sealed class SaveOutcome {
  const SaveOutcome();
}

/// AniList has the entry, and so does the Media store.
class Saved extends SaveOutcome {
  const Saved();
}

/// AniList rejected the token. The app already says "Logged out, log in
/// again", so the sheet just closes.
class SaveLoggedOut extends SaveOutcome {
  const SaveLoggedOut();
}

/// Nothing changed; [message] says why and the viewer can try again.
class SaveFailed extends SaveOutcome {
  const SaveFailed(this.message);

  final String message;
}

/// The edit sheet for the viewer's List entry of one Media: starts from what
/// "Add to AniList" offered, steps progress within the episode count, and
/// saves through the Media store.
class ListEntryEdit {
  ListEntryEdit(this.anilistId, AddOpensSheet start)
    : status = start.status,
      _progress = start.progress,
      maxProgress = start.maxProgress;

  final int anilistId;

  ListStatus status;

  /// Null when there is no episode to go by: the sheet only sets the status.
  int? get progress => _progress;
  int? _progress;

  /// The show's episode count, when AniList knows it.
  final int? maxProgress;

  bool get saving => _saving;
  bool _saving = false;

  /// From the last failed save; cleared when saving again.
  String? get error => _error;
  String? _error;

  bool get canStepDown => !_saving && (_progress ?? 0) > 0;

  bool get canStepUp => switch ((_progress, maxProgress)) {
    _ when _saving => false,
    (null, _) => false,
    (_, null) => true,
    (final p?, final max?) => p < max,
  };

  void stepDown() {
    if (canStepDown) _progress = _progress! - 1;
  }

  void stepUp() {
    if (canStepUp) _progress = _progress! + 1;
  }

  /// While it runs, [saving] is true and the stepper is locked.
  Future<SaveOutcome> save(MediaStore store) async {
    _saving = true;
    _error = null;
    try {
      await store.save(anilistId, status: status, progress: _progress);
      return const Saved();
    } on AniListLoggedOut {
      return const SaveLoggedOut();
    } on AniListFailure catch (failure) {
      _error = failure is AniListBusy
          ? 'Busy, try again in a minute'
          : "Couldn't save. Try again.";
      return SaveFailed(_error!);
    } finally {
      _saving = false;
    }
  }
}
