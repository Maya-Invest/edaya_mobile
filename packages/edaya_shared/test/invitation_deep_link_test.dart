import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('role-scoped invitation link and sign-in resume keep the invitation path', () {
    expect(
      resolveGuardianAuthRedirect(
        isAuthenticated: false,
        matchedLocation: '/invite/guardian/sample-token',
      ),
      isNull,
    );
    expect(
      resolveGuardianAuthRedirect(
        isAuthenticated: true,
        matchedLocation: '/invite/guardian/sample-token',
        hasSchoolSession: true,
        linkedStudentsResolved: true,
        hasLinkedStudents: false,
      ),
      isNull,
    );
    expect(
      resolveGuardianAuthRedirect(
        isAuthenticated: true,
        matchedLocation: '/login',
        resumeInvitation: true,
        resumeInvitationRoute: '/invite/guardian/sample-token',
      ),
      '/invite/guardian/sample-token',
    );
    expect(
      resolveGuardianAuthRedirect(
        isAuthenticated: false,
        matchedLocation: '/children',
      ),
      '/login',
    );
  });

  test('restart discards the claim and removes legacy preferences', () async {
    SharedPreferences.setMockInitialValues({'edaya_pending_invitation_token': 'old', 'edaya_pending_invitation_expires_at': 100});
    final store = PendingInvitationStore()..review = {'claim': 'transient'};
    final fresh = PendingInvitationStore();
    await fresh.hydrate();
    expect(fresh.review, isNull);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    await store.clear();
    expect(store.review, isNull);
  });
  test('resolveGuardianAuthRedirect sends unlinked accounts to waiting', () {
    expect(
      resolveGuardianAuthRedirect(
        isAuthenticated: true,
        matchedLocation: '/login',
        resumeInvitation: false,
      ),
      '/waiting',
    );
    expect(
      resolveGuardianAuthRedirect(
        isAuthenticated: true,
        matchedLocation: '/calendar',
        resumeInvitation: false,
      ),
      '/waiting',
    );
  });

  test(
    'resolveGuardianAuthRedirect keeps login until linked students resolve',
    () {
      expect(
        resolveGuardianAuthRedirect(
          isAuthenticated: true,
          matchedLocation: '/login',
          resumeInvitation: false,
          hasSchoolSession: true,
        ),
        isNull,
      );
    },
  );

  test('profile selection stays mounted while school context reloads', () {
    for (final hasSchoolSession in [false, true]) {
      for (final needsProfileSelection in [false, true]) {
        expect(
          resolveGuardianAuthRedirect(
            isAuthenticated: true,
            matchedLocation: '/profiles',
            resumeInvitation: false,
            hasSchoolSession: hasSchoolSession,
            linkedStudentsResolved: true,
            needsProfileSelection: needsProfileSelection,
          ),
          isNull,
        );
      }
    }
  });

  test('resolveGuardianAuthRedirect opens home when children are linked', () {
    expect(
      resolveGuardianAuthRedirect(
        isAuthenticated: true,
        matchedLocation: '/login',
        resumeInvitation: false,
        hasSchoolSession: true,
        linkedStudentsResolved: true,
        hasLinkedStudents: true,
      ),
      '/home',
    );
    expect(
      resolveGuardianAuthRedirect(
        isAuthenticated: true,
        matchedLocation: '/waiting',
        resumeInvitation: false,
        hasSchoolSession: true,
        linkedStudentsResolved: true,
        hasLinkedStudents: true,
      ),
      '/home',
    );
  });

  test(
    'resolveGuardianAuthRedirect keeps waiting when no children are linked',
    () {
      expect(
        resolveGuardianAuthRedirect(
          isAuthenticated: true,
          matchedLocation: '/waiting',
          resumeInvitation: false,
          hasSchoolSession: true,
          linkedStudentsResolved: true,
        ),
        isNull,
      );
      expect(
        resolveGuardianAuthRedirect(
          isAuthenticated: true,
          matchedLocation: '/settings',
          resumeInvitation: false,
          hasSchoolSession: true,
          linkedStudentsResolved: true,
        ),
        isNull,
      );
      expect(
        resolveGuardianPostAuthHome(
          hasSchoolSession: true,
          hasLinkedStudents: false,
        ),
        '/waiting',
      );
    },
  );

}
