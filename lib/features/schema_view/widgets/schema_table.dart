import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../data/models/db_foreign_key.dart';
import '../../../data/models/db_table.dart';
import '../../../data/models/db_trigger.dart';
import '../../../data/models/query_result.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../../data_grid/widgets/paginated_data_grid.dart';

enum TablePropertySection {
  columns,
  keys,
  foreignKeys,
  indexes,
  references,
  triggers,
  ddl,
  virtualStats,
}

class InboundReference {
  final String sourceTable;
  final DbForeignKey foreignKey;

  const InboundReference({required this.sourceTable, required this.foreignKey});
}

class SchemaTable extends StatefulWidget {
  final DbTable table;
  final List<DbTable> allTables;
  final List<DbTrigger> triggers;
  final ValueChanged<String>? onNavigateToTable;

  const SchemaTable({
    super.key,
    required this.table,
    this.allTables = const [],
    this.triggers = const [],
    this.onNavigateToTable,
  });

  @override
  State<SchemaTable> createState() => _SchemaTableState();
}

class _SchemaTableState extends State<SchemaTable> {
  TablePropertySection _selectedSection = TablePropertySection.columns;
  final TextEditingController _columnSearchController = TextEditingController();
  String _columnSearchQuery = '';

  @override
  void dispose() {
    _columnSearchController.dispose();
    super.dispose();
  }

  List<InboundReference> get _inboundReferences {
    final refs = <InboundReference>[];
    for (final otherTable in widget.allTables) {
      for (final fk in otherTable.foreignKeys) {
        if (fk.table.toLowerCase() == widget.table.name.toLowerCase()) {
          refs.add(
            InboundReference(sourceTable: otherTable.name, foreignKey: fk),
          );
        }
      }
    }
    return refs;
  }

