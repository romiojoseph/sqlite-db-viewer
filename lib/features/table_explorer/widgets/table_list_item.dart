import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../data/models/db_table.dart';
import '../../../theme/app_theme.dart';

class TableListItem extends StatefulWidget {
  final DbTable table;
  final bool isSelected;
  final VoidCallback onTap;

  const TableListItem({
    super.key,
    required this.table,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<TableListItem> createState() => _TableListItemState();
}

class _TableListItemState extends State<TableListItem> {
  bool _isHovered = false;

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  @override
  Widget build(BuildContext context) {
    final table = widget.table;
    final isSelected = widget.isSelected;
    final rowCountStr = table.rowCount != null
        ? NumberFormat.compact().format(table.rowCount)
        : null;
    final sizeStr = table.sizeBytes != null
        ? _formatBytes(table.sizeBytes!)
        : null;
    final badgeText = (_isHovered && sizeStr != null) ? sizeStr : rowCountStr;

    final selectedBg = AppColors.neutral3;
    final selectedBorder = AppColors.neutral0;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      child: Material(
        color: isSelected ? selectedBg : Colors.transparent,
        shape: ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
          side: isSelected
              ? BorderSide(color: selectedBorder, width: 2.0)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHover: (hovered) {
            if (_isHovered != hovered) {
              setState(() => _isHovered = hovered);
            }
          },
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: isSelected ? null : AppColors.neutral3,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: [
                PhosphorIcon(
                  table.isView
                      ? PhosphorIconsDuotone.layout
                      : PhosphorIconsDuotone.table,
                  size: 16,
                  color: isSelected ? AppColors.info : AppColors.neutral7,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    table.name,
                    style: AppTypography.caption.copyWith(
                      fontWeight: isSelected
                          ? FontWeight.w500
                          : FontWeight.w400,
                      color: isSelected
                          ? AppColors.neutral9
                          : AppColors.neutral7,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (badgeText != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xxxs,
                    ),
                    decoration: ShapeDecoration(
                      color: AppColors.neutral3,
                      shape: ContinuousRectangleBorder(
                        borderRadius: BorderRadius.circular(16.0),
                      ),
                    ),
                    child: Text(
                      badgeText,
                      style: AppTypography.tagline.copyWith(
                        color: AppColors.neutral7,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
