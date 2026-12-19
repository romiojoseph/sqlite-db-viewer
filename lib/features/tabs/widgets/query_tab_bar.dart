import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../models/app_tab.dart';
import 'tab_item.dart';

class QueryTabBar extends StatefulWidget {
  final List<AppTab> tabs;
  final String selectedTabId;
  final ValueChanged<AppTab> onTabSelected;
  final ValueChanged<AppTab> onTabClosed;
  final VoidCallback onNewQueryTab;

  const QueryTabBar({
    super.key,
    required this.tabs,
    required this.selectedTabId,
    required this.onTabSelected,
    required this.onTabClosed,
    required this.onNewQueryTab,
  });

  @override
  State<QueryTabBar> createState() => _QueryTabBarState();
}

class _QueryTabBarState extends State<QueryTabBar> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent && _scrollController.hasClients) {
      final delta = event.scrollDelta.dy != 0
          ? event.scrollDelta.dy
          : event.scrollDelta.dx;
      final target = (_scrollController.offset + delta).clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      decoration: const BoxDecoration(
        color: AppColors.neutral1,
        border: Border(bottom: BorderSide(color: AppColors.neutral0, width: 2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const minTabWidth = 60.0;
                final canFitAll =
                    widget.tabs.length * minTabWidth <= constraints.maxWidth;

                if (canFitAll) {
                  return Row(
                    children: [
                      for (final tab in widget.tabs)
                        Flexible(
                          child: TabItem(
                            key: ValueKey(tab.id),
                            tab: tab,
                            isSelected: tab.id == widget.selectedTabId,
                            onTap: () => widget.onTabSelected(tab),
                            onClose: () => widget.onTabClosed(tab),
                          ),
                        ),
                    ],
                  );
                }

                return Listener(
                  onPointerSignal: _onPointerSignal,
                  child: ListView.builder(
                    controller: _scrollController,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xxs,
                    ),
                    itemCount: widget.tabs.length,
                    itemBuilder: (context, index) {
                      final tab = widget.tabs[index];
                      return TabItem(
                        key: ValueKey(tab.id),
                        tab: tab,
                        isSelected: tab.id == widget.selectedTabId,
                        onTap: () => widget.onTabSelected(tab),
                        onClose: () => widget.onTabClosed(tab),
                      );
                    },
                  ),
                );
              },
            ),
          ),
          Tooltip(
            message: 'New SQL Query Tab',
            child: InkWell(
              onTap: widget.onNewQueryTab,
              child: Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  border: Border(
                    left: BorderSide(color: AppColors.neutral3, width: 2),
                  ),
                ),
                child: const PhosphorIcon(
                  PhosphorIconsBold.plus,
                  size: 16,
                  color: AppColors.neutral10,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
