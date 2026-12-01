import 'dart:async';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../context/student_context_controller.dart';

class InboxController extends RecipientInboxController {
  InboxController({
    required super.session,
    required super.schoolClient,
    required StudentContextController studentContext,
  }) : _students = studentContext,
       super(kind: 'guardian');

  final StudentContextController _students;
  final campaigns = LxVar<List<GuardianFamilyFeedbackCampaign>>(const []);
  final campaignsLoading = LxVar(false);
  final campaignsError = LxVar('');
  int _generation = 0;
  GuardianPupilSelection? _selection;

  int get openCampaignCount =>
      campaigns.value.where((item) => item.hasOpenTargets).length;

  @override
  void onInit() {
    super.onInit();
    autoDispose(campaigns);
    autoDispose(campaignsLoading);
    autoDispose(campaignsError);
    for (final changes in [
      _students.activeStudent.stream,
      _students.isLoading.stream,
      _students.linkedStudentsResolved.stream,
    ]) {
      autoDispose(changes.listen((_) => unawaited(refreshRelated())));
    }
  }

  @override
  Future<void> refreshRelated() async {
    final generation = ++_generation;
    final selection = hasRecipient ? _students.verifiedSelection : null;
    if (_selection != selection || selection == null) campaigns(const []);
    _selection = selection;
    campaignsError('');
    campaignsLoading(selection != null);
    if (selection == null) return;
    bool current() =>
        !isClosed &&
        hasRecipient &&
        _generation == generation &&
        _students.verifiedSelection == selection;
    try {
      final result = await listGuardianFamilyFeedbackCampaigns(
        schoolClient(),
        studentId: selection.studentId,
      );
      if (current()) campaigns(result);
    } catch (error) {
      if (current()) {
        campaigns(const []);
        campaignsError(systemL10n().couldNotLoadInbox(error.toString()));
      }
    } finally {
      if (current()) campaignsLoading(false);
    }
  }
}
