import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/window_title_bar.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../services/sql_schema_parser_service.dart';
import 'schema_graph_view.dart';
import 'sql_schema_paste_dialog.dart';

class SqlVisualizerView extends StatefulWidget {
  final SqlSchemaSubmission submission;
  final VoidCallback onClose;
  final bool embedded;
  final ValueChanged<SqlSchemaSubmission>? onSubmissionChanged;

  const SqlVisualizerView({
    super.key,
    required this.submission,
    required this.onClose,
    this.embedded = false,
    this.onSubmissionChanged,
  });

  @override
  State<SqlVisualizerView> createState() => _SqlVisualizerViewState();
}

class _SqlVisualizerViewState extends State<SqlVisualizerView> {
  late SqlSchemaSubmission _submission;

  @override
  void initState() {
    super.initState();
    _submission = widget.submission;
  }

  @override
  void didUpdateWidget(SqlVisualizerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.submission != widget.submission) {
      _submission = widget.submission;
    }
  }

  Future<void> _editSql() async {
    final updated = await SqlSchemaPasteDialog.show(
      context,
      initialSql: _submission.sql,
    );
    if (updated == null || !mounted) return;
    setState(() {
      _submission = updated;
    });
    widget.onSubmissionChanged?.call(updated);
  }

  Widget _buildEditButton() {
    return AppButton(
      label: 'Edit SQL',
      customIcon: const PhosphorIcon(
        PhosphorIconsDuotone.pencilSimple,
        size: 14,
      ),
      variant: AppButtonVariant.outline,
      size: AppButtonSize.small,
      onPressed: _editSql,
    );
  }

  @override
  Widget build(BuildContext context) {
    final warnings = _submission.result.warnings;
    final graph = Expanded(
      child: SchemaGraphView(
        tables: _submission.result.tables,
        onTableSelected: null,
      ),
    );

    if (widget.embedded) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: const BoxDecoration(
              color: AppColors.neutral2,
              border: Border(
                bottom: BorderSide(color: AppColors.neutral3, width: 1),
              ),
            ),
            child: Row(
              children: [
                const PhosphorIcon(
                  PhosphorIconsDuotone.fileCode,
                  size: 16,
                  color: AppColors.neutral8,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'SQL Schema Visualizer',
                  style: AppTypography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.neutral8,
                  ),
                ),
                if (warnings.isNotEmpty) ...[
                  const SizedBox(width: AppSpacing.sm),
                  _WarningBadge(warnings: warnings),
                ],
                const Spacer(),
                _buildEditButton(),
              ],
            ),
          ),
          graph,
        ],
      );
    }

    return Scaffold(
      backgroundColor: AppColors.neutral1,
      body: SafeArea(
        child: Column(
          children: [
            WindowTitleBar(
              leading: AppButton(
                customIcon: const PhosphorIcon(
                  PhosphorIconsBold.caretLeft,
                  size: 14,
                ),
                variant: AppButtonVariant.ghost,
                size: AppButtonSize.small,
                onPressed: widget.onClose,
              ),
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'SQL Schema Visualizer',
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.neutral8,
                    ),
                  ),
                  if (warnings.isNotEmpty) ...[
                    const SizedBox(width: AppSpacing.sm),
                    _WarningBadge(warnings: warnings),
                  ],
                ],
              ),
              actions: [
                _buildEditButton(),
                const SizedBox(width: AppSpacing.sm),
              ],
            ),
            graph,
          ],
        ),
      ),
    );
  }
}

class _WarningBadge extends StatelessWidget {
  final List<String> warnings;

  const _WarningBadge({required this.warnings});

  @override
  Widget build(BuildContext context) {
    final preview = warnings.take(8).join('\n');
    final message = warnings.length > 8 ? '$preview\n...' : preview;

    return Tooltip(
      message: message,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxxs,
        ),
        decoration: ShapeDecoration(
          color: AppColors.warning.withValues(alpha: 0.12),
          shape: ContinuousRectangleBorder(
            borderRadius: BorderRadius.circular(12.0),
            side: BorderSide(
              color: AppColors.warning.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PhosphorIcon(
              PhosphorIconsDuotone.warning,
              size: 13,
              color: AppColors.warning,
            ),
            const SizedBox(width: AppSpacing.xxxs),
            Text(
              '${warnings.length} skipped',
              style: AppTypography.tagline.copyWith(
                color: AppColors.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
