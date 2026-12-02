import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class WindowTitleBar extends StatelessWidget {
  final Widget? leading;
  final Widget? title;
  final List<Widget>? actions;
  final bool showWindowButtons;
  final double height;

  const WindowTitleBar({
    super.key,
    this.leading,
    this.title,
    this.actions,
    this.showWindowButtons = true,
    this.height = 38,
  });

  bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  @override
  Widget build(BuildContext context) {
    final defaultTitle = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'DB Lens',
          style: AppTypography.caption.copyWith(
            fontWeight: FontWeight.w500,
            color: AppColors.neutral9,
          ),
        ),
      ],
    );

    return Container(
      height: height,
      decoration: const BoxDecoration(
        color: AppColors.neutral1,
        border: Border(bottom: BorderSide(color: AppColors.neutral2, width: 2)),
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.md),
              child: leading!,
            ),
          ],
          Expanded(
            child: _isDesktop
                ? DragToMoveArea(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onDoubleTap: () {
                        try {
                          final window = WindowManager.instance.getCurrent();
                          if (window == null) return;
                          if (window.isMaximized) {
                            window.unmaximize();
                          } else {
                            window.maximize();
                          }
                        } catch (_) {}
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        alignment: Alignment.centerLeft,
                        child:
                            title ??
                            (leading == null
                                ? defaultTitle
                                : const SizedBox.shrink()),
                      ),
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    alignment: Alignment.centerLeft,
                    child:
                        title ??
                        (leading == null
                            ? defaultTitle
                            : const SizedBox.shrink()),
                  ),
          ),
          ...?actions,
          if (showWindowButtons && _isDesktop) const WindowCaptionButtons(),
        ],
      ),
    );
  }
}

class WindowCaptionButtons extends StatefulWidget {
  const WindowCaptionButtons({super.key});

  @override
  State<WindowCaptionButtons> createState() => _WindowCaptionButtonsState();
}

class _WindowCaptionButtonsState extends State<WindowCaptionButtons> {
  bool _isMaximized = false;
  late final ListenerId _listenerId;

  @override
  void initState() {
    super.initState();
    _listenerId = WindowManager.instance.addListener((event) {
      if (event is WindowMaximizedEvent) {
        if (mounted) setState(() => _isMaximized = true);
      } else if (event is WindowResizedEvent) {
        _checkMaximizedState();
      }
    });
    _checkMaximizedState();
  }

  @override
  void dispose() {
    WindowManager.instance.removeListener(_listenerId);
    super.dispose();
  }

  void _checkMaximizedState() {
    try {
      final isMax = WindowManager.instance.getCurrent()?.isMaximized ?? false;
      // Resize events fire many times per second; only rebuild on a real change.
      if (mounted && isMax != _isMaximized) {
        setState(() => _isMaximized = isMax);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _WindowCaptionButton(
            svgIcon: PhosphorIconsBold.minus,
            color: const Color(0xFFFEBC2E),
            tooltip: 'Minimize',
            onTap: () {
              try {
                WindowManager.instance.getCurrent()?.minimize();
              } catch (_) {}
            },
          ),
          const SizedBox(width: AppSpacing.sm),
          _WindowCaptionButton(
            svgIcon: _isMaximized
                ? PhosphorIconsBold.arrowsInSimple
                : PhosphorIconsBold.arrowsOutSimple,
            color: const Color(0xFF28C840),
            tooltip: _isMaximized ? 'Restore' : 'Maximize',
            onTap: () {
              try {
                final window = WindowManager.instance.getCurrent();
                if (window == null) return;
                if (_isMaximized) {
                  window.unmaximize();
                } else {
                  window.maximize();
                }
              } catch (_) {}
            },
          ),
          const SizedBox(width: AppSpacing.sm),
          _WindowCaptionButton(
            svgIcon: PhosphorIconsBold.x,
            color: const Color(0xFFFF5F57),
            tooltip: 'Close',
            onTap: () {
              try {
                WindowManager.instance.getCurrent()?.close();
              } catch (_) {}
            },
          ),
        ],
      ),
    );
  }
}

class _WindowCaptionButton extends StatefulWidget {
  final Object svgIcon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const _WindowCaptionButton({
    required this.svgIcon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  @override
  State<_WindowCaptionButton> createState() => _WindowCaptionButtonState();
}

class _WindowCaptionButtonState extends State<_WindowCaptionButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: _isHovered
                ? PhosphorIcon(
                    widget.svgIcon,
                    size: 8,
                    color: Colors.black.withValues(alpha: 0.7),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
