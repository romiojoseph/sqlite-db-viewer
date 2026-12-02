import 'package:material_ui/material_ui.dart';
import '../../../data/models/db_column.dart';
import '../../../data/models/db_foreign_key.dart';
import '../../../data/models/db_index.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../models/schema_diff_result.dart';

class DiffSchemaSideBySideView extends StatefulWidget {
  final SchemaDiffResult schemaDiff;

  const DiffSchemaSideBySideView({super.key, required this.schemaDiff});

  @override
  State<DiffSchemaSideBySideView> createState() =>
      _DiffSchemaSideBySideViewState();
}

class _DiffSchemaSideBySideViewState extends State<DiffSchemaSideBySideView> {
  bool _onlyDifferences = false;

  @override
  Widget build(BuildContext context) {
    final diff = widget.schemaDiff;
    final tableA = diff.tableA;
    final tableB = diff.tableB;

    final colsA = {for (final c in tableA?.columns ?? <DbColumn>[]) c.name: c};
    final colsB = {for (final c in tableB?.columns ?? <DbColumn>[]) c.name: c};
    final allColNames = <String>[
      ...colsA.keys,
      ...colsB.keys.where((k) => !colsA.containsKey(k)),
    ];

    final filteredColNames = _onlyDifferences
        ? allColNames.where((name) {
            return diff.addedColumns.contains(name) ||
                diff.removedColumns.contains(name) ||
                diff.modifiedColumns.contains(name);
          }).toList()
        : allColNames;

    final idxA = {for (final i in tableA?.indexes ?? <DbIndex>[]) i.name: i};
    final idxB = {for (final i in tableB?.indexes ?? <DbIndex>[]) i.name: i};
    final allIdxNames = <String>[
      ...idxA.keys,
      ...idxB.keys.where((k) => !idxA.containsKey(k)),
    ];

    final filteredIdxNames = _onlyDifferences
        ? allIdxNames.where((name) {
            return diff.addedIndexes.contains(name) ||
                diff.removedIndexes.contains(name) ||
                diff.modifiedIndexes.contains(name);
          }).toList()
        : allIdxNames;

    final fksA = tableA?.foreignKeys ?? <DbForeignKey>[];
    final fksB = tableB?.foreignKeys ?? <DbForeignKey>[];

    return SingleChildScrollView(
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppButton(
                label: 'All (${allColNames.length} cols)',
                variant: !_onlyDifferences
                    ? AppButtonVariant.primary
                    : AppButtonVariant.outline,
                size: AppButtonSize.small,
                onPressed: () => setState(() => _onlyDifferences = false),
              ),
              const SizedBox(width: AppSpacing.xs),
              AppButton(
                label: 'Only Differences (${diff.totalDifferences})',
                variant: _onlyDifferences
                    ? AppButtonVariant.primary
                    : AppButtonVariant.outline,
                size: AppButtonSize.small,
                onPressed: () => setState(() => _onlyDifferences = true),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _buildSectionHeader('Columns'),
          const SizedBox(height: AppSpacing.xs),
          _buildSideBySideHeader(),
          if (filteredColNames.isEmpty)
            _buildEmptySection('No column differences.')
          else
            ...filteredColNames.map((name) {
              final colA = colsA[name];
              final colB = colsB[name];
              final status = _columnStatus(name, diff);
              return _buildSideBySideRow(
                status: status,
                left: colA != null
                    ? _buildColumnCell(colA)
                    : _buildMissingCell(),
                right: colB != null
                    ? _buildColumnCell(colB)
                    : _buildMissingCell(),
              );
            }),
          const SizedBox(height: AppSpacing.lg),
          _buildSectionHeader('Indexes'),
          const SizedBox(height: AppSpacing.xs),
          _buildSideBySideHeader(),
          if (filteredIdxNames.isEmpty)
            _buildEmptySection(
              allIdxNames.isEmpty
                  ? 'No indexes on this table.'
                  : 'No index differences.',
            )
          else
            ...filteredIdxNames.map((name) {
              final iA = idxA[name];
              final iB = idxB[name];
              final status = _indexStatus(name, diff);
              return _buildSideBySideRow(
                status: status,
                left: iA != null ? _buildIndexCell(iA) : _buildMissingCell(),
                right: iB != null ? _buildIndexCell(iB) : _buildMissingCell(),
              );
            }),
          if (fksA.isNotEmpty || fksB.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            _buildSectionHeader('Foreign Keys'),
            const SizedBox(height: AppSpacing.xs),
            _buildSideBySideHeader(),
            _buildSideBySideRow(
              status:
                  diff.addedForeignKeys.isNotEmpty ||
                      diff.removedForeignKeys.isNotEmpty
                  ? _DiffItemStatus.modified
                  : _DiffItemStatus.identical,
              left: fksA.isEmpty
                  ? _buildMissingCell()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: fksA.map(_buildFkCell).toList(),
                    ),
              right: fksB.isEmpty
                  ? _buildMissingCell()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: fksB.map(_buildFkCell).toList(),
                    ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          _buildSectionHeader('DDL (CREATE TABLE)'),
          const SizedBox(height: AppSpacing.xs),
          _buildSideBySideHeader(),
          ..._buildDdlDiffRows(tableA?.sql, tableB?.sql),
        ],
      ),
    );
  }

