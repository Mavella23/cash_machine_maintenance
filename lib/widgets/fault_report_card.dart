import 'package:flutter/material.dart';

import '../models/fault_report_model.dart';

class FaultReportCard extends StatelessWidget {
  const FaultReportCard({super.key, required this.report, this.action});

  final FaultReportModel report;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final machine = switch (report.machineId) {
      final String id when id.isNotEmpty => '${report.machineType.code} · $id',
      _ => report.machineType.code,
    };
    final (background, foreground) = switch (report.status) {
      FaultReportStatus.pending => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      FaultReportStatus.inProgress => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      FaultReportStatus.completed => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
    };
    final dates = MaterialLocalizations.of(context);
    final submitted = dates.formatCompactDate(report.createdAt.toLocal());
    final updated = dates.formatCompactDate(report.updatedAt.toLocal());

    final details = ExpansionTile(
      key: PageStorageKey(report.id),
      title: Text(machine),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              report.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      report.status.label,
                      style: TextStyle(color: foreground),
                    ),
                  ),
                ),
                Text(
                  report.status == FaultReportStatus.completed
                      ? 'Completed $updated'
                      : 'Reported $submitted',
                ),
              ],
            ),
          ],
        ),
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Text(report.description),
        const SizedBox(height: 8),
        Text('Last updated $updated'),
        if (report.location case final point?)
          SelectionArea(
            child: Text(
              'GPS: ${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
            ),
          ),
        if (report.photoUrl case final url? when url.isNotEmpty) ...[
          const SizedBox(height: 12),
          Image.network(
            url,
            height: 200,
            fit: BoxFit.contain,
            semanticLabel: 'Fault photo',
            errorBuilder: (_, _, _) =>
                const Text('Could not load the fault photo.'),
          ),
        ],
      ],
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          details,
          if (action case final button?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Align(alignment: Alignment.centerRight, child: button),
            ),
        ],
      ),
    );
  }
}
