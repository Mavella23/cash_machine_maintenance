import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/fault_report_model.dart';
import '../models/user_model.dart';

/// Firestore rules must enforce report ownership, assignment and access roles.
class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _reports =>
      _firestore.collection('faultReports');

  /// Reserve an ID locally so a photo upload can use the same ID as the report.
  String newReportId() => _reports.doc().id;

  Future<void> createFaultReport(FaultReportModel report) async {
    if (report.status != FaultReportStatus.pending ||
        report.technicianId != null) {
      throw ArgumentError('New reports must be pending and unassigned.');
    }
    final reference = _reports.doc(_documentId(report.id, 'reportId'));
    final data = report.toMap();
    await _firestore.runTransaction((transaction) async {
      final existing = (await transaction.get(reference)).data();
      if (existing != null) {
        // Accept retries of the original submission even if maintenance has started.
        const submissionFields = [
          'clientId',
          'machineType',
          'machineId',
          'description',
          'photoUrl',
          'location',
          'createdAt',
        ];
        if (submissionFields.every((field) => existing[field] == data[field])) {
          return;
        }
        throw StateError(
          'A different fault report with this ID already exists.',
        );
      }
      transaction.set(reference, data);
    });
  }

  Future<void> assignTechnician({
    required String reportId,
    required String technicianId,
  }) async {
    final reference = _reports.doc(_documentId(reportId, 'reportId'));
    final technician = _firestore
        .collection('users')
        .doc(_documentId(technicianId, 'technicianId'));
    await _firestore.runTransaction((transaction) async {
      final data = (await transaction.get(reference)).data();
      if (data == null) throw StateError('Fault report does not exist.');
      if (data['technicianId'] == technicianId) return;

      final profile = (await transaction.get(technician)).data();
      if (profile?['role'] != UserRole.technician.name) {
        throw ArgumentError('The selected user must be a technician.');
      }
      transaction.update(reference, {
        'technicianId': technicianId,
        // Completed reports use updatedAt as their completion date.
        if (data['status'] != FaultReportStatus.completed.label)
          'updatedAt': Timestamp.now(),
      });
    });
  }

  Stream<List<UserModel>> streamTechnicians() => _firestore
      .collection('users')
      .where('role', isEqualTo: UserRole.technician.name)
      .snapshots()
      .map((snapshot) {
        final technicians = [
          for (final document in snapshot.docs)
            UserModel.fromMap(document.data(), documentId: document.id),
        ];
        return technicians..sort((a, b) {
          final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          return byName == 0 ? a.email.compareTo(b.email) : byName;
        });
      });

  Future<void> updateStatus({
    required String reportId,
    required FaultReportStatus status,
    String? technicianId,
  }) async {
    final reference = _reports.doc(_documentId(reportId, 'reportId'));
    await _firestore.runTransaction((transaction) async {
      final data = (await transaction.get(reference)).data();
      if (data == null) throw StateError('Fault report does not exist.');
      final assignedTechnicianId = data['technicianId'];
      if (technicianId != null && assignedTechnicianId != technicianId) {
        throw StateError('This task is no longer assigned to this technician.');
      }
      final current = FaultReportStatus.fromLabel(data['status'] as String);
      if (current == status) return;

      if (status != current.next || assignedTechnicianId == null) {
        throw StateError(
          'An assigned report must advance one status at a time.',
        );
      }
      transaction.update(reference, {
        'status': status.label,
        'updatedAt': Timestamp.now(),
      });
    });
  }

  /// Use the signed-in user's profile. A machine filter stays within that role's scope.
  Stream<List<FaultReportModel>> streamReports({
    required UserModel viewer,
    String? machineId,
  }) {
    Query<Map<String, dynamic>> query = switch (viewer.role) {
      UserRole.client => _reports.where('clientId', isEqualTo: viewer.id),
      UserRole.technician => _reports.where(
        'technicianId',
        isEqualTo: viewer.id,
      ),
      UserRole.admin => _reports,
    };
    if (machineId != null) {
      query = query.where('machineId', isEqualTo: machineId);
    }
    // Order the role-scoped results locally to keep equality queries indexable.
    return query.snapshots().map((snapshot) {
      final reports = [
        for (final document in snapshot.docs)
          FaultReportModel.fromMap(document.data(), documentId: document.id),
      ];
      return reports..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    });
  }

  static String _documentId(String value, String name) {
    if (value.trim().isEmpty || value.contains('/')) {
      throw ArgumentError.value(value, name, 'Expected a single document ID.');
    }
    return value;
  }
}
