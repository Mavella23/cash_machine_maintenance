import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/fault_report_model.dart';
import '../../models/machine_model.dart';
import '../../services/firestore_service.dart';
import '../../services/storage_service.dart';

class ReportFaultScreen extends StatefulWidget {
  const ReportFaultScreen({
    super.key,
    required this.clientId,
    required this.firestore,
    this.storage,
    this.imagePicker,
    this.readLocation,
  });

  final String clientId;
  final FirestoreService firestore;
  final StorageService? storage;
  final ImagePicker? imagePicker;
  final Future<GeoPoint> Function()? readLocation;

  @override
  State<ReportFaultScreen> createState() => _ReportFaultScreenState();
}

class _ReportFaultScreenState extends State<ReportFaultScreen> {
  final _formKey = GlobalKey<FormState>();
  final _machineId = TextEditingController();
  final _description = TextEditingController();
  late final ImagePicker _picker = widget.imagePicker ?? ImagePicker();
  late final StorageService _storage = widget.storage ?? StorageService();
  MachineType? _machineType;
  XFile? _photo;
  Uint8List? _preview;
  GeoPoint? _location;
  String? _draftId;
  FaultReportModel? _pendingReport;
  bool _pickingPhoto = false;
  bool _readingLocation = false;
  bool _submitting = false;
  String? _photoError;
  String? _locationError;
  String? _submissionError;
  String _submissionStage = 'Submitting report…';

