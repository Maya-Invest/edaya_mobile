import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../access/school_client.dart';
import '../../l10n/l10n_extension.dart';
import '../../l10n/l10n_lookup.dart';
import '../auth/app_session_controller.dart';

class BusinessPreferencesController extends LevitController {
  BusinessPreferencesController(this.session, this.client, this.auth)
    : owner = scopeOf(session);
  final AppSessionController session;
  final SchoolClientFactory client;
  final AuthClient auth;
  final String owner;
  final settings = LxVar<Map<String, dynamic>?>(null);
  final error = LxVar('');
  final busy = LxVar(false);

  /// Account notification language; `null` follows each school's default.
  final language = LxVar<String?>(null);
  final languageLoaded = LxVar(false);
  bool _closed = false;
  static String scopeOf(AppSessionController session) => [
    session.user.value?.id,
    session.grants.value?.schoolId,
    session.grants.value?.kind,
    session.grants.value?.actorId,
  ].join('/');
  bool get current => !_closed && scopeOf(session) == owner;

  @override
  void onInit() {
    super.onInit();
    autoDispose(settings);
    autoDispose(error);
    autoDispose(busy);
    autoDispose(language);
    autoDispose(languageLoaded);
    unawaited(load());
  }

  @override
  void onClose() {
    _closed = true;
    super.onClose();
  }

  String failure(Object exception) {
    final tr = systemL10n();
    final body = exception is api.ApiError ? exception.body : null;
    final code = body is Map ? body['code'] : null;
    return switch (code) {
      'invalid_code' => tr.verificationInvalid,
      'invalid_contact' => tr.invalidContact,
      'messaging_primary_required' => tr.messagingPrimaryNeeded,
      'rate_limited' => tr.messagingCooldown,
      'method_unavailable' => tr.messagingUnavailable,
      _ => tr.accountActionFailed,
    };
  }

  Future<void> _apply(Future<Map<String, dynamic>> Function() operation) async {
    if (!current || busy.value) return;
    busy(true);
    error('');
    try {
      final result = await operation();
      if (current) settings(result);
    } on Object catch (exception) {
      if (current) error(failure(exception));
    } finally {
      if (current) busy(false);
    }
  }

  Future<void> load() async {
    if (!languageLoaded.value) unawaited(loadLanguage());
    await _apply(() => client().businessPreferences());
  }

  Future<void> update(Map<String, dynamic> patch) =>
      _apply(() => client().updateBusinessPreferences(patch));

  Future<void> loadLanguage() async {
    final result = await _language(auth.notificationLanguage);
    if (!current) return;
    if (result != null) {
      language(result.data);
      languageLoaded(true);
    }
  }

  /// Saves immediately; the previous choice stays selected on failure.
  Future<void> selectLanguage(String? locale) async {
    if (!current || busy.value || locale == language.value) return;
    busy(true);
    error('');
    try {
      final result = await _language(
        () => auth.selectNotificationLanguage(locale),
      );
      if (current && result != null) language(result.data);
    } finally {
      if (current) busy(false);
    }
  }

  Future<AuthResult<String?>?> _language(
    Future<AuthResult<String?>> Function() operation,
  ) async {
    try {
      final result = await operation();
      if (result.isSuccess) return result;
      if (current) error(systemL10n().accountActionFailed);
    } on Object {
      if (current) error(systemL10n().accountActionFailed);
    }
    return null;
  }

  Future<String> start(String kind, String value, String locale) async {
    if (!current) throw StateError('Profile changed');
    return client().startBusinessContact(kind, value, locale);
  }

  Future<void> confirm(String challenge, String code) async {
    if (!current) throw StateError('Profile changed');
    final updated = await client().confirmBusinessContact(challenge, code);
    if (current) settings(updated);
  }
}

