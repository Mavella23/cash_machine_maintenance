import 'package:cloud_firestore/cloud_firestore.dart';

enum MachineType {
  ncm('NCM'),
  nsm('NSM');

  const MachineType(this.code);

  final String code;

  static MachineType fromCode(String code) => switch (code) {
    'NCM' => ncm,
    'NSM' => nsm,
    _ => throw FormatException('Unknown machine type', code),
  };
}

class MachineModel {
  const MachineModel({
    required this.id,
    required this.machineType,
    required this.serialNumber,
    required this.clientId,
    this.location,
  });

  final String id;
  final MachineType machineType;
  final String serialNumber;
  final String clientId;
  final GeoPoint? location;

  factory MachineModel.fromMap(Map<String, dynamic> map, {String? documentId}) {
    return MachineModel(
      id: documentId ?? (map['id'] as String),
      machineType: MachineType.fromCode(map['machineType'] as String),
      serialNumber: map['serialNumber'] as String,
      clientId: map['clientId'] as String,
      location: map['location'] as GeoPoint?,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'machineType': machineType.code,
    'serialNumber': serialNumber,
    'clientId': clientId,
    'location': location,
  };
}
