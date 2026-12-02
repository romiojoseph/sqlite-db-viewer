import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../shared/widgets/empty_state.dart';

class DiffEmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final Object svgIcon;

  const DiffEmptyState({
    super.key,
    required this.title,
    required this.subtitle,
    this.svgIcon = PhosphorIconsDuotone.treeStructure,
  });

  factory DiffEmptyState.identical() {
    return const DiffEmptyState(
      svgIcon: PhosphorIconsDuotone.plusCircle,
      title: 'Databases are Identical',
      subtitle: 'No differences found across all selected tables and schemas.',
    );
  }

  factory DiffEmptyState.noTablesSelected() {
    return const DiffEmptyState(
      svgIcon: PhosphorIconsDuotone.table,
      title: 'No Tables Selected',
      subtitle: 'Select at least one table above to run comparison.',
    );
  }

  factory DiffEmptyState.setupRequired() {
    return const DiffEmptyState(
      svgIcon: PhosphorIconsDuotone.treeStructure,
      title: 'Select Two Databases',
      subtitle:
          'Choose Database A and Database B above to compare schema and data differences.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return EmptyState(svgIcon: svgIcon, title: title, subtitle: subtitle);
  }
}
