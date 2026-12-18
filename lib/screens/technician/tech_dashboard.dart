import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/fault_report_model.dart';
import '../../models/user_model.dart';
import '../../services/firestore_service.dart';
import '../../widgets/fault_report_card.dart';

class TechDashboard extends StatefulWidget {
  const TechDashboard({
    super.key,
    required this.technician,
    required this.onSignOut,
    this.firestore,
  });

  final UserModel technician;
  final VoidCallback onSignOut;
  final FirestoreService? firestore;

  @override
  State<TechDashboard> createState() => _TechDashboardState();
}

class _TechDashboardState extends State<TechDashboard> {
  late FirestoreService _firestore = widget.firestore ?? FirestoreService();
  late Stream<List<FaultReportModel>> _tasks = _watchTasks();
  final Set<String> _saving = {};

  Stream<List<FaultReportModel>> _watchTasks() =>
      _firestore.streamReports(viewer: widget.technician);

  @override
  void didUpdateWidget(covariant TechDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.firestore != widget.firestore) {
      _firestore = widget.firestore ?? FirestoreService();
    }
    if (oldWidget.technician.id != widget.technician.id ||
        oldWidget.firestore != widget.firestore) {
      _tasks = _watchTasks();
    }
  }

  Future<void> _advance(FaultReportModel task, FaultReportStatus next) async {
    if (_saving.contains(task.id)) return;
    setState(() => _saving.add(task.id));
    try {
      await _firestore.updateStatus(
        reportId: task.id,
        status: next,
        technicianId: widget.technician.id,
      );
    } on FirebaseException catch (error) {
      _showError(
        error.code == 'permission-denied'
            ? 'You no longer have permission to update this task.'
            : 'Could not update the task. Try again.',
      );
    } on StateError {
      _showError('This task has changed. Check your latest assignments.');
    } finally {
      if (mounted) setState(() => _saving.remove(task.id));
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget? _statusAction(FaultReportModel task) {
    final next = task.status.next;
    if (next == null) return null;

    final saving = _saving.contains(task.id);
    final starting = next == FaultReportStatus.inProgress;
    return FilledButton.icon(
      onPressed: saving ? null : () => _advance(task, next),
      icon: saving
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(starting ? Icons.play_arrow_outlined : Icons.task_alt),
      label: Text(
        saving
            ? 'Saving…'
            : starting
            ? 'Start work'
            : 'Mark completed',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Technician Dashboard'),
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
            child: StreamBuilder<List<FaultReportModel>>(
              stream: _tasks,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Loading assigned tasks',
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Could not load assigned tasks.'),
                        TextButton(
                          onPressed: () =>
                              setState(() => _tasks = _watchTasks()),
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  );
                }
                final tasks = snapshot.data ?? const <FaultReportModel>[];
                if (tasks.isEmpty) {
                  return const Center(child: Text('No tasks assigned.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  itemCount: tasks.length,
                  itemBuilder: (context, index) {
                    final task = tasks[index];
                    return FaultReportCard(
                      key: ValueKey(task.id),
                      report: task,
                      action: _statusAction(task),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
