import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../models/app_tab.dart';

class TabItem extends StatelessWidget {
  final AppTab tab;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const TabItem({
    super.key,
    required this.tab,
    required this.isSelected,
    required this.onTap,
    required this.onClose,
  });

  Widget _buildIcon(Color color) {
    switch (tab.type) {
      case AppTabType.tableData:
        return PhosphorIcon(PhosphorIconsDuotone.table, size: 14, color: color);
      case AppTabType.tableSchema:
        return PhosphorIcon(
          PhosphorIconsDuotone.fileSql,
          size: 14,
          color: color,
        );
      case AppTabType.customQuery:
        return PhosphorIcon(
          PhosphorIconsDuotone.terminalWindow,
          size: 14,
          color: color,
        );
      case AppTabType.schemaGraph:
        return PhosphorIcon(PhosphorIconsDuotone.graph, size: 14, color: color);
      case AppTabType.globalSearch:
        return PhosphorIcon(
          PhosphorIconsDuotone.listMagnifyingGlass,
          size: 14,
          color: color,
        );
      case AppTabType.diffChecker:
        return PhosphorIcon(
          PhosphorIconsDuotone.treeStructure,
          size: 14,
          color: color,
        );
      case AppTabType.sqlVisualizer:
        return PhosphorIcon(
          PhosphorIconsDuotone.fileCode,
          size: 14,
          color: color,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final iconColor = isSelected ? AppColors.neutral8 : AppColors.neutral9;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.0, vertical: 3.0),
      child: Material(
        color: isSelected ? AppColors.neutral3 : Colors.transparent,
        shape: ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
          side: isSelected
              ? BorderSide(color: AppColors.neutral3, width: 1.0)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: AppColors.neutral3,
          child: Container(
            height: 32,
            constraints: const BoxConstraints(maxWidth: 220, minWidth: 48),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 4.0,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildIcon(iconColor),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    tab.title,
                    style: AppTypography.caption.copyWith(
                      fontWeight: isSelected
                          ? FontWeight.w500
                          : FontWeight.w400,
                      color: isSelected
                          ? AppColors.neutral10
                          : AppColors.neutral7,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  customBorder: const ContinuousRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  onTap: onClose,
                  child: Padding(
                    padding: AppSpacing.paddingXxxs,
                    child: PhosphorIcon(
                      PhosphorIconsBold.x,
                      size: 12,
                      color: isSelected
                          ? AppColors.neutral7
                          : AppColors.neutral5,
                    ),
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
