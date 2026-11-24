/// Why a request to AniList failed.
sealed class AniListFailure implements Exception {
  const AniListFailure();
}

/// AniList rejected the token (expired or revoked). The Viewer has already
/// been logged out when this is thrown.
class AniListLoggedOut extends AniListFailure {
  const AniListLoggedOut();
}

class AniListBusy extends AniListFailure {
  const AniListBusy();
}

/// Offline, a timeout, a GraphQL error or a response of unexpected shape.
class AniListFailed extends AniListFailure {
  const AniListFailed();
}
