import 'package:flutter/material.dart';

import '../../models/fault_report_model.dart';
import '../../models/user_model.dart';
import '../../services/firestore_service.dart';
import '../../widgets/fault_report_card.dart';
import 'report_fault_screen.dart';

class ClientHome extends StatefulWidget {
  const ClientHome({
    super.key,
    required this.client,
    required this.onSignOut,
    this.firestore,
  });

  final UserModel client;
  final VoidCallback onSignOut;
  final FirestoreService? firestore;

  @override
  State<ClientHome> createState() => _ClientHomeState();
}

enum _ReportView { active, history }

class _ClientHomeState extends State<ClientHome> {
  late FirestoreService _firestore = widget.firestore ?? FirestoreService();
  late Stream<List<FaultReportModel>> _reports = _watchReports();
  _ReportView _view = _ReportView.active;
  String? _historyMachine;

  Stream<List<FaultReportModel>> _watchReports() =>
      _firestore.streamReports(viewer: widget.client);

  @override
  void didUpdateWidget(covariant ClientHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.firestore != oldWidget.firestore) {
      _firestore = widget.firestore ?? FirestoreService();
    }
    if (widget.client.id != oldWidget.client.id ||
        widget.firestore != oldWidget.firestore) {
      _reports = _watchReports();
      _historyMachine = null;
    }
  }

  Future<void> _reportFault() async {
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReportFaultScreen(
          clientId: widget.client.id,
          firestore: _firestore,
        ),
      ),
    );
    if (!mounted || submitted != true) return;
    setState(() => _view = _ReportView.active);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Fault report submitted.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Client Home'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _reportFault,
        icon: const Icon(Icons.add),
        label: const Text('Report fault'),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<_ReportView>(
                      segments: const [
                        ButtonSegment(
                          value: _ReportView.active,
                          label: Text('Active reports'),
                        ),
                        ButtonSegment(
                          value: _ReportView.history,
                          label: Text('Maintenance history'),
                        ),
                      ],
                      selected: {_view},
                      showSelectedIcon: false,
                      onSelectionChanged: (view) =>
                          setState(() => _view = view.single),
                    ),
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
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Could not load reports.',
                                  textAlign: TextAlign.center,
                                ),
                                TextButton(
                                  onPressed: () => setState(
                                    () => _reports = _watchReports(),
                                  ),
                                  child: const Text('Try again'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      return _reportList(snapshot.data ?? []);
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

  Widget _reportList(List<FaultReportModel> reports) {
    final history = _view == _ReportView.history;
    final visible = reports
        .where(
          (report) => (report.status == FaultReportStatus.completed) == history,
        )
        .toList();

    final machineIds = {
      if (history)
        for (final report in visible)
          if (report.machineId case final id? when id.isNotEmpty) id,
    }.toList()..sort();
    final selectedMachine = machineIds.contains(_historyMachine)
        ? _historyMachine
        : null;
    if (history) {
      if (selectedMachine != null) {
        visible.retainWhere((report) => report.machineId == selectedMachine);
      }
      visible.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    }

    return ListView(
      key: PageStorageKey(_view),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        if (machineIds.isNotEmpty) ...[
          DropdownButton<String>(
            value: selectedMachine,
            isExpanded: true,
            hint: const Text('All machines'),
            items: [
              const DropdownMenuItem(child: Text('All machines')),
              for (final id in machineIds)
                DropdownMenuItem(
                  value: id,
                  child: Text(id, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) => setState(() => _historyMachine = id),
          ),
          const SizedBox(height: 12),
        ],
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Text(
              history ? 'No completed maintenance yet.' : 'No active reports.',
              textAlign: TextAlign.center,
            ),
          ),
        for (final report in visible)
          FaultReportCard(key: ValueKey(report.id), report: report),
      ],
    );
  }
}