  bool get _busy => _pickingPhoto || _readingLocation || _submitting;
  bool get _canEdit => !_busy && _pendingReport == null;
  bool get _canUseCamera =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _loadPhoto(() async {
        final recovered = await _picker.retrieveLostData();
        if (recovered.exception case final error?) throw error;
        final files = recovered.files;
        return files == null || files.isEmpty ? null : files.first;
      });
    }
  }

  @override
  void dispose() {
    _machineId.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) => _loadPhoto(
    () => _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
      requestFullMetadata: false,
    ),
  );

  Future<void> _loadPhoto(Future<XFile?> Function() pick) async {
    if (!_canEdit) return;
    setState(() {
      _pickingPhoto = true;
      _photoError = null;
    });
    try {
      final photo = await pick();
      if (photo == null || !mounted) return;
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(
          () => _photoError = 'This photo is empty. Choose another photo.',
        );
        return;
      }
      setState(() {
        _photo = photo;
        _preview = bytes;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _photoError = switch (error.code) {
          'camera_access_denied' || 'camera_access_denied_without_prompt' =>
            'Camera access is off. Enable it in settings or choose a photo.',
          'photo_access_denied' || 'photo_access_denied_without_prompt' =>
            'Photo access is off. Enable it in settings or use the camera.',
          _ => 'Could not open the photo picker. Please try again.',
        };
      });
    } on Exception {
      if (mounted) {
        setState(
          () => _photoError = 'Could not read the photo. Choose another photo.',
        );
      }
    } on UnsupportedError {
      if (mounted) {
        setState(
          () => _photoError = 'Photo selection is unavailable on this device.',
        );
      }
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Future<void> _attachLocation() async {
    if (!_canEdit) return;
    setState(() {
      _readingLocation = true;
      _locationError = null;
    });
    try {
      final point = await (widget.readLocation ?? _currentLocation)();
      if (mounted) setState(() => _location = point);
    } on LocationServiceDisabledException {
      _showLocationError('Turn on location services or submit without GPS.');
    } on PermissionDeniedException {
      _showLocationError(
        'Location access is off. Enable it in settings or submit without GPS.',
      );
    } on TimeoutException {
      _showLocationError(
        'Finding your location timed out. Try again or submit without GPS.',
      );
    } on Exception {
      _showLocationError(
        'Could not get your location. You can still submit the report.',
      );
    } on UnsupportedError {
      _showLocationError('Location is unavailable on this device.');
    } finally {
      if (mounted) setState(() => _readingLocation = false);
    }
  }

  void _showLocationError(String message) {
    if (mounted) setState(() => _locationError = message);
  }

  static Future<GeoPoint> _currentLocation() async {
    if (!kIsWeb) {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationServiceDisabledException();
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw PermissionDeniedException('Location permission was denied.');
      }
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return GeoPoint(position.latitude, position.longitude);
  }

  Future<void> _submit() async {
    if (_busy) return;

    final formValid = _formKey.currentState!.validate();
    final photo = _photo;
    if (photo == null) {
      setState(() => _photoError = 'Take or choose a photo of the fault.');
    }
    if (!formValid || photo == null) {
      setState(
        () => _submissionError =
            'Complete the required fields to submit your report.',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _submissionError = null;
      _submissionStage = _pendingReport == null
          ? 'Uploading photo…'
          : 'Submitting report…';
    });

    try {
      var report = _pendingReport;
      if (report == null) {
        final id = _draftId ??= widget.firestore.newReportId();
        final photoUrl = await _storage.uploadFaultPhoto(
          clientId: widget.clientId,
          reportId: id,
          photo: photo,
        );
        if (!mounted) return;
        final now = DateTime.now();
        final machineId = _machineId.text.trim();
        report = FaultReportModel(
          id: id,
          clientId: widget.clientId,
          machineType: _machineType!,
          machineId: machineId.isEmpty ? null : machineId,
          description: _description.text.trim(),
          photoUrl: photoUrl,
          location: _location,
          createdAt: now,
          updatedAt: now,
        );
        setState(() {
          _pendingReport = report;
          _submissionStage = 'Submitting report…';
        });
      }
      await widget.firestore.createFaultReport(report);
      if (mounted) Navigator.of(context).pop(true);
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() {
        _submissionError = switch (error.code) {
          'no-bucket' =>
            'Photo storage is unavailable. Contact your administrator.',
          'permission-denied' || 'unauthorized' =>
            'Your account does not have permission to submit this report.',
          _ when _pendingReport == null =>
            'Could not upload the photo. Check your connection and try again.',
          _ => 'Could not save the report. Check your connection and retry submission.',
        };
      });
    } on Exception {
      if (mounted) {
        setState(() {
          _submissionError = _pendingReport == null
              ? 'Could not upload the photo. Please try again.'
              : 'Could not save the report. Please retry submission.';
        });
      }
    } on StateError {
      if (mounted) {
        setState(
          () => _submissionError = 'This report could not be saved. Return to Client Home to check your reports.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _errorText(String message) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        appBar: AppBar(title: const Text('Report fault')),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<MachineType>(
                        decoration: const InputDecoration(
                          labelText: 'Machine type',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final type in MachineType.values)
                            DropdownMenuItem(
                              value: type,
                              child: Text(type.code),
                            ),
                        ],
                        onChanged: _canEdit
                            ? (type) => setState(() => _machineType = type)
                            : null,
                        validator: (type) =>
                            type == null ? 'Select NCM or NSM.' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _machineId,
                        enabled: _canEdit,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Machine or asset ID (optional)',
                          helperText:
                              'Use the same ID on reports for this machine.',
                          helperMaxLines: 2,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _description,
                        enabled: _canEdit,
                        minLines: 3,
                        maxLines: 6,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Fault description',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Describe what is wrong with the machine.'
                            : null,
                      ),
                      const SizedBox(height: 24),
                      Text('Fault photo', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      if (_preview case final bytes?) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            bytes,
                            height: 180,
                            fit: BoxFit.contain,
                            semanticLabel: 'Selected fault photo',
                            errorBuilder: (_, _, _) => const Text(
                              'Photo attached. Preview unavailable.',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _canEdit
                                ? () => _pickPhoto(ImageSource.gallery)
                                : null,
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('Choose photo'),
                          ),
                          if (_canUseCamera)
                            OutlinedButton.icon(
                              onPressed: _canEdit
                                  ? () => _pickPhoto(ImageSource.camera)
                                  : null,
                              icon: const Icon(Icons.photo_camera_outlined),
                              label: const Text('Take photo'),
                            ),
                          if (_photo != null)
                            TextButton(
                              onPressed: _canEdit
                                  ? () => setState(() {
                                      _photo = null;
                                      _preview = null;
                                      _photoError = null;
                                    })
                                  : null,
                              child: const Text('Remove photo'),
                            ),
                        ],
                      ),
                      if (_pickingPhoto)
                        const LinearProgressIndicator(
                          semanticsLabel: 'Loading photo',
                        ),
                      if (_photoError case final message?) _errorText(message),
                      const SizedBox(height: 24),
                      Text(
                        'Location (optional)',
                        style: theme.textTheme.titleMedium,
                      ),
                      if (_location case final point?)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove location',
                              onPressed: _canEdit
                                  ? () => setState(() {
                                      _location = null;
                                      _locationError = null;
                                    })
                                  : null,
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        )
                      else
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: _canEdit ? _attachLocation : null,
                            icon: const Icon(Icons.my_location_outlined),
                            label: Text(
                              _readingLocation
                                  ? 'Finding location…'
                                  : 'Attach current location',
                            ),
                          ),
                        ),
                      if (_readingLocation)
                        const LinearProgressIndicator(
                          semanticsLabel: 'Finding location',
                        ),
                      if (_locationError case final message?)
                        _errorText(message),
                      const SizedBox(height: 24),
                      if (_submissionError case final message?) ...[
                        _errorText(message),
                        const SizedBox(height: 8),
                      ],
                      if (_submitting) ...[
                        LinearProgressIndicator(
                          semanticsLabel: _submissionStage,
                        ),
                        const SizedBox(height: 8),
                      ],
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: Text(
                          _submitting
                              ? _submissionStage
                              : _pendingReport == null
                              ? 'Submit report'
                              : 'Retry submission',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