class BusinessPreferencesPage
    extends LScopedView<BusinessPreferencesController> {
  const BusinessPreferencesPage({
    super.key,
    required this.session,
    required this.client,
    this.alternatePhone,
  });
  final AppSessionController session;
  final SchoolClientFactory client;
  final String? alternatePhone;
  @override
  BusinessPreferencesController onConfigScope(LevitScope scope) => scope.put(
    () => BusinessPreferencesController(
      session,
      client,
      scope.find<AuthClient>(),
    ),
  );

  @override
  Widget buildView(
    BuildContext context,
    BusinessPreferencesController controller,
  ) {
    final tr = context.tr;
    final data = controller.current ? controller.settings.value : null;
    final busy = controller.busy.value;
    return Scaffold(
      appBar: AppBar(title: Text(tr.messagingTitle)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 24),
        children: [
          if (!controller.current)
            Text(tr.messagingUnavailable)
          else ...[
            if (controller.error.value.isNotEmpty)
              Semantics(
                liveRegion: true,
                child: Text(
                  controller.error.value,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (data == null && busy)
              const Center(child: CircularProgressIndicator())
            else if (data == null)
              OutlinedButton(onPressed: controller.load, child: Text(tr.retry))
            else ...[
              for (final kind in ['email', 'phone'])
                _ContactSection(
                  kind: kind,
                  data: data,
                  busy: busy,
                  controller: controller,
                  alternatePhone: alternatePhone,
                ),
              SwitchListTile(
                title: Text(tr.guardianPushNotifications),
                value: data['pushEnabled'] == true,
                onChanged: busy
                    ? null
                    : (value) => controller.update({'pushEnabled': value}),
              ),
              if (controller.languageLoaded.value)
                _NotificationLanguage(controller: controller, busy: busy),
            ],
          ],
        ],
      ),
    );
  }
}

class _NotificationLanguage extends StatelessWidget {
  const _NotificationLanguage({required this.controller, required this.busy});
  final BusinessPreferencesController controller;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    final options = <String?, String>{
      null: tr.messagingSchoolDefault,
      'fr': tr.settingsLanguageFrench,
      'en': tr.settingsLanguageEnglish,
    };
    return Column(
      key: const ValueKey('business-notification-language'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        ListTile(
          title: Text(
            tr.notificationLanguageTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          subtitle: Text(tr.notificationLanguageHint),
        ),
        RadioGroup<String?>(
          groupValue: controller.language.value,
          onChanged: (value) {
            if (!busy) controller.selectLanguage(value);
          },
          child: Column(
            children: [
              for (final entry in options.entries)
                RadioListTile<String?>(
                  key: ValueKey('notification-language-${entry.key}'),
                  title: Text(entry.value),
                  value: entry.key,
                  enabled: !busy,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ContactSection extends StatelessWidget {
  const _ContactSection({
    required this.kind,
    required this.data,
    required this.busy,
    required this.controller,
    this.alternatePhone,
  });
  final String kind;
  final Map<String, dynamic> data;
  final bool busy;
  final String? alternatePhone;
  final BusinessPreferencesController controller;

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    final email = kind == 'email';
    final primary = data[email ? 'primaryEmail' : 'primaryPhone'] as String?;
    final custom = data[email ? 'customEmail' : 'customPhone'] as String?;
    final source = data[kind + 'Source'] as String;
    final destination = source == 'custom' ? custom : primary;
    final methods = (data['methods'] as List).cast<String>();
    final selected = data['phoneMethod'] as String;
    String label(String method) => method == 'sms' ? 'SMS' : 'WhatsApp';
    String methodLabel(String method) {
      final deployed = method == 'school_default'
          ? data['defaultMethod'] as String?
          : method;
      final value = method == 'school_default'
          ? tr.messagingSchoolDefault
          : label(method);
      if (deployed == null || !methods.contains(deployed))
        return '$value · ${tr.messagingUnavailable}';
      return method == 'school_default' ? '$value · ${label(deployed)}' : value;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          title: Text(
            email ? tr.guardianEmailNotifications : tr.messagingPhone,
          ),
          subtitle: Text(destination ?? tr.messagingMissing),
          value: data[kind + 'Enabled'] == true,
          onChanged: busy
              ? null
              : (value) => controller.update({kind + 'Enabled': value}),
        ),
        if (custom != null || primary == null)
          DropdownButtonFormField<String>(
            key: ValueKey([kind, source, custom, primary].join('/')),
            initialValue: source,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: email ? tr.emailLabel : tr.phoneLabel,
            ),
            items: [
              DropdownMenuItem(
                value: 'use_sign_in',
                enabled: primary != null,
                child: Text(tr.messagingSignIn),
              ),
              if (custom != null)
                DropdownMenuItem(
                  value: 'custom',
                  child: Text(tr.messagingCustom),
                ),
            ],
            onChanged: busy
                ? null
                : (v) {
                    if (v != null && v != source)
                      controller.update({kind + 'Source': v});
                  },
          ),
        if (primary == null && source == 'use_sign_in')
          Text(tr.messagingPrimaryNeeded),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            key: ValueKey('business-$kind-change'),
            onPressed: busy
                ? null
                : () => showLevitDialog<void>(
                    context: context,
                    builder: (_) => _VerifyContact(
                      kind: kind,
                      controller: controller,
                      alternate: email ? null : alternatePhone,
                    ),
                  ),
            child: Text(tr.messagingChange),
          ),
        ),
        if (!email && data['phoneEnabled'] == true)
          DropdownButtonFormField<String>(
            key: ValueKey('method-$selected'),
            initialValue: selected,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr.messagingMethod),
            items: [
              for (final method in {'school_default', ...methods, selected})
                DropdownMenuItem(
                  value: method,
                  enabled:
                      method == 'school_default' || methods.contains(method),
                  child: Text(methodLabel(method)),
                ),
            ],
            onChanged: busy
                ? null
                : (value) {
                    if (value != null && value != selected)
                      controller.update({'phoneMethod': value});
                  },
          ),
        const Divider(),
      ],
    );
  }
}

class _VerifyContact extends StatefulWidget {
  const _VerifyContact({
    required this.kind,
    required this.controller,
    this.alternate,
  });
  final String kind;
  final BusinessPreferencesController controller;
  final String? alternate;
  @override
  State<_VerifyContact> createState() => _VerifyContactState();
}

class _VerifyContactState extends State<_VerifyContact> {
  final input = TextEditingController();
  String? challenge, error;
  String destination = '';
  bool busy = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || input.text.trim().isEmpty) return;
    final text = input.text.trim();
    final tr = context.tr;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (challenge == null) {
        final id = await widget.controller.start(
          widget.kind,
          text,
          tr.localeName.startsWith('en') ? 'en' : 'fr',
        );
        if (!mounted) return;
        if (!widget.controller.current) {
          Navigator.of(context).pop();
          return;
        }
        setState(() {
          challenge = id;
          destination = text;
          input.clear();
        });
      } else {
        await widget.controller.confirm(challenge!, text);
        if (mounted) Navigator.of(context).pop();
      }
    } on Object catch (e) {
      if (mounted) setState(() => error = widget.controller.failure(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    final otp = challenge != null;
    final email = widget.kind == 'email';
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Text(otp ? tr.verifyContactTitle : tr.messagingChange),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            otp ? tr.verificationCodeSent(destination) : tr.messagingVerifyHint,
          ),
          TextField(
            key: ValueKey(otp),
            controller: input,
            autofocus: true,
            enabled: !busy,
            keyboardType: otp
                ? TextInputType.number
                : email
                ? TextInputType.emailAddress
                : TextInputType.phone,
            autofillHints: otp ? const [AutofillHints.oneTimeCode] : null,
            inputFormatters: otp
                ? [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ]
                : null,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (!otp || input.text.length == 6) submit();
            },
            decoration: InputDecoration(
              labelText: otp
                  ? tr.otpLabel
                  : email
                  ? tr.emailLabel
                  : tr.phoneLabel,
            ),
          ),
          if (!otp && widget.alternate?.isNotEmpty == true)
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() => input.text = widget.alternate!),
              child: Text(tr.messagingAlternate),
            ),
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(tr.cancel),
        ),
        FilledButton(
          onPressed:
              busy || (otp ? input.text.length != 6 : input.text.trim().isEmpty)
              ? null
              : submit,
          child: Text(otp ? tr.verifyCode : tr.sendCodeButton),
        ),
      ],
    );
  }
}
