import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../core/utils/byte_formatter.dart';
import '../../../shared/widgets/json_viewer.dart';
import '../../../theme/app_theme.dart';

class RowInspectorPanel extends StatefulWidget {
  final List<String> columns;
  final List<dynamic> rowData;
  final Map<String, String> columnTypes;
  final int rowNumber;
  final int totalRows;
  final VoidCallback onClose;

  const RowInspectorPanel({
    super.key,
    required this.columns,
    required this.rowData,
    this.columnTypes = const {},
    required this.rowNumber,
    required this.totalRows,
    required this.onClose,
  });

  @override
  State<RowInspectorPanel> createState() => _RowInspectorPanelState();
}

class _RowInspectorPanelState extends State<RowInspectorPanel> {
  bool _showJson = false;
  bool _jsonCopied = false;

  String _resolveType(String colName, dynamic value) {
    final declared = widget.columnTypes[colName];
    if (declared != null && declared.trim().isNotEmpty) {
      return declared.trim().toLowerCase();
    }
    if (value is int) return 'integer';
    if (value is double) return 'real';
    if (value is String) return 'text';
    if (value is List<int>) return 'blob';
    return '';
  }

  Map<String, dynamic> _buildRowMap() {
    final map = <String, dynamic>{};
    for (var i = 0; i < widget.columns.length; i++) {
      final raw = i < widget.rowData.length ? widget.rowData[i] : null;
      map[widget.columns[i]] = raw is Uint8List
          ? ByteFormatter.toSqlHex(raw, maxBytes: raw.length)
          : raw;
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final totalStr = NumberFormat.decimalPattern().format(widget.totalRows);

    return Container(
      width: 480,
      decoration: BoxDecoration(
        color: AppColors.neutral1,
        border: Border(left: BorderSide(color: AppColors.neutral3, width: 2.0)),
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
                    'Row ${widget.rowNumber} of $totalStr',
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.neutral8.withValues(alpha: 0.85),
                    ),
                  ),
                ),
                if (_showJson) ...[
                  Tooltip(
                    message: _jsonCopied ? 'Copied' : 'Copy JSON',
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      onTap: () {
                        final pretty = const JsonEncoder.withIndent(
                          '  ',
                        ).convert(_buildRowMap());
                        Clipboard.setData(ClipboardData(text: pretty));
                        setState(() => _jsonCopied = true);
                        Future.delayed(const Duration(seconds: 1), () {
                          if (mounted) setState(() => _jsonCopied = false);
                        });
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: AppSpacing.paddingXxs,
                        child: PhosphorIcon(
                          _jsonCopied
                              ? PhosphorIconsBold.check
                              : PhosphorIconsDuotone.copy,
                          size: 16,
                          color: _jsonCopied
                              ? AppColors.success
                              : AppColors.neutral7,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
                Tooltip(
                  message: _showJson ? 'View as fields' : 'View as JSON',
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () => setState(() => _showJson = !_showJson),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: AppSpacing.paddingXxs,
                      decoration: _showJson
                          ? BoxDecoration(
                              color: AppColors.neutral3,
                              borderRadius: BorderRadius.circular(6),
                            )
                          : null,
                      child: PhosphorIcon(
                        PhosphorIconsDuotone.bracketsCurly,
                        size: 16,
                        color: _showJson
                            ? AppColors.neutral11
                            : AppColors.neutral7,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  onTap: widget.onClose,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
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

          // Fields list or JSON view
          Expanded(
            child: _showJson
                ? JsonViewer(data: _buildRowMap())
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var idx = 0; idx < widget.columns.length; idx++) ...[
                          if (idx > 0)
                            Divider(
                              height: 2,
                              thickness: 2,
                              color: AppColors.neutral2,
                            ),
                          _InspectorFieldTile(
                            columnName: widget.columns[idx],
                            columnType: _resolveType(
                              widget.columns[idx],
                              idx < widget.rowData.length
                                  ? widget.rowData[idx]
                                  : null,
                            ),
                            value: idx < widget.rowData.length
                                ? widget.rowData[idx]
                                : null,
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _InspectorFieldTile extends StatefulWidget {
  final String columnName;
  final String columnType;
  final dynamic value;

  const _InspectorFieldTile({
    required this.columnName,
    required this.columnType,
    required this.value,
  });

  @override
  State<_InspectorFieldTile> createState() => _InspectorFieldTileState();
}

class _InspectorFieldTileState extends State<_InspectorFieldTile> {
  bool _isHovered = false;
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final isNull = value == null;
    final valueText = isNull
        ? 'NULL'
        : (value is Uint8List
              ? ByteFormatter.toSqlHex(value, maxBytes: value.length)
              : value.toString());

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Container(
        color: _isHovered ? AppColors.neutral2 : Colors.transparent,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.columnName,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.neutral6,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (widget.columnType.isNotEmpty) ...[
                  Text(
                    widget.columnType,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.neutral6,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
                if (_isHovered || _copied)
                  InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: valueText));
                      setState(() => _copied = true);
                      Future.delayed(const Duration(seconds: 1), () {
                        if (mounted) setState(() => _copied = false);
                      });
                    },
                    child: PhosphorIcon(
                      _copied
                          ? PhosphorIconsBold.check
                          : PhosphorIconsDuotone.copy,
                      size: 14,
                      color: _copied ? AppColors.success : AppColors.neutral7,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            SelectableText(
              valueText,
              style: AppTypography.body.copyWith(
                color: isNull
                    ? AppColors.neutral6
                    : AppColors.neutral9.withValues(alpha: 0.85),
                fontWeight: isNull ? FontWeight.w400 : FontWeight.w500,
                fontStyle: isNull ? FontStyle.italic : FontStyle.normal,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
