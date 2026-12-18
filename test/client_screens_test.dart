import 'dart:async';
import 'dart:convert';

import 'package:cash_machine_maintenance/models/fault_report_model.dart';
import 'package:cash_machine_maintenance/models/machine_model.dart';
import 'package:cash_machine_maintenance/models/user_model.dart';
import 'package:cash_machine_maintenance/screens/client/client_home.dart';
import 'package:cash_machine_maintenance/screens/client/report_fault_screen.dart';
import 'package:cash_machine_maintenance/services/firestore_service.dart';
import 'package:cash_machine_maintenance/services/storage_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

const _client = UserModel(
  id: 'client-1',
  name: 'Alex',
  email: 'alex@example.com',
  role: UserRole.client,
);

class _Reports extends Fake implements FirestoreService {
  final updates = StreamController<List<FaultReportModel>>.broadcast();
  final firstSave = Completer<void>();
  final submissions = <FaultReportModel>[];

  @override
  Stream<List<FaultReportModel>> streamReports({
    required UserModel viewer,
    String? machineId,
  }) {
    expect(viewer.id, _client.id);
    expect(viewer.role, UserRole.client);
    return updates.stream;
  }

  @override
  String newReportId() => 'new-report';

  @override
  Future<void> createFaultReport(FaultReportModel report) async {
    submissions.add(report);
    if (submissions.length == 1) await firstSave.future;
  }
}

class _Photos extends Fake implements StorageService {
  int uploads = 0;

  @override
  Future<String> uploadFaultPhoto({
    required String clientId,
    required String reportId,
    required XFile photo,
    String? contentType,
  }) async {
    expect(clientId, _client.id);
    expect(reportId, 'new-report');
    expect(photo.name, 'fault.png');
    uploads++;
    return 'https://example.com/fault.png';
  }
}

class _Picker extends Fake implements ImagePicker {
  final sources = <ImageSource>[];

  @override
  Future<LostDataResponse> retrieveLostData() async => LostDataResponse.empty();

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    sources.add(source);
    return XFile.fromData(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVQYV2NgYAAAAAMAASsJTYQAAAAASUVORK5CYII=',
      ),
      path: 'fault.png',
      name: 'fault.png',
      mimeType: 'image/png',
    );
  }
}

FaultReportModel _report(String id, String machine, FaultReportStatus status) {
  final timestamp = DateTime(2026, 12, 1);
  return FaultReportModel(
    id: id,
    machineType: MachineType.nsm,
    description: 'Fault on $machine',
    clientId: _client.id,
    machineId: machine,
    status: status,
    createdAt: timestamp,
    updatedAt: timestamp,
  );
}

Future<void> _tapInForm(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.scrollUntilVisible(
    button,
    120,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(button);
}

void main() {
  testWidgets(
    'client home reflects live status changes and filters completed repairs by machine',
    (tester) async {
      final firestore = _Reports();
      addTearDown(firestore.updates.close);
      await tester.pumpWidget(
        MaterialApp(
          home: ClientHome(
            client: _client,
            firestore: firestore,
            onSignOut: () {},
          ),
        ),
      );

      firestore.updates.add([
        _report('one', 'Unit A', FaultReportStatus.pending),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Pending'), findsOneWidget);

      firestore.updates.add([
        _report('one', 'Unit A', FaultReportStatus.inProgress),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('In Progress'), findsOneWidget);
      expect(find.text('Pending'), findsNothing);

      firestore.updates.add([
        _report('one', 'Unit A', FaultReportStatus.completed),
        _report('two', 'Unit B', FaultReportStatus.completed),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('No active reports.'), findsOneWidget);

      await tester.tap(find.text('Maintenance history'));
      await tester.pumpAndSettle();
      expect(find.text('NSM · Unit A'), findsOneWidget);
      expect(find.text('NSM · Unit B'), findsOneWidget);

      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unit A').last);
      await tester.pumpAndSettle();
      expect(find.text('NSM · Unit A'), findsOneWidget);
      expect(find.text('NSM · Unit B'), findsNothing);
    },
  );

  testWidgets(
    'submits the chosen machine, photo and GPS and retries a failed save once',
    (tester) async {
      final firestore = _Reports();
      addTearDown(firestore.updates.close);
      final storage = _Photos();
      final picker = _Picker();
      const location = GeoPoint(-6.7924, 39.2083);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => ReportFaultScreen(
                      clientId: _client.id,
                      firestore: firestore,
                      storage: storage,
                      imagePicker: picker,
                      readLocation: () async => location,
                    ),
                  ),
                ),
                child: const Text('Open report form'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open report form'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButtonFormField<MachineType>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('NSM').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Machine or asset ID (optional)'),
        '  Unit A  ',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Fault description'),
        '  Notes jam on startup.  ',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await _tapInForm(tester, 'Choose photo');
      await tester.pumpAndSettle();
      await _tapInForm(tester, 'Take photo');
      await tester.pumpAndSettle();
      expect(picker.sources, [ImageSource.gallery, ImageSource.camera]);

      await _tapInForm(tester, 'Attach current location');
      await tester.pumpAndSettle();
      expect(find.text('-6.79240, 39.20830'), findsOneWidget);

      await _tapInForm(tester, 'Submit report');
      await tester.pump();
      await tester.pump();
      expect(firestore.submissions, hasLength(1));
      expect(find.text('Submitting report…'), findsOneWidget);
      firestore.firstSave.completeError(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not save the report'), findsOneWidget);

      await _tapInForm(tester, 'Retry submission');
      await tester.pumpAndSettle();
      expect(find.text('Open report form'), findsOneWidget);
      expect(storage.uploads, 1);
      expect(firestore.submissions.length, 2);
      final submitted = firestore.submissions.first;
      expect(firestore.submissions.last, same(submitted));
      expect(submitted.machineType, MachineType.nsm);
      expect(submitted.machineId, 'Unit A');
      expect(submitted.description, 'Notes jam on startup.');
      expect(submitted.location, location);
      expect(submitted.photoUrl, 'https://example.com/fault.png');
      expect(submitted.status, FaultReportStatus.pending);
    },
  );
}
