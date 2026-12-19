import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../core/extensions/string_extensions.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';

class RecentFilesList extends StatelessWidget {
  final List<String> recentFiles;
  final ValueChanged<String> onFileSelected;
  final ValueChanged<String> onRemoveFile;
  final VoidCallback onClearAll;

  const RecentFilesList({
    super.key,
    required this.recentFiles,
    required this.onFileSelected,
    required this.onRemoveFile,
    required this.onClearAll,
  });

  @override
  Widget build(BuildContext context) {
    if (recentFiles.isEmpty) {
      return const SizedBox.shrink();
    }

    return Material(
      clipBehavior: Clip.antiAlias,
      shape: ContinuousRectangleBorder(
        borderRadius: BorderRadius.circular(32.0),
      ),
      child: Container(
        padding: const EdgeInsets.only(
          left: AppSpacing.lg,
          top: AppSpacing.lg,
          bottom: AppSpacing.lg,
          right: AppSpacing.lg,
        ),
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.md),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recent Databases',
                    style: AppTypography.subtitle.copyWith(
                      fontWeight: FontWeight.w500,
                      color: AppColors.neutral8.withValues(alpha: 0.9),
                    ),
                  ),
                  AppButton(
                    label: 'Clear All',
                    variant: AppButtonVariant.text,
                    size: AppButtonSize.small,
                    onPressed: onClearAll,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Expanded(
              child: ClipRect(
                child: ListView.separated(
                  padding: const EdgeInsets.only(
                    right: AppSpacing.sm,
                    bottom: AppSpacing.xs,
                  ),
                  itemCount: recentFiles.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 3,
                    thickness: 3,
                    color: AppColors.neutral1,
                  ),
                  itemBuilder: (context, index) {
                    final path = recentFiles[index];
                    final fileName = path.fileNameFromPath;
                    final isSql = fileName.toLowerCase().endsWith('.sql');

                    return _RecentFileTile(
                      path: path,
                      fileName: fileName,
                      isSql: isSql,
                      onOpen: () => onFileSelected(path),
                      onRemove: () => onRemoveFile(path),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentFileTile extends StatefulWidget {
  final String path;
  final String fileName;
  final bool isSql;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  const _RecentFileTile({
    required this.path,
    required this.fileName,
    required this.isSql,
    required this.onOpen,
    required this.onRemove,
  });

  @override
  State<_RecentFileTile> createState() => _RecentFileTileState();
}

class _RecentFileTileState extends State<_RecentFileTile> {
  bool _isHovered = false;

  Future<void> _openContainingFolder() async {
    if (Platform.isWindows) {
      await Process.run('explorer.exe', ['/select,', widget.path]);
    } else if (Platform.isMacOS) {
      await Process.run('open', ['-R', widget.path]);
    } else {
      final parent = File(widget.path).parent.path;
      await Process.run('xdg-open', [parent]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: ListTile(
        dense: true,
        hoverColor: AppColors.neutral2,
        shape: ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(24.0),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        leading: PhosphorIcon(
          widget.isSql
              ? PhosphorIconsDuotone.fileSql
              : PhosphorIconsDuotone.database,
          size: 32,
          color: AppColors.info,
        ),
        title: Text(
          widget.fileName,
          style: AppTypography.subtitle.copyWith(
            fontWeight: FontWeight.w500,
            color: AppColors.neutral8,
          ),
        ),
        subtitle: Text(
          widget.path,
          style: AppTypography.label.copyWith(color: AppColors.neutral7),
          overflow: TextOverflow.ellipsis,
        ),
        trailing: IgnorePointer(
          ignoring: !_isHovered,
          child: AnimatedOpacity(
            opacity: _isHovered ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            child: AnimatedSlide(
              offset: _isHovered ? Offset.zero : const Offset(0.15, 0),
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const PhosphorIcon(
                      PhosphorIconsBold.x,
                      size: 14,
                      color: AppColors.neutral8,
                    ),
                    tooltip: 'Remove from recents',
                    splashRadius: 16,
                    onPressed: widget.onRemove,
                  ),
                  IconButton(
                    icon: const PhosphorIcon(
                      PhosphorIconsDuotone.folderOpen,
                      size: 16,
                      color: AppColors.neutral8,
                    ),
                    tooltip: 'Open containing folder',
                    splashRadius: 16,
                    onPressed: _openContainingFolder,
                  ),
                  IconButton(
                    icon: const PhosphorIcon(
                      PhosphorIconsBold.caretRight,
                      size: 15,
                      color: AppColors.neutral8,
                    ),
                    tooltip: 'Open database',
                    splashRadius: 16,
                    onPressed: widget.onOpen,
                  ),
                ],
              ),
            ),
          ),
        ),
        onTap: widget.onOpen,
      ),
    );
  }
}
