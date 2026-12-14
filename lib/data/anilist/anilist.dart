import '../../domain/list_entry.dart';
import '../../domain/media.dart';
import '../../domain/media_details.dart';
import '../../domain/viewer.dart';

/// One anime as AniList returned it, with the viewer's List entry when the
/// response includes List entries (null then means: not on their list).
typedef Lookup = ({Media media, ListEntry? listEntry});

/// What one lookup returned. [withListEntries] says whether the request was
/// logged in, so a null List entry means "not on the list" rather than
/// "not asked".
typedef LookupResult = ({Map<int, Lookup> found, bool withListEntries});

/// Every call throws an `AniListFailure` when it fails.
abstract interface class AniList {
  /// Media for [ids] in one request, by id; also the viewer's List entries
  /// when logged in. Ids AniList doesn't return are left out.
  Future<LookupResult> lookup(List<int> ids);

  /// The detail page's extras for one anime: banner, dates, people, related.
  Future<MediaDetails> details(int id);

  /// The logged-in viewer's profile.
  Future<Viewer> viewer();

  /// Adds [mediaId] to the viewer's list or updates its entry, and returns
  /// the entry as AniList saved it. A null [progress] leaves it unchanged.
  Future<ListEntry> save(
    int mediaId, {
    required ListStatus status,
    int? progress,
  });
}
