import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../../shared/widgets/error_banner.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../services/sql_schema_parser_service.dart';

class SqlSchemaPasteDialog extends StatefulWidget {
  final String initialSql;

  const SqlSchemaPasteDialog({super.key, this.initialSql = ''});

  static Future<SqlSchemaSubmission?> show(
    BuildContext context, {
    String initialSql = '',
  }) {
    return AppDialog.show<SqlSchemaSubmission>(
      context,
      barrierDismissible: true,
      builder: (context) => SqlSchemaPasteDialog(initialSql: initialSql),
    );
  }

  @override
  State<SqlSchemaPasteDialog> createState() => _SqlSchemaPasteDialogState();
}

class _SqlSchemaPasteDialogState extends State<SqlSchemaPasteDialog> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialSql);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      final text = data?.text;
      if (text == null || text.trim().isEmpty) {
        setState(() {
          _errorMessage = 'Clipboard does not contain SQL text.';
        });
        return;
      }
      _controller.text = text;
      _controller.selection = TextSelection.collapsed(offset: text.length);
      setState(() {
        _errorMessage = null;
      });
      _focusNode.requestFocus();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not read the clipboard: $e';
      });
    }
  }

  void _clear() {
    _controller.clear();
    setState(() {
      _errorMessage = null;
    });
    _focusNode.requestFocus();
  }

  Future<void> _generateDiagram() async {
    if (_isLoading) return;

    final sql = _controller.text;
    if (sql.trim().isEmpty) {
      setState(() {
        _errorMessage = 'Paste SQLite schema SQL to generate a diagram.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await compute(parseSqlSchemaInIsolate, sql);
      if (!mounted) return;
      if (!result.isSuccess) {
        setState(() {
          _isLoading = false;
          _errorMessage =
              result.errorMessage ?? 'No tables or views found in the SQL.';
        });
        return;
      }
      Navigator.of(context).pop(SqlSchemaSubmission(sql: sql, result: result));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to parse SQL schema: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.enter, control: true):
            _generateDiagram,
        const SingleActivator(LogicalKeyboardKey.enter, meta: true):
            _generateDiagram,
      },
      child: AppDialog(
        title: 'SQL to Diagram',
        subtitle:
            'Paste SQLite schema DDL to build an ER diagram in memory. No database file is created.',
        maxWidth: 820,
        maxHeight: 680,
        contentPadding: const EdgeInsets.all(AppSpacing.md),
        footerLeading: Text(
          'Ctrl+Enter to generate',
          style: AppTypography.tagline.copyWith(color: AppColors.neutral7),
        ),
        footerActions: [
          AppButton(
            label: 'Paste from Clipboard',
            customIcon: const PhosphorIcon(
              PhosphorIconsDuotone.clipboard,
              size: 14,
            ),
            variant: AppButtonVariant.outline,
            size: AppButtonSize.small,
            onPressed: _isLoading ? null : _pasteFromClipboard,
          ),
          AppButton(
            label: 'Clear',
            variant: AppButtonVariant.ghost,
            size: AppButtonSize.small,
            onPressed: _isLoading ? null : _clear,
          ),
          AppButton(
            label: 'Generate Diagram',
            customIcon: const PhosphorIcon(
              PhosphorIconsDuotone.graph,
              size: 14,
            ),
            variant: AppButtonVariant.primary,
            size: AppButtonSize.small,
            isLoading: _isLoading,
            onPressed: _isLoading ? null : _generateDiagram,
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null) ...[
              ErrorBanner(
                message: _errorMessage!,
                onClose: () => setState(() => _errorMessage = null),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            Expanded(
              child: Container(
                decoration: ShapeDecoration(
                  color: AppColors.neutral1,
                  shape: ContinuousRectangleBorder(
                    borderRadius: BorderRadius.circular(20.0),
                    side: const BorderSide(color: AppColors.neutral3, width: 1),
                  ),
                ),
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  autofocus: true,
                  readOnly: _isLoading,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  keyboardType: TextInputType.multiline,
                  style: AppTypography.caption.copyWith(
                    fontFamily: 'monospace',
                    height: 1.55,
                    color: AppColors.neutral11,
                  ),
                  cursorColor: AppColors.neutral8,
                  onChanged: (_) {
                    if (_errorMessage != null) {
                      setState(() => _errorMessage = null);
                    }
                  },
                  decoration: InputDecoration(
                    hintText:
                        'CREATE TABLE users (\n  id INTEGER PRIMARY KEY,\n  name TEXT NOT NULL\n);',
                    hintStyle: AppTypography.caption.copyWith(
                      fontFamily: 'monospace',
                      height: 1.55,
                      color: AppColors.neutral6,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.all(AppSpacing.md),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
