import 'package:cash_machine_maintenance/models/fault_report_model.dart';
import 'package:cash_machine_maintenance/models/user_model.dart';
import 'package:cash_machine_maintenance/services/firestore_service.dart';
import 'package:flutter_test/flutter_test.dart';

class EmptyReportFirestore extends Fake implements FirestoreService {
  @override
  Stream<List<FaultReportModel>> streamReports({
    required UserModel viewer,
    String? machineId,
  }) => Stream.value(const []);
}
