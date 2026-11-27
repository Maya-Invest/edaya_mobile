const guardianLoginRoute = '/login';
const guardianHomeRoute = '/home';
const guardianWaitingRoute = '/waiting';

bool isInvitationRoutePath(String matchedLocation) {
  return matchedLocation == '/invite' || matchedLocation.startsWith('/invite/');
}

bool guardianHasLinkedChildren({
  required bool hasSchoolSession,
  required bool hasLinkedStudents,
}) {
  return hasSchoolSession && hasLinkedStudents;
}

String resolveGuardianPostAuthHome({
  required bool hasSchoolSession,
  required bool hasLinkedStudents,
}) {
  return guardianHasLinkedChildren(
        hasSchoolSession: hasSchoolSession,
        hasLinkedStudents: hasLinkedStudents,
      )
      ? guardianHomeRoute
      : guardianWaitingRoute;
}

bool _isGuardianIdentityOnlyRoute(String matchedLocation) {
  return matchedLocation == guardianWaitingRoute ||
      matchedLocation == '/profiles' ||
      matchedLocation == '/settings' ||
      matchedLocation == '/account' ||
      matchedLocation.startsWith('/account/');
}

String? resolveGuardianAuthRedirect({
  required bool isAuthenticated,
  required String matchedLocation,
  bool resumeInvitation = false,
  String? resumeInvitationRoute,
  bool hasSchoolSession = false,
  bool linkedStudentsResolved = false,
  bool hasLinkedStudents = false,
  bool needsProfileSelection = false,
}) {
  final isInviteRoute = isInvitationRoutePath(matchedLocation);
  final isLoginRoute = matchedLocation == guardianLoginRoute;

  if (!isAuthenticated) {
    if (isInviteRoute || isLoginRoute) {
      return null;
    }
    return guardianLoginRoute;
  }

  if (resumeInvitation && isLoginRoute && resumeInvitationRoute != null) {
    return resumeInvitationRoute;
  }

  if (needsProfileSelection && matchedLocation != '/profiles') {
    return '/profiles';
  }

  final readyForHome = guardianHasLinkedChildren(
    hasSchoolSession: hasSchoolSession,
    hasLinkedStudents: hasLinkedStudents,
  );
  final waitingForChildren =
      !readyForHome && (linkedStudentsResolved || !hasSchoolSession);

  if (isLoginRoute) {
    if (!linkedStudentsResolved && hasSchoolSession) {
      return null;
    }
    return resolveGuardianPostAuthHome(
      hasSchoolSession: hasSchoolSession,
      hasLinkedStudents: hasLinkedStudents,
    );
  }

  if (waitingForChildren &&
      !isInviteRoute &&
      !_isGuardianIdentityOnlyRoute(matchedLocation)) {
    return guardianWaitingRoute;
  }

  if (readyForHome && matchedLocation == guardianWaitingRoute) {
    return guardianHomeRoute;
  }

  return null;
}
