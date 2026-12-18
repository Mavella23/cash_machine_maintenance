import 'dart:async';

import 'package:cash_machine_maintenance/models/fault_report_model.dart';
import 'package:cash_machine_maintenance/models/machine_model.dart';
import 'package:cash_machine_maintenance/models/user_model.dart';
import 'package:cash_machine_maintenance/screens/technician/tech_dashboard.dart';
import 'package:cash_machine_maintenance/services/firestore_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _technician = UserModel(
  id: 'tech-1',
  name: 'Taylor',
  email: 'taylor@example.com',
  role: UserRole.technician,
);
const _photoUrl = 'https://example.com/fault.jpg';

class _TechFirestore extends Fake implements FirestoreService {
  final tasks = StreamController<List<FaultReportModel>>.broadcast();
  final firstUpdate = Completer<void>();
  final updates = <(String, FaultReportStatus, String?)>[];

  @override
  Stream<List<FaultReportModel>> streamReports({
    required UserModel viewer,
    String? machineId,
  }) {
    expect(viewer, same(_technician));
    return tasks.stream;
  }

  @override
  Future<void> updateStatus({
    required String reportId,
    required FaultReportStatus status,
    String? technicianId,
  }) async {
    updates.add((reportId, status, technicianId));
    if (updates.length == 1) await firstUpdate.future;
  }
}

FaultReportModel _task(
  FaultReportStatus status, {
  bool withAttachments = true,
}) {
  final now = DateTime(2026, 12, 17);
  return FaultReportModel(
    id: 'repair',
    machineType: MachineType.nsm,
    machineId: 'Sorter 4',
    description: 'Notes jam on startup.',
    clientId: 'client-1',
    technicianId: _technician.id,
    createdAt: now,
    updatedAt: now,
    status: status,
    photoUrl: withAttachments ? _photoUrl : null,
    location: withAttachments ? const GeoPoint(-6.7924, 39.2083) : null,
  );
}

Future<void> _showDashboard(
  WidgetTester tester,
  _TechFirestore firestore,
) async {
  addTearDown(firestore.tasks.close);
  await tester.pumpWidget(
    MaterialApp(
      home: TechDashboard(
        technician: _technician,
        firestore: firestore,
        onSignOut: () {},
      ),
    ),
  );
  expect(find.bySemanticsLabel('Loading assigned tasks'), findsOneWidget);
}

void main() {
  testWidgets('shows fault details and follows live, sequential task updates', (
    tester,
  ) async {
    final firestore = _TechFirestore();
    await _showDashboard(tester, firestore);

    firestore.tasks.add([_task(FaultReportStatus.pending)]);
    await tester.pumpAndSettle();
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Notes jam on startup.'), findsOneWidget);
    expect(find.text('Mark completed'), findsNothing);

    await tester.tap(find.text('NSM · Sorter 4'));
    await tester.pumpAndSettle();
    expect(find.text('GPS: -6.79240, 39.20830'), findsOneWidget);
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as NetworkImage).url, _photoUrl);

    final start = find.text('Start work');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pump();
    expect(find.text('Saving…'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.bySubtype<FilledButton>()).onPressed,
      isNull,
    );

    firestore.firstUpdate.complete();
    firestore.tasks.add([_task(FaultReportStatus.inProgress)]);
    await tester.pumpAndSettle();
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Start work'), findsNothing);

    final complete = find.text('Mark completed');
    await tester.ensureVisible(complete);
    await tester.tap(complete);
    await tester.pumpAndSettle();
    expect(firestore.updates, [
      ('repair', FaultReportStatus.inProgress, _technician.id),
      ('repair', FaultReportStatus.completed, _technician.id),
    ]);

    firestore.tasks.add([_task(FaultReportStatus.completed)]);
    await tester.pumpAndSettle();
    expect(find.text('Completed'), findsOneWidget);
    expect(find.bySubtype<FilledButton>(), findsNothing);
  });

  testWidgets(
    'retains the current status after a failed update and removes a reassigned task',
    (tester) async {
      final firestore = _TechFirestore();
      await _showDashboard(tester, firestore);

      firestore.tasks.add([
        _task(FaultReportStatus.pending, withAttachments: false),
      ]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start work'));
      await tester.pump();
      firestore.firstUpdate.completeError(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Could not update the task. Try again.'),
        findsOneWidget,
      );
      expect(find.text('Pending'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.bySubtype<FilledButton>()).onPressed,
        isNotNull,
      );

      firestore.tasks.add([]);
      await tester.pumpAndSettle();
      expect(find.text('No tasks assigned.'), findsOneWidget);
      expect(find.text('Notes jam on startup.'), findsNothing);
    },
  );
}
