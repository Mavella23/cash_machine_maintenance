import 'package:cloud_firestore/cloud_firestore.dart';

import 'machine_model.dart';

enum FaultReportStatus {
  pending('Pending'),
  inProgress('In Progress'),
  completed('Completed');

  const FaultReportStatus(this.label);

  final String label;

  FaultReportStatus? get next => switch (this) {
    pending => inProgress,
    inProgress => completed,
    completed => null,
  };

  static FaultReportStatus fromLabel(String label) => switch (label) {
    'Pending' => pending,
    'In Progress' => inProgress,
    'Completed' => completed,
    _ => throw FormatException('Unknown fault report status', label),
  };
}

class FaultReportModel {
  const FaultReportModel({
    required this.id,
    required this.machineType,
    required this.description,
    required this.clientId,
    required this.createdAt,
    required this.updatedAt,
    this.machineId,
    this.photoUrl,
    this.location,
    this.status = FaultReportStatus.pending,
    this.technicianId,
  });

  final String id;
  final MachineType machineType;
  final String description;
  final String clientId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? machineId;
  final String? photoUrl;
  final GeoPoint? location;
  final FaultReportStatus status;
  final String? technicianId;

  factory FaultReportModel.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    return FaultReportModel(
      id: documentId ?? (map['id'] as String),
      machineType: MachineType.fromCode(map['machineType'] as String),
      description: map['description'] as String,
      clientId: map['clientId'] as String,
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      updatedAt: (map['updatedAt'] as Timestamp).toDate(),
      machineId: map['machineId'] as String?,
      photoUrl: map['photoUrl'] as String?,
      location: map['location'] as GeoPoint?,
      status: FaultReportStatus.fromLabel(map['status'] as String),
      technicianId: map['technicianId'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'machineType': machineType.code,
    'description': description,
    'clientId': clientId,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
    'machineId': machineId,
    'photoUrl': photoUrl,
    'location': location,
    'status': status.label,
    'technicianId': technicianId,
  };
}
