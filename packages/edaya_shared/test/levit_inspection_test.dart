import 'dart:convert';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/levit_inspection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_devtools/levit_devtools.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'package:levit_monitor/levit_monitor.dart';

class _Work extends LevitController with LevitTasksMixin {
  Future<void> run() => runJoin<void>('inspection-test', (task) async {
    task.reportProgress(1);
  });
}

void main() {
  for (final role in DemoRole.values) {
    test('${role.name} demo forwards tasks and stops inspection', () async {
      await DemoInspector.attach(role);
      final scope = LevitTestScope(name: 'demo-inspection');
      try {
        expect(LevitDevTools.isAttached, isTrue);
        final controller = scope.put(_Work.new);
        await controller.run();
        await LevitMonitor.flush();
        final events = jsonEncode(LevitMonitor.history);
        expect(events, contains('levit.tasks'));
        expect(events, contains('inspection-test'));
      } finally {
        await scope.close();
        await DemoInspector.detach();
      }
      expect(LevitDevTools.isAttached, isFalse);
      expect(LevitMonitor.snapshot, isNull);
    });
  }
}