  List<DbTrigger> get _tableTriggers {
    return widget.triggers
        .where(
          (t) => t.tableName.toLowerCase() == widget.table.name.toLowerCase(),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final inboundRefs = _inboundReferences;
    final tableTriggers = _tableTriggers;
    final primaryKeys = widget.table.columns
        .where((c) => c.isPrimaryKey)
        .toList();
    final uniqueIndexes = widget.table.indexes.where((i) => i.unique).toList();
    final totalKeysCount = primaryKeys.length + uniqueIndexes.length;

    return Container(
      color: AppColors.neutral1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left Property Navigation Sidebar
          Container(
            width: 190,
            decoration: const BoxDecoration(
              color: AppColors.neutral2,
              border: Border(
                right: BorderSide(color: AppColors.neutral3, width: 2.0),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Table Info
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppColors.neutral3, width: 2.0),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.table.name,
                          style: AppTypography.body.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.neutral8,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),

                // Navigation Items List
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    children: [
                      _buildNavItem(
                        section: TablePropertySection.columns,
                        svgIcon: PhosphorIconsDuotone.table,
                        label: 'Columns',
                        count: widget.table.columns.length,
                      ),
                      _buildNavItem(
                        section: TablePropertySection.keys,
                        svgIcon: PhosphorIconsDuotone.key,
                        label: 'Keys',
                        count: totalKeysCount,
                      ),
                      _buildNavItem(
                        section: TablePropertySection.foreignKeys,
                        svgIcon: PhosphorIconsDuotone.splitHorizontal,
                        label: 'Foreign Keys',
                        count: widget.table.foreignKeys.length,
                      ),
                      _buildNavItem(
                        section: TablePropertySection.indexes,
                        svgIcon: PhosphorIconsDuotone.treeStructure,
                        label: 'Indexes',
                        count: widget.table.indexes.length,
                      ),
                      _buildNavItem(
                        section: TablePropertySection.references,
                        svgIcon: PhosphorIconsDuotone.treeStructure,
                        label: 'References',
                        count: inboundRefs.length,
                      ),
                      _buildNavItem(
                        section: TablePropertySection.triggers,
                        svgIcon: PhosphorIconsFill.play,
                        label: 'Triggers',
                        count: tableTriggers.length,
                      ),
                      _buildNavItem(
                        section: TablePropertySection.ddl,
                        svgIcon: PhosphorIconsDuotone.fileSql,
                        label: 'DDL',
                      ),
                      _buildNavItem(
                        section: TablePropertySection.virtualStats,
                        svgIcon: PhosphorIconsDuotone.info,
                        label: 'Virtual / Stats',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Right Content Area
          Expanded(
            child: _buildSectionContent(
              inboundRefs: inboundRefs,
              tableTriggers: tableTriggers,
              primaryKeys: primaryKeys,
              uniqueIndexes: uniqueIndexes,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    required TablePropertySection section,
    Object? svgIcon,
    IconData? icon,
    required String label,
    int? count,
  }) {
    final isSelected = _selectedSection == section;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 1,
      ),
      child: Material(
        color: isSelected ? AppColors.neutral3 : Colors.transparent,
        shape: ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: isSelected
              ? const BorderSide(color: AppColors.neutral0, width: 2)
              : BorderSide.none,
        ),
        child: InkWell(
          customBorder: const ContinuousRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
          hoverColor: AppColors.neutral3,
          onTap: () => setState(() => _selectedSection = section),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: [
                if (svgIcon != null)
                  PhosphorIcon(
                    svgIcon,
                    size: 16,
                    color: isSelected ? AppColors.info : AppColors.neutral7,
                  )
                else if (icon != null)
                  Icon(
                    icon,
                    size: 16,
                    color: isSelected ? AppColors.info : AppColors.neutral7,
                  ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.caption.copyWith(
                      fontWeight: isSelected
                          ? FontWeight.w500
                          : FontWeight.normal,
                      color: isSelected
                          ? AppColors.neutral8
                          : AppColors.neutral7,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (count != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xxxs,
                    ),
                    decoration: ShapeDecoration(
                      color: AppColors.neutral4,
                      shape: ContinuousRectangleBorder(
                        borderRadius: BorderRadius.circular(16.0),
                      ),
                    ),
                    child: Text(
                      '$count',
                      style: AppTypography.tagline.copyWith(
                        color: AppColors.neutral8,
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

  Widget _buildSectionContent({
    required List<InboundReference> inboundRefs,
    required List<DbTrigger> tableTriggers,
    required List<dynamic> primaryKeys,
    required List<dynamic> uniqueIndexes,
  }) {
    switch (_selectedSection) {
      case TablePropertySection.columns:
        return _buildColumnsView();
      case TablePropertySection.keys:
        return _buildKeysView(primaryKeys, uniqueIndexes);
      case TablePropertySection.foreignKeys:
        return _buildForeignKeysView();
      case TablePropertySection.indexes:
        return _buildIndexesView();
      case TablePropertySection.references:
        return _buildReferencesView(inboundRefs);
      case TablePropertySection.triggers:
        return _buildTriggersView(tableTriggers);
      case TablePropertySection.ddl:
        return _buildDdlView();
      case TablePropertySection.virtualStats:
        return _buildVirtualStatsView(inboundRefs, tableTriggers);
    }
  }

  Widget _buildColumnsView() {
    final filtered = widget.table.columns.where((col) {
      if (_columnSearchQuery.isEmpty) return true;
      final q = _columnSearchQuery.toLowerCase();
      return col.name.toLowerCase().contains(q) ||
          col.type.toLowerCase().contains(q);
    }).toList();

    return PaginatedDataGrid(
      result: QueryResult(
        columns: const ['Name', 'Type', 'Nullable', 'Default', 'PK'],
        rows: filtered
            .map(
              (col) => <dynamic>[
                col.name,
                col.type.isEmpty ? 'ANY' : col.type,
                col.notNull ? 'NOT NULL' : 'NULL',
                col.defaultValue,
                col.isPrimaryKey ? 'PK' : '',
              ],
            )
            .toList(),
      ),
      totalRows: filtered.length,
      trailingHeaderAction: SizedBox(
        width: 220,
        child: AppTextField(
          controller: _columnSearchController,
          hintText: 'Filter columns...',
          size: AppInputSize.small,
          customPrefixIcon: const PhosphorIcon(
            PhosphorIconsDuotone.magnifyingGlass,
            size: 14,
            color: AppColors.neutral7,
          ),
          suffixIcon: _columnSearchQuery.isNotEmpty
              ? InkWell(
                  onTap: () {
                    _columnSearchController.clear();
                    setState(() => _columnSearchQuery = '');
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: const Padding(
                    padding: AppSpacing.paddingXxs,
                    child: PhosphorIcon(
                      PhosphorIconsBold.x,
                      size: 12,
                      color: AppColors.neutral7,
                    ),
                  ),
                )
              : null,
          onChanged: (v) => setState(() => _columnSearchQuery = v),
        ),
      ),
    );
  }

  Widget _buildSchemaGrid({
    required List<String> columns,
    required List<List<dynamic>> rows,
    Set<String> linkColumns = const {},
    void Function(String column, dynamic value)? onLinkTap,
  }) {
    return PaginatedDataGrid(
      result: QueryResult(columns: columns, rows: rows),
      totalRows: rows.length,
      linkColumns: linkColumns,
      onLinkTap: onLinkTap,
    );
  }

  Widget _buildKeysView(
    List<dynamic> primaryKeys,
    List<dynamic> uniqueIndexes,
  ) {
    final rows = <List<dynamic>>[
      for (final col in primaryKeys)
        [
          'PRIMARY KEY',
          col.name,
          col.type.isEmpty ? 'TEXT' : col.type,
          col.notNull ? 'NOT NULL' : 'NULL',
          col.defaultValue,
        ],
      for (final idx in uniqueIndexes)
        ['UNIQUE', idx.name, 'INDEX', 'NOT NULL', idx.sql],
    ];
    return _buildSchemaGrid(
      columns: const ['Constraint', 'Name', 'Type', 'Nullability', 'Details'],
      rows: rows,
    );
  }

  Widget _buildForeignKeysView() {
    final rows = widget.table.foreignKeys
        .map(
          (fk) => <dynamic>[fk.from, fk.table, fk.to, fk.onUpdate, fk.onDelete],
        )
        .toList();
    return _buildSchemaGrid(
      columns: const [
        'Column',
        'References Table',
        'To Column',
        'On Update',
        'On Delete',
      ],
      rows: rows,
      linkColumns: const {'References Table'},
      onLinkTap: widget.onNavigateToTable != null
          ? (_, val) => widget.onNavigateToTable!(val.toString())
          : null,
    );
  }

  Widget _buildIndexesView() {
    final rows = widget.table.indexes
        .map(
          (idx) => <dynamic>[
            idx.name,
            idx.unique ? 'UNIQUE' : 'INDEX',
            idx.columns.join(', '),
            idx.sql,
          ],
        )
        .toList();
    return _buildSchemaGrid(
      columns: const ['Index Name', 'Unique', 'Columns', 'SQL'],
      rows: rows,
    );
  }

  Widget _buildReferencesView(List<InboundReference> inboundRefs) {
    final rows = inboundRefs
        .map(
          (ref) => <dynamic>[
            ref.sourceTable,
            ref.foreignKey.from,
            ref.foreignKey.to,
            ref.foreignKey.onUpdate,
            ref.foreignKey.onDelete,
          ],
        )
        .toList();
    return _buildSchemaGrid(
      columns: const [
        'Source Table',
        'Source Column',
        'Target Column',
        'On Update',
        'On Delete',
      ],
      rows: rows,
      linkColumns: const {'Source Table'},
      onLinkTap: widget.onNavigateToTable != null
          ? (_, val) => widget.onNavigateToTable!(val.toString())
          : null,
    );
  }

  Widget _buildTriggersView(List<DbTrigger> tableTriggers) {
    final rows = tableTriggers
        .map((trg) => <dynamic>[trg.name, trg.tableName, trg.sql])
        .toList();
    return _buildSchemaGrid(
      columns: const ['Trigger Name', 'Table', 'SQL'],
      rows: rows,
    );
  }

  Widget _buildDdlView() {
    final ddlSql = widget.table.sql ?? '-- No DDL available';

    return SingleChildScrollView(
      padding: AppSpacing.paddingLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DDL SQL Definition',
            style: AppTypography.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.neutral8,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: double.infinity,
            padding: AppSpacing.paddingMd,
            decoration: ShapeDecoration(
              color: AppColors.neutral2,
              shape: ContinuousRectangleBorder(
                borderRadius: BorderRadius.circular(20.0),
                side: const BorderSide(color: AppColors.neutral4, width: 1.0),
              ),
            ),
            child: SelectableText(
              ddlSql,
              style: AppTypography.body.copyWith(color: AppColors.neutral8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVirtualStatsView(
    List<dynamic> primaryKeys,
    List<DbTrigger> tableTriggers,
  ) {
    final isVirtual =
        widget.table.sql != null &&
        widget.table.sql!.toUpperCase().contains('VIRTUAL TABLE');
    final rows = <List<dynamic>>[
      ['Object Type', widget.table.isView ? 'VIEW' : 'TABLE'],
      ['Virtual Table', isVirtual ? 'Yes (Extension / FTS)' : 'No (Standard)'],
      ['Approximate Row Count', widget.table.rowCount?.toString() ?? 'Unknown'],
      ['Total Columns', widget.table.columns.length.toString()],
      ['Primary Key Columns', primaryKeys.length.toString()],
      ['Foreign Keys Outgoing', widget.table.foreignKeys.length.toString()],
      ['Defined Indexes', widget.table.indexes.length.toString()],
      ['Defined Triggers', tableTriggers.length.toString()],
    ];
    return _buildSchemaGrid(columns: const ['Property', 'Value'], rows: rows);
  }
}
