import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../data/models/column_filter.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_menu.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';

class _FilterRowState {
  bool isAnd;
  String column;
  FilterOperator operator;
  final TextEditingController valueController;

  _FilterRowState({
    this.isAnd = true,
    required this.column,
    this.operator = FilterOperator.equals,
    String initialValue = '',
  }) : valueController = TextEditingController(text: initialValue);

  void dispose() => valueController.dispose();
}

class MultiFilterPanel extends StatefulWidget {
  final List<String> columns;
  final List<ColumnFilter> initialFilters;
  final ValueChanged<List<ColumnFilter>> onApply;
  final VoidCallback onClose;

  const MultiFilterPanel({
    super.key,
    required this.columns,
    this.initialFilters = const [],
    required this.onApply,
    required this.onClose,
  });

  @override
  State<MultiFilterPanel> createState() => _MultiFilterPanelState();
}

class _MultiFilterPanelState extends State<MultiFilterPanel> {
  static const String _rawSqlKey = '__RAW_SQL__';

  static const List<FilterOperator> _operators = [
    FilterOperator.equals,
    FilterOperator.notEquals,
    FilterOperator.contains,
    FilterOperator.startsWith,
    FilterOperator.endsWith,
    FilterOperator.greaterThan,
    FilterOperator.lessThan,
    FilterOperator.greaterOrEqual,
    FilterOperator.lessOrEqual,
    FilterOperator.isNull,
    FilterOperator.isNotNull,
  ];

  final List<_FilterRowState> _rows = [];

  @override
  void initState() {
    super.initState();
    _syncFromInitial();
  }