  _DiffItemStatus _columnStatus(String name, SchemaDiffResult diff) {
    if (diff.removedColumns.contains(name)) return _DiffItemStatus.onlyInA;
    if (diff.addedColumns.contains(name)) return _DiffItemStatus.onlyInB;
    if (diff.modifiedColumns.contains(name)) return _DiffItemStatus.modified;
    return _DiffItemStatus.identical;
  }

  _DiffItemStatus _indexStatus(String name, SchemaDiffResult diff) {
    if (diff.removedIndexes.contains(name)) return _DiffItemStatus.onlyInA;
    if (diff.addedIndexes.contains(name)) return _DiffItemStatus.onlyInB;
    if (diff.modifiedIndexes.contains(name)) return _DiffItemStatus.modified;
    return _DiffItemStatus.identical;
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: AppTypography.subtitle.copyWith(
        fontWeight: FontWeight.w600,
        color: AppColors.neutral11.withValues(alpha: 0.8),
      ),
    );
  }

  Widget _buildSideBySideHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: const BoxDecoration(
        color: AppColors.neutral2,
        border: Border(
          top: BorderSide(color: AppColors.neutral3),
          bottom: BorderSide(color: AppColors.neutral3),
          left: BorderSide(color: AppColors.neutral3),
          right: BorderSide(color: AppColors.neutral3),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Database A',
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.neutral8,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              'Database B',
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.neutral8,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSideBySideRow({
    required _DiffItemStatus status,
    required Widget left,
    required Widget right,
  }) {
    final leftBg = switch (status) {
      _DiffItemStatus.onlyInA ||
      _DiffItemStatus.modified => AppColors.error.withValues(alpha: 0.16),
      _DiffItemStatus.onlyInB ||
      _DiffItemStatus.identical => AppColors.neutral1,
    };
    final rightBg = switch (status) {
      _DiffItemStatus.onlyInB ||
      _DiffItemStatus.modified => AppColors.success.withValues(alpha: 0.16),
      _DiffItemStatus.onlyInA ||
      _DiffItemStatus.identical => AppColors.neutral1,
    };

    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.neutral3),
          left: BorderSide(color: AppColors.neutral3),
          right: BorderSide(color: AppColors.neutral3),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: leftBg,
                  border: Border(
                    left: BorderSide(
                      color:
                          status == _DiffItemStatus.onlyInA ||
                              status == _DiffItemStatus.modified
                          ? AppColors.error
                          : Colors.transparent,
                      width: 3,
                    ),
                    right: const BorderSide(color: AppColors.neutral3),
                  ),
                ),
                child: left,
              ),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: rightBg,
                  border: Border(
                    left: BorderSide(
                      color:
                          status == _DiffItemStatus.onlyInB ||
                              status == _DiffItemStatus.modified
                          ? AppColors.success
                          : Colors.transparent,
                      width: 3,
                    ),
                  ),
                ),
                child: right,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColumnCell(DbColumn col) {
    final flags = <String>[
      if (col.isPrimaryKey) 'PK',
      if (col.notNull) 'NOT NULL',
      if (col.defaultValue != null) 'DEFAULT ${col.defaultValue}',
    ];
    return Row(
      children: [
        Expanded(
          child: Text(
            col.name,
            style: AppTypography.body.copyWith(
              fontWeight: FontWeight.w500,
              color: AppColors.neutral9,
            ),
          ),
        ),
        Text(
          col.type.isEmpty ? 'ANY' : col.type,
          style: AppTypography.caption.copyWith(
            fontFamily: 'monospace',
            color: AppColors.neutral8,
          ),
        ),
        if (flags.isNotEmpty) ...[
          const SizedBox(width: AppSpacing.xs),
          Text(
            flags.join(' · '),
            style: AppTypography.caption.copyWith(color: AppColors.neutral7),
          ),
        ],
      ],
    );
  }

  Widget _buildIndexCell(DbIndex idx) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                idx.name,
                style: AppTypography.body.copyWith(
                  fontWeight: FontWeight.w500,
                  color: AppColors.neutral12,
                ),
              ),
            ),
            if (idx.sql?.toUpperCase().contains('UNIQUE') ?? false)
              Text(
                'UNIQUE',
                style: AppTypography.caption.copyWith(
                  color: AppColors.primary9,
                ),
              ),
          ],
        ),
        if (idx.sql != null && idx.sql!.isNotEmpty)
          Text(
            idx.sql!,
            style: AppTypography.caption.copyWith(
              fontFamily: 'monospace',
              color: AppColors.neutral7,
            ),
          ),
      ],
    );
  }

  Widget _buildFkCell(DbForeignKey fk) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text(
        '${fk.from} → ${fk.table}.${fk.to} (ON UPDATE ${fk.onUpdate}, ON DELETE ${fk.onDelete})',
        style: AppTypography.caption.copyWith(
          fontFamily: 'monospace',
          color: AppColors.neutral7,
        ),
      ),
    );
  }

  List<Widget> _buildDdlDiffRows(String? sqlA, String? sqlB) {
    final linesA = (sqlA ?? '').split('\n');
    final linesB = (sqlB ?? '').split('\n');
    final maxLen = linesA.length > linesB.length
        ? linesA.length
        : linesB.length;
    final rows = <Widget>[];

    for (var i = 0; i < maxLen; i++) {
      final lineA = i < linesA.length ? linesA[i] : null;
      final lineB = i < linesB.length ? linesB[i] : null;
      final _DiffItemStatus status;
      if (lineA == lineB) {
        status = _DiffItemStatus.identical;
      } else if (lineA != null && lineB == null) {
        status = _DiffItemStatus.onlyInA;
      } else if (lineA == null && lineB != null) {
        status = _DiffItemStatus.onlyInB;
      } else {
        status = _DiffItemStatus.modified;
      }

      rows.add(
        _buildSideBySideRow(
          status: status,
          left: _buildDdlLineCell(lineA, i + 1),
          right: _buildDdlLineCell(lineB, i + 1),
        ),
      );
    }
    return rows;
  }

  Widget _buildDdlLineCell(String? line, int lineNumber) {
    if (line == null) return _buildMissingCell();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 28,
          child: Text(
            '$lineNumber',
            style: AppTypography.caption.copyWith(
              fontFamily: 'monospace',
              color: AppColors.neutral6,
            ),
          ),
        ),
        Expanded(
          child: SelectableText(
            line,
            style: AppTypography.caption.copyWith(
              fontFamily: 'monospace',
              color: AppColors.neutral8,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMissingCell() {
    return Text(
      '— (not present)',
      style: AppTypography.caption.copyWith(
        fontStyle: FontStyle.italic,
        color: AppColors.neutral6,
      ),
    );
  }

  Widget _buildEmptySection(String message) {
    return Container(
      padding: AppSpacing.paddingSm,
      decoration: const BoxDecoration(
        color: AppColors.neutral1,
        border: Border(
          bottom: BorderSide(color: AppColors.neutral3),
          left: BorderSide(color: AppColors.neutral3),
          right: BorderSide(color: AppColors.neutral3),
        ),
      ),
      child: Text(
        message,
        style: AppTypography.caption.copyWith(color: AppColors.neutral7),
      ),
    );
  }
}

enum _DiffItemStatus { identical, onlyInA, onlyInB, modified }
