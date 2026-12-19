import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../features/file_open/widgets/drag_drop_zone.dart';
import '../features/file_open/widgets/recent_files_list.dart';
import '../features/schema_graph/services/sql_schema_parser_service.dart';
import '../features/schema_graph/widgets/sql_schema_paste_dialog.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/window_title_bar.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class WelcomeView extends StatefulWidget {
  final List<String> recentFiles;
  final ValueChanged<String> onFileSelected;
  final ValueChanged<String> onRemoveRecentFile;
  final VoidCallback onClearRecentFiles;
  final VoidCallback onOpenDiffChecker;
  final VoidCallback onNewDatabase;
  final ValueChanged<SqlSchemaSubmission> onOpenSqlDiagram;

  const WelcomeView({
    super.key,
    required this.recentFiles,
    required this.onFileSelected,
    required this.onRemoveRecentFile,
    required this.onClearRecentFiles,
    required this.onOpenDiffChecker,
    required this.onNewDatabase,
    required this.onOpenSqlDiagram,
  });

  @override
  State<WelcomeView> createState() => _WelcomeViewState();
}

class _WelcomeViewState extends State<WelcomeView> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleGlobalKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKeyEvent);
    super.dispose();
  }

  bool _handleGlobalKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.keyW &&
        (HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed)) {
      _closeWindow();
      return true;
    }
    return false;
  }

  void _closeWindow() {
    try {
      WindowManager.instance.getCurrent()?.close();
    } catch (_) {}
  }

  Future<void> _openSqlDiagram() async {
    final submission = await SqlSchemaPasteDialog.show(context);
    if (submission != null && mounted) {
      widget.onOpenSqlDiagram(submission);
    }
  }

  Widget _buildQuickActions(BuildContext context) {
    final actions = [
      (
        label: 'New Database',
        icon: PhosphorIconsDuotone.plusCircle,
        onPressed: widget.onNewDatabase,
      ),
      (
        label: 'Diff / Compare',
        icon: PhosphorIconsDuotone.treeStructure,
        onPressed: widget.onOpenDiffChecker,
      ),
      (
        label: 'SQL to Diagram',
        icon: PhosphorIconsDuotone.fileCode,
        onPressed: _openSqlDiagram,
      ),
    ];

    final buttonStyle = AppTypography.body.copyWith(
      fontWeight: FontWeight.w600,
    );
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);

    double requiredWidth() {
      var total = 0.0;
      for (final action in actions) {
        final painter = TextPainter(
          text: TextSpan(text: action.label, style: buttonStyle),
          textDirection: textDirection,
          textScaler: textScaler,
          maxLines: 1,
        )..layout();
        // Horizontal padding + icon + icon gap + border slack.
        total += painter.width + AppSpacing.md * 2 + 18 + AppSpacing.xs + 4;
      }
      return total + AppSpacing.sm * (actions.length - 1);
    }

    Widget buttonFor(
      ({String label, PhosphorDuotoneIconData icon, VoidCallback onPressed})
      action,
    ) {
      return AppButton(
        label: action.label,
        customIcon: PhosphorIcon(action.icon, size: 18),
        variant: AppButtonVariant.outline,
        size: AppButtonSize.medium,
        onPressed: action.onPressed,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (requiredWidth() <= constraints.maxWidth) {
          return Row(
            children: [
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(child: buttonFor(actions[i])),
              ],
            ],
          );
        }

        return Column(
          children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.xs),
              SizedBox(width: double.infinity, child: buttonFor(actions[i])),
            ],
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral1,
      body: SafeArea(
        child: Column(
          children: [
            const WindowTitleBar(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                  vertical: AppSpacing.xxl,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      children: [
                        // Drop Zone Card
                        DragDropZone(onFileDropped: widget.onFileSelected),
                        const SizedBox(height: AppSpacing.md),

                        // Quick action secondary buttons
                        _buildQuickActions(context),

                        // Recent Databases section
                        if (widget.recentFiles.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xl),
                          Expanded(
                            child: RecentFilesList(
                              recentFiles: widget.recentFiles,
                              onFileSelected: widget.onFileSelected,
                              onRemoveFile: widget.onRemoveRecentFile,
                              onClearAll: widget.onClearRecentFiles,
                            ),
                          ),
                        ],
                      ],
                    ),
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
