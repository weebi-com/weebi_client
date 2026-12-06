/// Pure helpers for magic-link deep links vs legacy go_router auth gates.
library;

/// Resolves GoRouter [initialLocation] from a browser [Uri].
///
/// Prefers the hash path (`#/bridge`) so cold-start deep links survive async
/// boot (FutureBuilder / delayed MaterialApp.router). Falls back to [fallback]
/// when the fragment is empty or only `/`.
String resolveGoRouterInitialLocation(
  Uri uri, {
  String fallback = '/',
}) {
  final fragment = uri.fragment.trim();
  if (fragment.isEmpty) return fallback;

  final withSlash = fragment.startsWith('/') ? fragment : '/$fragment';
  final q = withSlash.indexOf('?');
  final path = q >= 0 ? withSlash.substring(0, q) : withSlash;
  if (path.isEmpty || path == '/') return fallback;
  return path;
}

/// Whether [uri] carries an App->Web magic-link bridge handoff (either via
/// document query `?t=…` or hash route `#/bridge`).
bool hasBridgeToken(Uri uri) {
  final docToken = uri.queryParameters['t']?.trim() ?? '';
  if (docToken.isNotEmpty) return true;
  final fragment = uri.fragment.trim();
  if (fragment.isEmpty) return false;
  final withSlash = fragment.startsWith('/') ? fragment : '/$fragment';
  final q = withSlash.indexOf('?');
  final path = q >= 0 ? withSlash.substring(0, q) : withSlash;
  return path == '/bridge';
}

/// Whether [matchedLocation] may be opened without [isLoggedIn].
bool isUnrestrictedLocation(
  String matchedLocation,
  List<String> unrestrictedRoutes,
) =>
    unrestrictedRoutes.contains(matchedLocation);

/// Auth / magic-link redirect decision.
///
/// Returns a location to navigate to, or null to keep [matchedLocation].
///
/// Rescue: when the document still has `?t=…` (App→Web magic link) but the
/// hash route was lost and we landed on `/` or `/dashboard`, send the user to
/// `/bridge` so BridgeScreen exchanges the fresh token (even if the browser
/// already holds an older session). BridgeScreen strips `?t=…` once consumed
/// and `/login` is never rescued so an explicit "Go to login" after a failed
/// exchange cannot loop.
String? resolveAuthRedirect({
  required String matchedLocation,
  required bool isLoggedIn,
  bool hasFirm = false,
  bool isServiceAccount = false,
  required Map<String, String> documentQuery,
  required List<String> unrestrictedRoutes,
  required List<String> publicRoutes,
  bool isAuthCheckPending = false,
  String loginRoute = '/login',
  String bridgeRoute = '/bridge',
  String homeRoute = '/',
  String dashboardRoute = '/dashboard',
  String createFirmRoute = '/create-firm',
  String logoutRoute = '/logout',
  String firmId = '',
  bool canCreateFirm = false,
}) {
  final token = documentQuery['t']?.trim() ?? '';
  if (token.isNotEmpty &&
      (matchedLocation == homeRoute || matchedLocation == dashboardRoute)) {
    return bridgeRoute;
  }

  if (isUnrestrictedLocation(matchedLocation, unrestrictedRoutes)) {
    return null;
  }

  if (publicRoutes.contains(matchedLocation)) {
    if (isLoggedIn) return homeRoute;
    return null;
  }

  if (!isLoggedIn) {
    if (isAuthCheckPending) return null;
    return loginRoute;
  }

  // Boss signed up but firm creation never ran: recover on /create-firm.
  // Invited users have canCreateFirm == false so they are not sent here.
  // Service accounts and logout are never funneled here.
  if (canCreateFirm &&
      !hasFirm &&
      firmId.isEmpty &&
      !isServiceAccount &&
      matchedLocation != createFirmRoute &&
      matchedLocation != logoutRoute) {
    return createFirmRoute;
  }

  return null;
}
