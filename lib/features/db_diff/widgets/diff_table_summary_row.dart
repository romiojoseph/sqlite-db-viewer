import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../models/table_diff_result.dart';

class DiffTableSummaryRow extends StatelessWidget {
  final TableDiffResult tableDiff;
  final VoidCallback onTap;

  const DiffTableSummaryRow({
    super.key,
    required this.tableDiff,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accentColor = switch (tableDiff.status) {
      TableDiffStatus.onlyInB => AppColors.success,
      TableDiffStatus.onlyInA => AppColors.error,
      TableDiffStatus.schemaChanged ||
      TableDiffStatus.dataChanged ||
      TableDiffStatus.hashOnlyChanged => AppColors.warning,
      TableDiffStatus.error => AppColors.error,
      TableDiffStatus.identical ||
      TableDiffStatus.emptyInBoth ||
      TableDiffStatus.hashOnlyIdentical ||
      TableDiffStatus.notCompared => Colors.transparent,
    };

    return Container(
      decoration: BoxDecoration(
        color: AppColors.neutral1,
        border: Border(
          left: BorderSide(color: accentColor, width: 3),
          bottom: const BorderSide(color: AppColors.neutral3),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          hoverColor: AppColors.neutral2,
          onTap: onTap,
          child: Padding(
            padding: AppSpacing.paddingSm,
            child: Row(
              children: [
                Text(
                  tableDiff.tableName,
                  style: AppTypography.body.copyWith(
                    fontWeight: FontWeight.w500,
                    color: AppColors.neutral8,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (tableDiff.statusMessage != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    tableDiff.statusMessage!,
                    style: AppTypography.label.copyWith(
                      color: AppColors.neutral7,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(width: AppSpacing.sm),
                _buildBadges(),
                const Spacer(),
                Text(
                  '${tableDiff.totalRowsA} rows (A) → ${tableDiff.totalRowsB} rows (B)',
                  style: AppTypography.label.copyWith(
                    color: AppColors.neutral8,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                const PhosphorIcon(
                  PhosphorIconsBold.caretRight,
                  size: 14,
                  color: AppColors.neutral6,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBadges() {
    switch (tableDiff.status) {
      case TableDiffStatus.identical:
      case TableDiffStatus.emptyInBoth:
        return _badge(
          'IDENTICAL',
          AppColors.success,
          PhosphorIconsDuotone.plusCircle,
        );
      case TableDiffStatus.hashOnlyIdentical:
        return _badge(
          'COUNT & HASH MATCH',
          AppColors.success,
          PhosphorIconsDuotone.plusCircle,
        );
      case TableDiffStatus.hashOnlyChanged:
        return _badge(
          'COUNT OR HASH MISMATCH',
          AppColors.warning,
          PhosphorIconsDuotone.info,
        );
      case TableDiffStatus.schemaChanged:
        return _badge(
          'SCHEMA CHANGED (${tableDiff.schemaDiff.totalDifferences})',
          AppColors.warning,
          PhosphorIconsDuotone.treeStructure,
        );
      case TableDiffStatus.onlyInA:
        return _badge('ONLY IN A', AppColors.error, PhosphorIconsBold.minus);
      case TableDiffStatus.onlyInB:
        return _badge('ONLY IN B', AppColors.success, PhosphorIconsBold.plus);
      case TableDiffStatus.notCompared:
        return _badge(
          'NOT COMPARED (EXCEEDS CAP)',
          AppColors.neutral9,
          PhosphorIconsDuotone.info,
        );
      case TableDiffStatus.error:
        return _badge('ERROR', AppColors.error, PhosphorIconsDuotone.info);
      case TableDiffStatus.dataChanged:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (tableDiff.addedRowCount > 0) ...[
              _badge(
                '+${tableDiff.addedRowCount} Added',
                AppColors.success,
                PhosphorIconsBold.plus,
              ),
              const SizedBox(width: AppSpacing.xxs),
            ],
            if (tableDiff.removedRowCount > 0) ...[
              _badge(
                '-${tableDiff.removedRowCount} Removed',
                AppColors.error,
                PhosphorIconsBold.minus,
              ),
              const SizedBox(width: AppSpacing.xxs),
            ],
            if (tableDiff.modifiedRowCount > 0) ...[
              _badge(
                '~${tableDiff.modifiedRowCount} Modified',
                AppColors.warning,
                PhosphorIconsDuotone.pencil,
              ),
            ],
          ],
        );
    }
  }

  Widget _badge(String label, Color color, Object svgIcon) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppSpacing.xxs),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PhosphorIcon(svgIcon, size: 10, color: color),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            label,
            style: AppTypography.tagline.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
