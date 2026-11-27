import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/src/features/account/business_preferences_page.dart';
import 'package:edaya_shared/src/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'guardian_profile_widget_test.dart' show GuardianSession;

class PreferencesTransport implements Transport {
  final settings = <String, dynamic>{
    'primaryPhone': '+2250700000001',
    'primaryEmail': 'login@example.test',
    'customPhone': null,
    'customEmail': null,
    'phoneSource': 'use_sign_in',
    'emailSource': 'use_sign_in',
    'phoneEnabled': true,
    'pushEnabled': true,
    'emailEnabled': true,
    'phoneMethod': 'whatsapp',
    'methods': <String>['sms'],
    'defaultMethod': 'sms',
  };
  final writes = <String>[];
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    if (method == 'POST') writes.add(path);
    if (path.endsWith('/verify')) return {'challenge': 'test-challenge'} as T;
    if (path.endsWith('/confirm')) {
      final input = options!.body as Map;
      if (input['code'] != '123456')
        throw ApiError(422, {'code': 'invalid_code'});
      settings.addAll({
        'customPhone': '+2250700000002',
        'phoneSource': 'custom',
      });
    }
    return Map<String, dynamic>.of(settings) as T;
  }
}

void main() {
  for (final language in ['fr', 'en']) {
    testWidgets('phone settings and verification reflow at 200% in $language', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final transport = PreferencesTransport();
      await tester.pumpWidget(
        LScope(
          name: 'scaled-prefs-$language',
          child: MaterialApp(
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: BusinessPreferencesPage(
              session: GuardianSession(),
              client: () => SchoolClient(transport),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final change = find.byKey(const ValueKey('business-phone-change'));
      await tester.scrollUntilVisible(
        change,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(tester.element(change), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(change);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });
    testWidgets(
      'a verified change preserves the old phone and the saved unavailable method in $language',
      (tester) async {
        final transport = PreferencesTransport();
        final tr = lookupAppLocalizations(Locale(language));
        await tester.pumpWidget(
          LScope(
            name: 'prefs-$language',
            child: MaterialApp(
              locale: Locale(language),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: BusinessPreferencesPage(
                session: GuardianSession(),
                client: () => SchoolClient(transport),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('+2250700000001'), findsOneWidget);
        expect(
          find.text('WhatsApp · ${tr.messagingUnavailable}'),
          findsOneWidget,
        );
        final change = find.text(tr.messagingChange).last;
        await tester.ensureVisible(change);
        await tester.tap(change);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '+2250700000002');
        await tester.pump();
        await tester.tap(find.text(tr.sendCodeButton));
        await tester.pumpAndSettle();
        expect(transport.settings['phoneSource'], 'use_sign_in');
        await tester.enterText(find.byType(TextField), '123456');
        await tester.pump();
        await tester.tap(find.text(tr.verifyCode));
        await tester.pumpAndSettle();
        expect(find.text('+2250700000002'), findsOneWidget);
        expect(transport.writes, [
          '/core/me/messaging/verify',
          '/core/me/messaging/confirm',
        ]);
      },
    );
  }
}
