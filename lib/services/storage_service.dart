import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class StorageService {
  StorageService({FirebaseStorage? storage})
    : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  /// Uploads a picked image and returns the download URL for the fault report.
  /// A retry for the same report writes to the same object.
  Future<String> uploadFaultPhoto({
    required String clientId,
    required String reportId,
    required XFile photo,
    String? contentType,
  }) async {
    if (clientId.trim().isEmpty ||
        clientId.contains('/') ||
        reportId.trim().isEmpty ||
        reportId.contains('/')) {
      throw ArgumentError('A single client ID and report ID are required.');
    }
    final bytes = await photo.readAsBytes();
    if (bytes.isEmpty) throw ArgumentError('The fault photo is empty.');

    final reference = _storage.ref('faultPhotos/$clientId/$reportId/photo');
    final snapshot = await reference.putData(
      bytes,
      SettableMetadata(contentType: contentType ?? photo.mimeType),
    );
    return snapshot.ref.getDownloadURL();
  }
}
