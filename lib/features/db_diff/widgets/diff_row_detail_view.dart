import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../core/utils/byte_formatter.dart';
import '../../../data/models/query_result.dart';
import '../../../features/data_grid/widgets/paginated_data_grid.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_chip.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../models/row_diff.dart';
import '../models/table_diff_result.dart';
import '../services/row_diff_service.dart';
import 'diff_column_change_row.dart';
import 'diff_schema_side_by_side_view.dart';

class DiffRowDetailView extends StatefulWidget {
  final TableDiffResult tableDiff;
  final VoidCallback onBack;

  const DiffRowDetailView({
    super.key,
    required this.tableDiff,
    required this.onBack,
  });

  @override
  State<DiffRowDetailView> createState() => _DiffRowDetailViewState();
}

class _DiffRowDetailViewState extends State<DiffRowDetailView> {
  RowDiffType? _selectedFilterType;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();
  Timer? _searchDebounce;
  String _searchQuery = '';
  late bool _showSchemaTab;

  @override
  void initState() {
    super.initState();
    final diff = widget.tableDiff;
    _showSchemaTab = !diff.schemaDiff.isIdentical && diff.totalChanges == 0;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _horizontalScrollController.dispose();
    _verticalScrollController.dispose();
    super.dispose();
  }

  void _exportDiffCsv() async {
    final csv = RowDiffService.generateDiffCsv(widget.tableDiff);
    final bytes = Uint8List.fromList(utf8.encode(csv));

    final uri = await FilePickerPlatform.instance.saveFile(
      dialogTitle: 'Export Table Diff to CSV',
      fileName: '${widget.tableDiff.tableName}_diff.csv',
      bytes: bytes,
      mimeType: 'text/csv',
    );

    if (uri == null) return;

    final path = uri.toFilePath();

    try {
      final file = File(path);
      await file.writeAsBytes(bytes);
    } catch (_) {}

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Exported diff to $path'),
          backgroundColor: AppColors.neutral3,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() => _searchQuery = value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final diff = widget.tableDiff;
    final q = _searchQuery.toLowerCase();

    final filteredDiffs = diff.rowDiffs.where((r) {
      if (_selectedFilterType != null && r.type != _selectedFilterType) {
        return false;
      }
      if (q.isNotEmpty) {
        final matchesPk = r.primaryKeyLabel.toLowerCase().contains(q);
        final matchesCols = r.changedColumns.any(
          (c) =>
              c.columnName.toLowerCase().contains(q) ||
              c.oldValue.toString().toLowerCase().contains(q) ||
              c.newValue.toString().toLowerCase().contains(q),
        );
        return matchesPk || matchesCols;
      }
      return true;
    }).toList();

    return Container(
      color: AppColors.neutral1,
      child: Column(
        children: [
          Container(
            padding: AppSpacing.paddingSm,
            decoration: const BoxDecoration(
              color: AppColors.neutral2,
              border: Border(bottom: BorderSide(color: AppColors.neutral3)),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const PhosphorIcon(
                    PhosphorIconsBold.caretLeft,
                    size: 16,
                    color: AppColors.neutral11,
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: widget.onBack,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  diff.tableName,
                  style: AppTypography.subtitle.copyWith(
                    fontWeight: FontWeight.w500,
                    color: AppColors.neutral9,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '(${diff.totalChanges} total changes)',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.neutral7,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                AppButton(
                  label: 'Schema (${diff.schemaDiff.totalDifferences})',
                  variant: _showSchemaTab
                      ? AppButtonVariant.primary
                      : AppButtonVariant.outline,
                  size: AppButtonSize.small,
                  onPressed: () => setState(() => _showSchemaTab = true),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppButton(
                  label: 'Rows (${diff.totalChanges})',
                  variant: !_showSchemaTab
                      ? AppButtonVariant.primary
                      : AppButtonVariant.outline,
                  size: AppButtonSize.small,
                  onPressed: () => setState(() => _showSchemaTab = false),
                ),
                const Spacer(),
                AppButton(
                  label: 'Export Diff CSV',
                  customIcon: const PhosphorIcon(
                    PhosphorIconsDuotone.export,
                    size: 14,
                  ),
                  variant: AppButtonVariant.outline,
                  size: AppButtonSize.small,
                  onPressed: _exportDiffCsv,
                ),
              ],
            ),
          ),
          if (_showSchemaTab)
            Expanded(
              child: DiffSchemaSideBySideView(schemaDiff: diff.schemaDiff),
            )
          else ...[
            if (diff.statusMessage != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xxs,
                ),
                color: AppColors.warning.withValues(alpha: 0.1),
                child: Text(
                  diff.statusMessage!,
                  style: AppTypography.tagline.copyWith(
                    color: AppColors.warning,
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              decoration: const BoxDecoration(
                color: AppColors.neutral2,
                border: Border(bottom: BorderSide(color: AppColors.neutral3)),
              ),
              child: Row(
                children: [
                  _buildFilterChip(
                    label: 'All (${diff.rowDiffs.length})',
                    isSelected: _selectedFilterType == null,
                    onTap: () => setState(() => _selectedFilterType = null),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _buildFilterChip(
                    label: '+ Added (${diff.addedRowCount})',
                    isSelected: _selectedFilterType == RowDiffType.added,
                    color: AppColors.success,
                    onTap: () =>
                        setState(() => _selectedFilterType = RowDiffType.added),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _buildFilterChip(
                    label: '- Removed (${diff.removedRowCount})',
                    isSelected: _selectedFilterType == RowDiffType.removed,
                    color: AppColors.error,
                    onTap: () => setState(
                      () => _selectedFilterType = RowDiffType.removed,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _buildFilterChip(
                    label: '~ Modified (${diff.modifiedRowCount})',
                    isSelected: _selectedFilterType == RowDiffType.modified,
                    color: AppColors.warning,
                    onTap: () => setState(
                      () => _selectedFilterType = RowDiffType.modified,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 220,
                    height: 28,
                    child: TextField(
                      controller: _searchController,
                      style: AppTypography.tagline.copyWith(
                        color: AppColors.neutral12,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Filter diff rows...',
                        hintStyle: AppTypography.tagline.copyWith(
                          color: AppColors.neutral9,
                        ),
                        prefixIcon: const Padding(
                          padding: EdgeInsets.all(6.0),
                          child: PhosphorIcon(
                            PhosphorIconsDuotone.magnifyingGlass,
                            size: 14,
                            color: AppColors.neutral9,
                          ),
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const PhosphorIcon(
                                  PhosphorIconsBold.x,
                                  size: 12,
                                  color: AppColors.neutral10,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed: () {
                                  _searchDebounce?.cancel();
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.xxs),
                          borderSide: const BorderSide(
                            color: AppColors.neutral5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xxs,
                        ),
                      ),
                      onChanged: _onSearchChanged,
                    ),
                  ),
                ],
              ),
            ),
            if (diff.isCapped)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xxs,
                ),
                color: AppColors.neutral3,
                child: Text(
                  'Showing first ${diff.maxCap} differences. Use "Export Diff CSV" to inspect all changes.',
                  style: AppTypography.tagline.copyWith(
                    fontSize: 10,
                    color: AppColors.neutral10,
                  ),
                ),
              ),
            Expanded(
              child: filteredDiffs.isEmpty
                  ? Center(
                      child: Text(
                        'No matching row differences found.',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.neutral9,
                        ),
                      ),
                    )
                  : _buildRowDiffTable(filteredDiffs),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    Color? color,
  }) {
    return AppChip(
      label: label,
      color: color,
      isSelected: isSelected,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxxs,
      ),
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildRowDiffTable(List<RowDiff> rows) {
    final columns = <String>{};
    for (final row in rows) {
      final data = row.rowDataB ?? row.rowDataA;
      if (data != null) {
        columns.addAll(data.keys);
      }
      for (final c in row.changedColumns) {
        columns.add(c.columnName);
      }
    }
    final colList = columns.toList();
    final gridColumns = ['Status', 'PK', ...colList];
    final gridRows = <List<dynamic>>[];

    for (final row in rows) {
      if (row.isModified) {
        final dataA = row.rowDataA ?? {};
        final dataB = row.rowDataB ?? {};
        gridRows.add([
          '- (A)',
          row.primaryKeyLabel,
          ...colList.map((c) => dataA[c]),
        ]);
        gridRows.add([
          '+ (B)',
          row.primaryKeyLabel,
          ...colList.map((c) => dataB[c]),
        ]);
      } else {
        final isAdded = row.isAdded;
        final data = (isAdded ? row.rowDataB : row.rowDataA) ?? {};
        gridRows.add([
          isAdded ? '+ Added' : '- Removed',
          row.primaryKeyLabel,
          ...colList.map((c) => data[c]),
        ]);
      }
    }

    final result = QueryResult(
      columns: gridColumns,
      rows: gridRows,
      totalRows: gridRows.length,
    );

    return PaginatedDataGrid(
      result: result,
      totalRows: gridRows.length,
      exportDefaultName: '${widget.tableDiff.tableName}_diff.csv',
      rowColorBuilder: (_, row) {
        if (row.isEmpty) return null;
        final status = row[0];
        if (status == '+ Added' || status == '+ (B)') {
          return AppColors.success.withValues(alpha: 0.14);
        }
        if (status == '- Removed' || status == '- (A)') {
          return AppColors.error.withValues(alpha: 0.14);
        }
        return null;
      },
    );
  }

  // ignore: unused_element
  Widget _buildTableHeaderCell(String label, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: const BoxDecoration(
        border: Border(right: BorderSide(color: AppColors.neutral3)),
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          fontWeight: FontWeight.w600,
          color: AppColors.neutral10,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  // ignore: unused_element
  Widget _buildTableRow(RowDiff row, List<String> colList) {
    if (row.isModified) {
      final changedCols = {for (final c in row.changedColumns) c.columnName};
      final dataA = row.rowDataA ?? {};
      final dataB = row.rowDataB ?? {};
      return Column(
        children: [
          _buildSingleDiffLine(
            prefix: '- (A)',
            prefixColor: AppColors.error,
            rowTint: AppColors.error.withValues(alpha: 0.14),
            pkLabel: row.primaryKeyLabel,
            data: dataA,
            colList: colList,
            highlightCols: changedCols,
            highlightColor: AppColors.error.withValues(alpha: 0.24),
          ),
          _buildSingleDiffLine(
            prefix: '+ (B)',
            prefixColor: AppColors.success,
            rowTint: AppColors.success.withValues(alpha: 0.14),
            pkLabel: row.primaryKeyLabel,
            data: dataB,
            colList: colList,
            highlightCols: changedCols,
            highlightColor: AppColors.success.withValues(alpha: 0.24),
          ),
        ],
      );
    }

    final isAdded = row.isAdded;
    return _buildSingleDiffLine(
      prefix: isAdded ? '+ Added' : '- Removed',
      prefixColor: isAdded ? AppColors.success : AppColors.error,
      rowTint: (isAdded ? AppColors.success : AppColors.error).withValues(
        alpha: 0.14,
      ),
      pkLabel: row.primaryKeyLabel,
      data: (isAdded ? row.rowDataB : row.rowDataA) ?? {},
      colList: colList,
    );
  }

  Widget _buildSingleDiffLine({
    required String prefix,
    required Color prefixColor,
    required Color rowTint,
    required String pkLabel,
    required Map<String, dynamic> data,
    required List<String> colList,
    Set<String> highlightCols = const {},
    Color? highlightColor,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: rowTint,
        border: Border(
          left: BorderSide(color: prefixColor, width: 3),
          bottom: const BorderSide(color: AppColors.neutral3),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildTableCell(
              width: 100,
              child: Text(
                prefix,
                style: AppTypography.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: prefixColor,
                ),
              ),
            ),
            _buildTableCell(
              width: 140,
              child: SelectableText(
                pkLabel,
                style: AppTypography.caption.copyWith(
                  fontFamily: 'monospace',
                  color: AppColors.neutral11,
                ),
              ),
            ),
            ...colList.map((colName) {
              final isHighlighted = highlightCols.contains(colName);
              return _buildTableCell(
                width: 180,
                bgColor: isHighlighted ? highlightColor : null,
                child: SelectableText(
                  _formatCellValue(data[colName]),
                  style: AppTypography.caption.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: isHighlighted
                        ? FontWeight.w600
                        : FontWeight.normal,
                    color: AppColors.neutral11,
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildTableCell({
    required double width,
    required Widget child,
    Color? bgColor,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        border: const Border(right: BorderSide(color: AppColors.neutral3)),
      ),
      alignment: Alignment.centerLeft,
      child: child,
    );
  }

  String _formatCellValue(dynamic val) {
    if (val == null) return 'NULL';
    if (val is Uint8List) {
      return 'BLOB (${ByteFormatter.formatSize(val.length)})';
    }
    return val.toString();
  }

  // ignore: unused_element
  Widget _buildRowDiffCard(RowDiff row) {
    Color badgeColor;
    String badgeText;
    Object badgeIcon;

    if (row.isAdded) {
      badgeColor = AppColors.success;
      badgeText = 'Added';
      badgeIcon = PhosphorIconsDuotone.plusCircle;
    } else if (row.isRemoved) {
      badgeColor = AppColors.error;
      badgeText = 'Removed';
      badgeIcon = PhosphorIconsBold.minus;
    } else {
      badgeColor = AppColors.warning;
      badgeText = 'Modified (${row.changedColumns.length})';
      badgeIcon = PhosphorIconsDuotone.pencil;
    }

    final fullData = row.rowDataB ?? row.rowDataA ?? {};

    return Container(
      padding: AppSpacing.paddingSm,
      decoration: BoxDecoration(
        color: AppColors.neutral1,
        border: Border(
          left: BorderSide(color: badgeColor, width: 3),
          bottom: const BorderSide(color: AppColors.neutral3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PhosphorIcon(badgeIcon, size: 16, color: badgeColor),
                  const SizedBox(width: AppSpacing.xxs),
                  Text(
                    badgeText,
                    style: AppTypography.caption.copyWith(
                      fontWeight: FontWeight.w500,
                      color: badgeColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: SelectableText(
                  row.primaryKeyLabel,
                  style: AppTypography.body.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                    color: AppColors.neutral8,
                  ),
                  maxLines: 1,
                ),
              ),
            ],
          ),
          if (row.isModified) ...[
            const SizedBox(height: AppSpacing.xs),
            for (final colDiff in row.changedColumns)
              DiffColumnChangeRow(columnDiff: colDiff),
          ] else ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: fullData.entries.map((e) {
                final rawValStr = e.value == null
                    ? 'NULL'
                    : (e.value is Uint8List
                          ? ByteFormatter.toHexSnippet(e.value as Uint8List)
                          : e.value.toString());
                final valStr = rawValStr.length > 150
                    ? '${rawValStr.substring(0, 150)}...'
                    : rawValStr;
                final Color valColor = row.isAdded
                    ? AppColors.success
                    : AppColors.error;

                return Container(
                  constraints: const BoxConstraints(maxWidth: 480),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 3.0,
                  ),
                  decoration: ShapeDecoration(
                    color: AppColors.neutral1,
                    shape: ContinuousRectangleBorder(
                      borderRadius: BorderRadius.circular(8.0),
                      side: const BorderSide(
                        color: AppColors.neutral4,
                        width: 1.0,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${e.key}: ',
                        style: AppTypography.caption.copyWith(
                          fontWeight: FontWeight.w500,
                          color: AppColors.neutral7,
                        ),
                      ),
                      Flexible(
                        child: SelectableText(
                          valStr,
                          style: AppTypography.caption.copyWith(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w500,
                            color: rawValStr == 'NULL'
                                ? AppColors.neutral8
                                : valColor,
                            fontStyle: rawValStr == 'NULL'
                                ? FontStyle.italic
                                : FontStyle.normal,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