  @override
  void didUpdateWidget(covariant MultiFilterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialFilters != oldWidget.initialFilters) {
      for (final r in _rows) {
        r.dispose();
      }
      _rows.clear();
      _syncFromInitial();
    }
  }

  void _syncFromInitial() {
    for (final f in widget.initialFilters) {
      if (f.operator == FilterOperator.rawSql) {
        _rows.add(
          _FilterRowState(
            isAnd: f.isAnd,
            column: _rawSqlKey,
            operator: FilterOperator.rawSql,
            initialValue: f.value,
          ),
        );
      } else if (f.operator == FilterOperator.inList) {
        _rows.add(
          _FilterRowState(
            isAnd: f.isAnd,
            column: f.column,
            operator: FilterOperator.equals,
            initialValue: f.values.join(', '),
          ),
        );
      } else {
        _rows.add(
          _FilterRowState(
            isAnd: f.isAnd,
            column: f.column,
            operator: f.operator,
            initialValue: f.value,
          ),
        );
      }
    }
    if (_rows.isEmpty && widget.columns.isNotEmpty) {
      _rows.add(_FilterRowState(column: widget.columns.first));
    }
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  String _operatorDisplay(FilterOperator op) {
    switch (op) {
      case FilterOperator.equals:
        return '= equals';
      case FilterOperator.notEquals:
        return '!= not equals';
      case FilterOperator.contains:
        return 'LIKE %..% contains';
      case FilterOperator.startsWith:
        return 'starts with';
      case FilterOperator.endsWith:
        return 'ends with';
      case FilterOperator.greaterThan:
        return '> greater than';
      case FilterOperator.lessThan:
        return '< less than';
      case FilterOperator.greaterOrEqual:
        return '>= greater or equal';
      case FilterOperator.lessOrEqual:
        return '<= less or equal';
      case FilterOperator.isNull:
        return 'IS NULL';
      case FilterOperator.isNotNull:
        return 'IS NOT NULL';
      case FilterOperator.inList:
      case FilterOperator.rawSql:
        return op.label;
    }
  }

  Future<void> _pickColumn(BuildContext targetCtx, _FilterRowState row) async {
    final box = targetCtx.findRenderObject() as RenderBox?;
    if (box == null) return;
    final pos = box.localToGlobal(Offset(0, box.size.height + 4));
    final selected = await showAppMenu<String>(
      context: context,
      position: pos,
      minWidth: 180,
      items: [
        for (final col in widget.columns)
          AppMenuItem<String>(value: col, label: col),
        const AppMenuItem<String>(value: _rawSqlKey, label: 'Raw SQL'),
      ],
    );
    if (selected != null && mounted) {
      setState(() {
        row.column = selected;
        if (selected == _rawSqlKey) {
          row.operator = FilterOperator.rawSql;
        } else if (row.operator == FilterOperator.rawSql) {
          row.operator = FilterOperator.equals;
        }
      });
    }
  }

  Future<void> _pickOperator(
    BuildContext targetCtx,
    _FilterRowState row,
  ) async {
    final box = targetCtx.findRenderObject() as RenderBox?;
    if (box == null) return;
    final pos = box.localToGlobal(Offset(0, box.size.height + 4));
    final selected = await showAppMenu<FilterOperator>(
      context: context,
      position: pos,
      minWidth: 190,
      items: _operators
          .map(
            (op) => AppMenuItem<FilterOperator>(
              value: op,
              label: _operatorDisplay(op),
            ),
          )
          .toList(),
    );
    if (selected != null && mounted) {
      setState(() => row.operator = selected);
    }
  }

  void _addRow() {
    if (widget.columns.isEmpty) return;
    setState(() {
      _rows.add(_FilterRowState(column: widget.columns.first));
    });
  }

  void _removeRow(int index) {
    setState(() {
      _rows[index].dispose();
      _rows.removeAt(index);
    });
  }

  void _apply() {
    final result = <ColumnFilter>[];
    for (final r in _rows) {
      final val = r.valueController.text;
      if (r.column == _rawSqlKey) {
        if (val.trim().isEmpty) continue;
        result.add(
          ColumnFilter(
            column: '',
            operator: FilterOperator.rawSql,
            value: val.trim(),
            isAnd: r.isAnd,
          ),
        );
      } else {
        final needsValue =
            r.operator != FilterOperator.isNull &&
            r.operator != FilterOperator.isNotNull;
        if (needsValue && val.isEmpty) continue;
        result.add(
          ColumnFilter(
            column: r.column,
            operator: r.operator,
            value: val,
            isAnd: r.isAnd,
          ),
        );
      }
    }
    widget.onApply(result);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 480,
      decoration: BoxDecoration(
        color: AppColors.neutral1,
        border: Border(left: BorderSide(color: AppColors.neutral4, width: 1.0)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            height: 50,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.neutral2,
              border: Border(
                bottom: BorderSide(color: AppColors.neutral0, width: 2.0),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Filter Conditions',
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.neutral8.withValues(alpha: 0.85),
                    ),
                  ),
                ),
                InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  onTap: widget.onClose,
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: AppSpacing.paddingXxs,
                    child: PhosphorIcon(
                      PhosphorIconsBold.x,
                      size: 16,
                      color: AppColors.neutral7,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Filter rows
          Expanded(
            child: ListView.separated(
              padding: AppSpacing.paddingMd,
              itemCount: _rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final row = _rows[index];
                final isRawSql = row.column == _rawSqlKey;
                final needsValue =
                    isRawSql ||
                    (row.operator != FilterOperator.isNull &&
                        row.operator != FilterOperator.isNotNull);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (index > 0) ...[
                          InkWell(
                            mouseCursor: SystemMouseCursors.click,
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => setState(() => row.isAnd = !row.isAnd),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: 4,
                              ),
                              decoration: ShapeDecoration(
                                color: AppColors.neutral3,
                                shape: ContinuousRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: const BorderSide(
                                    color: AppColors.neutral4,
                                  ),
                                ),
                              ),
                              child: Text(
                                row.isAnd ? 'AND' : 'OR',
                                style: AppTypography.tagline.copyWith(
                                  color: AppColors.neutral11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                        Expanded(
                          child: Builder(
                            builder: (btnCtx) => InkWell(
                              mouseCursor: SystemMouseCursors.click,
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => _pickColumn(btnCtx, row),
                              child: Container(
                                height: 32,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                ),
                                decoration: ShapeDecoration(
                                  color: AppColors.neutral2,
                                  shape: ContinuousRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    side: const BorderSide(
                                      color: AppColors.neutral4,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        isRawSql ? 'Raw SQL' : row.column,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.caption.copyWith(
                                          color: AppColors.neutral11,
                                        ),
                                      ),
                                    ),
                                    const PhosphorIcon(
                                      PhosphorIconsBold.caretDown,
                                      size: 12,
                                      color: AppColors.neutral8,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (!isRawSql) ...[
                          const SizedBox(width: AppSpacing.xs),
                          Builder(
                            builder: (btnCtx) => InkWell(
                              mouseCursor: SystemMouseCursors.click,
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => _pickOperator(btnCtx, row),
                              child: Container(
                                height: 32,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                ),
                                decoration: ShapeDecoration(
                                  color: AppColors.neutral2,
                                  shape: ContinuousRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    side: const BorderSide(
                                      color: AppColors.neutral4,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _operatorDisplay(
                                        _operators.contains(row.operator)
                                            ? row.operator
                                            : FilterOperator.equals,
                                      ),
                                      style: AppTypography.caption.copyWith(
                                        color: AppColors.neutral11,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    const PhosphorIcon(
                                      PhosphorIconsBold.caretDown,
                                      size: 12,
                                      color: AppColors.neutral8,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: AppSpacing.xs),
                        InkWell(
                          mouseCursor: SystemMouseCursors.click,
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => _removeRow(index),
                          child: const Padding(
                            padding: AppSpacing.paddingXxs,
                            child: PhosphorIcon(
                              PhosphorIconsBold.x,
                              size: 14,
                              color: AppColors.neutral8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (needsValue) ...[
                      const SizedBox(height: AppSpacing.xs),
                      AppTextField(
                        controller: row.valueController,
                        hintText: isRawSql
                            ? "e.g. status = 'paid' AND total_amount > 50"
                            : 'Value...',
                        size: AppInputSize.small,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),

          // Footer
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.neutral4, width: 1.0),
              ),
            ),
            child: Row(
              children: [
                AppButton(
                  label: 'Add filter',
                  customIcon: const PhosphorIcon(
                    PhosphorIconsBold.plus,
                    size: 14,
                  ),
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.small,
                  onPressed: _addRow,
                ),
                const Spacer(),
                AppButton(
                  label: 'Clear',
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.small,
                  onPressed: () => widget.onApply(const []),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppButton(
                  label: 'Apply',
                  variant: AppButtonVariant.primary,
                  size: AppButtonSize.small,
                  onPressed: _apply,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
