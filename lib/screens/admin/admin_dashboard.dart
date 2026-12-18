import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/fault_report_model.dart';
import '../../models/user_model.dart';
import '../../services/firestore_service.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({
    super.key,
    required this.admin,
    required this.onSignOut,
    this.firestore,
  });

  final UserModel admin;
  final VoidCallback onSignOut;
  final FirestoreService? firestore;

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  late FirestoreService _firestore = widget.firestore ?? FirestoreService();
  late Stream<List<FaultReportModel>> _reports = _watchReports();
  FaultReportStatus? _status;

  Stream<List<FaultReportModel>> _watchReports() =>
      _firestore.streamReports(viewer: widget.admin);

  @override
  void didUpdateWidget(covariant AdminDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.firestore != widget.firestore) {
      _firestore = widget.firestore ?? FirestoreService();
    }
    if (oldWidget.admin.id != widget.admin.id ||
        oldWidget.firestore != widget.firestore) {
      _reports = _watchReports();
    }
  }

  Future<void> _assign(FaultReportModel report) async {
    final technician = await showDialog<UserModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AssignmentDialog(firestore: _firestore, report: report),
    );
    if (!mounted || technician == null) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Assigned to ${technician.name}.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: DropdownButtonFormField<FaultReportStatus>(
                    decoration: const InputDecoration(
                      labelText: 'Filter by status',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem(child: Text('All statuses')),
                      for (final status in FaultReportStatus.values)
                        DropdownMenuItem(
                          value: status,
                          child: Text(status.label),
                        ),
                    ],
                    onChanged: (status) => setState(() => _status = status),
                  ),
                ),
                Expanded(
                  child: StreamBuilder<List<FaultReportModel>>(
                    stream: _reports,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Loading reports',
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Could not load fault reports.'),
                              TextButton(
                                onPressed: () =>
                                    setState(() => _reports = _watchReports()),
                                child: const Text('Try again'),
                              ),
                            ],
                          ),
                        );
                      }
                      final reports =
                          snapshot.data ?? const <FaultReportModel>[];
                      final visible = _status == null
                          ? reports
                          : reports
                                .where((report) => report.status == _status)
                                .toList();
                      if (visible.isEmpty) {
                        return Center(
                          child: Text(
                            _status == null
                                ? 'No fault reports yet.'
                                : 'No reports match this status.',
                          ),
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final report = visible[index];
                          return _AdminReportCard(
                            key: ValueKey(report.id),
                            report: report,
                            onAssign: () => _assign(report),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminReportCard extends StatelessWidget {
  const _AdminReportCard({
    super.key,
    required this.report,
    required this.onAssign,
  });

  final FaultReportModel report;
  final VoidCallback onAssign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = MaterialLocalizations.of(context)
        .formatCompactDate(report.createdAt.toLocal());
    final assigned = report.technicianId != null;
    final machine = switch (report.machineId) {
      final String id when id.isNotEmpty => '${report.machineType.code} · $id',
      _ => report.machineType.code,
    };
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(machine, style: theme.textTheme.titleMedium),
            Text(
              'Client ${report.clientId} · Reported $date',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(report.description),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(label: Text(report.status.label)),
                Text(assigned ? 'Technician assigned' : 'Unassigned'),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: onAssign,
                icon: const Icon(Icons.person_add_outlined),
                label: Text(
                  assigned ? 'Reassign technician' : 'Assign technician',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssignmentDialog extends StatefulWidget {
  const _AssignmentDialog({required this.firestore, required this.report});

  final FirestoreService firestore;
  final FaultReportModel report;

  @override
  State<_AssignmentDialog> createState() => _AssignmentDialogState();
}

class _AssignmentDialogState extends State<_AssignmentDialog> {
  late Stream<List<UserModel>> _technicians = widget.firestore
      .streamTechnicians();
  late String? _selectedId = widget.report.technicianId;
  bool _saving = false;
  String? _error;

  Future<void> _save(UserModel technician) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.firestore.assignTechnician(
        reportId: widget.report.id,
        technicianId: technician.id,
      );
      if (mounted) Navigator.of(context).pop(technician);
    } on FirebaseException catch (error) {
      _showError(
        error.code == 'permission-denied'
            ? 'Your account cannot assign this report.'
            : 'Could not save the assignment. Try again.',
      );
    } on ArgumentError {
      _showError('This technician is no longer eligible for assignment.');
    } on StateError {
      _showError('This report is no longer available.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String message) {
    if (mounted) setState(() => _error = message);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: StreamBuilder<List<UserModel>>(
        stream: _technicians,
        builder: (context, snapshot) {
          final technicians = snapshot.data ?? const <UserModel>[];
          final selected = technicians
              .where((tech) => tech.id == _selectedId)
              .firstOrNull;

          return AlertDialog(
            title: Text(
              widget.report.technicianId == null
                  ? 'Assign technician'
                  : 'Reassign technician',
            ),
            scrollable: true,
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const LinearProgressIndicator(
                      semanticsLabel: 'Loading technicians',
                    )
                  else if (snapshot.hasError) ...[
                    const Text('Could not load technicians.'),
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => setState(
                              () => _technicians = widget.firestore
                                  .streamTechnicians(),
                            ),
                      child: const Text('Try again'),
                    ),
                  ] else if (technicians.isEmpty)
                    const Text('No technicians available.')
                  else
                    DropdownButton<String>(
                      value: selected?.id,
                      isExpanded: true,
                      hint: const Text('Choose a technician'),
                      items: [
                        for (final tech in technicians)
                          DropdownMenuItem(
                            value: tech.id,
                            child: Text(
                              '${tech.name} · ${tech.email}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _saving
                          ? null
                          : (id) => setState(() {
                              _selectedId = id;
                              _error = null;
                            }),
                    ),
                  if (_saving)
                    const LinearProgressIndicator(
                      semanticsLabel: 'Saving assignment',
                    ),
                  if (_error case final message?) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        message,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed:
                    _saving ||
                        snapshot.hasError ||
                        selected == null ||
                        selected.id == widget.report.technicianId
                    ? null
                    : () => _save(selected),
                child: Text(_saving ? 'Saving…' : 'Assign'),
              ),
            ],
          );
        },
      ),
    );
  }
}
