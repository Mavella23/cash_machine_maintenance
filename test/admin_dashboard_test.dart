import 'dart:async';

import 'package:cash_machine_maintenance/models/fault_report_model.dart';
import 'package:cash_machine_maintenance/models/machine_model.dart';
import 'package:cash_machine_maintenance/models/user_model.dart';
import 'package:cash_machine_maintenance/screens/admin/admin_dashboard.dart';
import 'package:cash_machine_maintenance/services/firestore_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _admin = UserModel(
  id: 'admin-1',
  name: 'Alex',
  email: 'alex@example.com',
  role: UserRole.admin,
);
const _technician = UserModel(
  id: 'tech-1',
  name: 'Taylor',
  email: 'taylor@example.com',
  role: UserRole.technician,
);

class _AdminFirestore extends Fake implements FirestoreService {
  final reports = StreamController<List<FaultReportModel>>.broadcast();
  final firstAssignment = Completer<void>();
  final assignments = <(String, String)>[];

  @override
  Stream<List<FaultReportModel>> streamReports({
    required UserModel viewer,
    String? machineId,
  }) {
    expect(viewer, same(_admin));
    expect(machineId, isNull);
    return reports.stream;
  }

  @override
  Stream<List<UserModel>> streamTechnicians() => Stream.value([_technician]);

  @override
  Future<void> assignTechnician({
    required String reportId,
    required String technicianId,
  }) async {
    assignments.add((reportId, technicianId));
    if (assignments.length == 1) await firstAssignment.future;
  }
}

FaultReportModel _report(
  String id,
  FaultReportStatus status, {
  String? technicianId,
}) => FaultReportModel(
  id: id,
  machineType: MachineType.ncm,
  description: 'Fault on $id',
  clientId: 'client-$id',
  status: status,
  technicianId: technicianId,
  createdAt: DateTime(2026, 12, 15),
  updatedAt: DateTime(2026, 12, 16),
);

Future<void> _openDashboard(
  WidgetTester tester,
  _AdminFirestore firestore,
) async {
  addTearDown(firestore.reports.close);
  await tester.pumpWidget(
    MaterialApp(
      home: AdminDashboard(
        admin: _admin,
        firestore: firestore,
        onSignOut: () {},
      ),
    ),
  );
}

void main() {
  testWidgets('filters live reports by status and can return to all reports', (
    tester,
  ) async {
    final firestore = _AdminFirestore();
    await _openDashboard(tester, firestore);
    final completed = _report('second', FaultReportStatus.completed);
    firestore.reports.add([
      _report('first', FaultReportStatus.pending),
      completed,
    ]);
    await tester.pumpAndSettle();

    expect(find.text('Fault on first'), findsOneWidget);
    expect(find.text('Fault on second'), findsOneWidget);

    final filter = find.byType(DropdownButtonFormField<FaultReportStatus>);
    await tester.tap(filter);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pending').last);
    await tester.pumpAndSettle();
    expect(find.text('Fault on first'), findsOneWidget);
    expect(find.text('Fault on second'), findsNothing);

    firestore.reports.add([
      _report('first', FaultReportStatus.inProgress),
      completed,
    ]);
    await tester.pumpAndSettle();
    expect(find.text('No reports match this status.'), findsOneWidget);

    await tester.tap(filter);
    await tester.pumpAndSettle();
    await tester.tap(find.text('All statuses').last);
    await tester.pumpAndSettle();
    expect(find.text('Fault on first'), findsOneWidget);
    expect(find.text('Fault on second'), findsOneWidget);
  });

  testWidgets(
    'assigns a completed report to a selected technician and retries an error',
    (tester) async {
      final firestore = _AdminFirestore();
      await _openDashboard(tester, firestore);
      firestore.reports.add([_report('repair', FaultReportStatus.completed)]);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Assign technician'));
      await tester.pumpAndSettle();
      final assign = find.widgetWithText(FilledButton, 'Assign');
      expect(tester.widget<FilledButton>(assign).onPressed, isNull);

      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Taylor · taylor@example.com').last);
      await tester.pumpAndSettle();

      await tester.tap(assign);
      await tester.pump();
      expect(find.bySemanticsLabel('Saving assignment'), findsOneWidget);
      firestore.firstAssignment.completeError(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save the assignment. Try again.'),
        findsOneWidget,
      );

      await tester.tap(assign);
      await tester.pumpAndSettle();
      expect(firestore.assignments, [
        ('repair', 'tech-1'),
        ('repair', 'tech-1'),
      ]);
      expect(find.text('Assigned to Taylor.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);

      firestore.reports.add([
        _report(
          'repair',
          FaultReportStatus.completed,
          technicianId: _technician.id,
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Reassign technician'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
    },
  );
}
