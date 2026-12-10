import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WhatsApp account_linking links count as invitation routes', () {
    expect(isInvitationRoutePath('/invite/guardian/token'), isTrue);
    expect(isInvitationRoutePath('/account_linking/guardian/token'), isTrue);
    expect(isInvitationRoutePath('/account_linking'), isFalse);
    expect(isInvitationRoutePath('/home'), isFalse);
  });

  test('account_linking links map to the invitation route with an encoded token', () {
    expect(accountLinkingInvitationRoute('teacher', 'abc'), '/invite/teacher/abc');
    expect(accountLinkingInvitationRoute('guardian', 'a/b c'), '/invite/guardian/a%2Fb%20c');
  });
}
