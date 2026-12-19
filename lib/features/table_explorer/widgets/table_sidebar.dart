import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../data/models/db_index.dart';
import '../../../data/models/db_sequence.dart';
import '../../../data/models/db_table.dart';
import '../../../data/models/db_trigger.dart';
import '../../../shared/widgets/app_menu.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import 'sidebar_accordion_section.dart';
import 'sidebar_object_items.dart';
import 'table_list_item.dart';
import 'table_search_field.dart';

enum SidebarActiveSection { database }

class TableSidebar extends StatefulWidget {
  final String dbPath;
  final List<DbTable> tables;
  final List<DbTrigger> triggers;
  final List<DbSequence> sequences;
  final String? selectedTableName;
  final ValueChanged<DbTable> onTableSelected;
  final VoidCallback? onImportCsv;
  final VoidCallback? onImportJson;
  final VoidCallback? onImportTsv;
  final VoidCallback? onImportParquet;
  final VoidCallback? onOpenCompleteSchema;
  final VoidCallback onCloseDatabase;
  final VoidCallback onNewQueryTab;
  final VoidCallback onOpenSchemaGraph;
  final VoidCallback onOpenGlobalSearch;
  final VoidCallback onOpenDatabaseInfo;
  final VoidCallback onExportAllZipped;
  final VoidCallback onOpenDiffChecker;
  final VoidCallback onOpenSqlVisualizer;

  const TableSidebar({
    super.key,
    required this.dbPath,
    required this.tables,
    this.triggers = const [],
    this.sequences = const [],
    required this.selectedTableName,
    required this.onTableSelected,
    this.onImportCsv,
    this.onImportJson,
    this.onImportTsv,
    this.onImportParquet,
    this.onOpenCompleteSchema,
    required this.onCloseDatabase,
    required this.onNewQueryTab,
    required this.onOpenSchemaGraph,
    required this.onOpenGlobalSearch,
    required this.onOpenDatabaseInfo,
    required this.onExportAllZipped,
    required this.onOpenDiffChecker,
    required this.onOpenSqlVisualizer,
  });

  @override
  State<TableSidebar> createState() => _TableSidebarState();
}

class _TableSidebarState extends State<TableSidebar> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _filterDebounce;
  String _filterQuery = '';

  // By default, database explorer is active and panel is open
  SidebarActiveSection _activeSection = SidebarActiveSection.database;
  bool _isPanelOpen = true;

  // Accordion expansion states — Tables opened by default, others collapsed
  bool _tablesExpanded = true;
  bool _viewsExpanded = false;
  bool _indexesExpanded = false;
  bool _sequencesExpanded = false;
  bool _triggersExpanded = false;

  void _onFilterChanged(String value) {
    _filterDebounce?.cancel();
    _filterDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() => _filterQuery = value);
    });
  }

  @override
  void dispose() {
    _filterDebounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _openImportMenu(BuildContext targetContext) {
    final renderBox = targetContext.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final position = renderBox.localToGlobal(
      Offset(renderBox.size.width + 4.0, 0),
    );

    showAppMenu<String>(
      context: context,
      position: position,
      minWidth: 190,
      items: [
        if (widget.onImportCsv != null)
          AppMenuItem<String>(
            value: 'csv',
            label: 'Import CSV File',
            customIcon: const Padding(
              padding: EdgeInsets.only(right: AppSpacing.sm),
              child: PhosphorIcon(
                PhosphorIconsDuotone.table,
                size: 16,
                color: AppColors.neutral8,
              ),
            ),
            onTap: widget.onImportCsv,
          ),
        if (widget.onImportTsv != null)
          AppMenuItem<String>(
            value: 'tsv',
            label: 'Import TSV File',
            customIcon: const Padding(
              padding: EdgeInsets.only(right: AppSpacing.sm),
              child: PhosphorIcon(
                PhosphorIconsDuotone.table,
                size: 16,
                color: AppColors.neutral8,
              ),
            ),
            onTap: widget.onImportTsv,
          ),
        if (widget.onImportJson != null)
          AppMenuItem<String>(
            value: 'json',
            label: 'Import JSON File',
            customIcon: const Padding(
              padding: EdgeInsets.only(right: AppSpacing.sm),
              child: PhosphorIcon(
                PhosphorIconsDuotone.bracketsCurly,
                size: 16,
                color: AppColors.neutral8,
              ),
            ),
            onTap: widget.onImportJson,
          ),
        if (widget.onImportParquet != null)
          AppMenuItem<String>(
            value: 'parquet',
            label: 'Import Parquet File',
            customIcon: const Padding(
              padding: EdgeInsets.only(right: AppSpacing.sm),
              child: PhosphorIcon(
                PhosphorIconsDuotone.file,
                size: 16,
                color: AppColors.neutral8,
              ),
            ),
            onTap: widget.onImportParquet,
          ),
      ],
    );
  }

  void _onActivityItemTapped(SidebarActiveSection section) {
    setState(() {
      if (_activeSection == section) {
        _isPanelOpen = !_isPanelOpen;
      } else {
        _activeSection = section;
        _isPanelOpen = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _filterQuery.trim().toLowerCase();

    // Tables & Views
    final allTables = widget.tables.where((t) => !t.isView).toList();
    final allViews = widget.tables.where((t) => t.isView).toList();

    final filteredTables = q.isEmpty
        ? allTables
        : allTables.where((t) => t.name.toLowerCase().contains(q)).toList();

    final filteredViews = q.isEmpty
        ? allViews
        : allViews.where((v) => v.name.toLowerCase().contains(q)).toList();

    // Indexes
    final allIndexes = <({DbIndex index, String tableName})>[];
    for (final table in widget.tables) {
      for (final idx in table.indexes) {
        allIndexes.add((index: idx, tableName: table.name));
      }
    }
    final filteredIndexes = q.isEmpty
        ? allIndexes
        : allIndexes.where((item) {
            return item.index.name.toLowerCase().contains(q) ||
                item.tableName.toLowerCase().contains(q);
          }).toList();

    // Sequences
    final filteredSequences = q.isEmpty
        ? widget.sequences
        : widget.sequences
              .where((s) => s.name.toLowerCase().contains(q))
              .toList();

    // Triggers
    final filteredTriggers = q.isEmpty
        ? widget.triggers
        : widget.triggers.where((trg) {
            return trg.name.toLowerCase().contains(q) ||
                trg.tableName.toLowerCase().contains(q);
          }).toList();

    // If search active, auto-expand sections containing matches
    final isTablesOpen = q.isNotEmpty
        ? filteredTables.isNotEmpty
        : _tablesExpanded;
    final isViewsOpen = q.isNotEmpty
        ? filteredViews.isNotEmpty
        : _viewsExpanded;
    final isIndexesOpen = q.isNotEmpty
        ? filteredIndexes.isNotEmpty
        : _indexesExpanded;
    final isSequencesOpen = q.isNotEmpty
        ? filteredSequences.isNotEmpty
        : _sequencesExpanded;
    final isTriggersOpen = q.isNotEmpty
        ? filteredTriggers.isNotEmpty
        : _triggersExpanded;

    final hasAnyMatch =
        filteredTables.isNotEmpty ||
        filteredViews.isNotEmpty ||
        filteredIndexes.isNotEmpty ||
        filteredSequences.isNotEmpty ||
        filteredTriggers.isNotEmpty;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // VS Code Activity Bar (Far Left Strip)
        Container(
          width: 48,
          decoration: const BoxDecoration(
            color: AppColors.neutral1,
            border: Border(
              right: BorderSide(color: AppColors.neutral3, width: 2),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.xxxs),
              // 1. Database Explorer (Active by default)
              _ActivityBarIcon(
                svgIcon: PhosphorIconsDuotone.database,
                tooltip: 'Database Explorer',
                isActive:
                    _activeSection == SidebarActiveSection.database &&
                    _isPanelOpen,
                onTap: () =>
                    _onActivityItemTapped(SidebarActiveSection.database),
              ),
              const SizedBox(height: AppSpacing.xxs),
              // 2. Search Database (Full-Text)
              _ActivityBarIcon(
                svgIcon: PhosphorIconsDuotone.listMagnifyingGlass,
                tooltip: 'Search Database (Full-Text)',
                isActive: false,
                onTap: widget.onOpenGlobalSearch,
              ),
              const SizedBox(height: AppSpacing.xxs),
              // 4. Schema Graph (ERD)
              _ActivityBarIcon(
                svgIcon: PhosphorIconsDuotone.graph,
                tooltip: 'Schema Graph (ERD)',
                isActive: false,
                onTap: widget.onOpenSchemaGraph,
              ),
              const SizedBox(height: AppSpacing.xxs),
              // 5. Compare Databases (Diff)
              _ActivityBarIcon(
                svgIcon: PhosphorIconsDuotone.splitHorizontal,
                tooltip: 'Compare Databases (Diff)',
                isActive: false,
                onTap: widget.onOpenDiffChecker,
              ),
              const SizedBox(height: AppSpacing.xxs),
              // 6. SQL to Diagram
              _ActivityBarIcon(
                svgIcon: PhosphorIconsDuotone.fileCode,
                tooltip: 'SQL to Diagram',
                isActive: false,
                onTap: widget.onOpenSqlVisualizer,
              ),
              const SizedBox(height: AppSpacing.xxs),
              // 6. New SQL Query
              _ActivityBarIcon(
                svgIcon: PhosphorIconsDuotone.terminalWindow,
                tooltip: 'New SQL Query',
                isActive: false,
                onTap: widget.onNewQueryTab,
              ),
              const SizedBox(height: AppSpacing.xxs),
              // Import (CSV / JSON)
              if (widget.onImportCsv != null ||
                  widget.onImportJson != null) ...[
                Builder(
                  builder: (ctx) => _ActivityBarIcon(
                    svgIcon: PhosphorIconsBold.plus,
                    tooltip: 'Import Table',
                    isActive: false,
                    onTap: () => _openImportMenu(ctx),
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
              ],
              // Full Schema DDL
              if (widget.onOpenCompleteSchema != null) ...[
                _ActivityBarIcon(
                  svgIcon: PhosphorIconsDuotone.fileSql,
                  tooltip: 'Full Schema DDL (SQL)',
                  isActive: false,
                  onTap: widget.onOpenCompleteSchema!,
                ),
                const SizedBox(height: AppSpacing.xxs),
              ],
              // Export All
              _ActivityBarIcon(
                svgIcon: PhosphorIconsDuotone.export,
                tooltip: 'Export All (Zipped CSV)',
                isActive: false,
                onTap: widget.onExportAllZipped,
              ),
              const SizedBox(height: AppSpacing.xxs),
              // Database Info
              _ActivityBarIcon(
                svgIcon: PhosphorIconsDuotone.info,
                tooltip: 'Database File Information',
                isActive: false,
                onTap: widget.onOpenDatabaseInfo,
              ),
              const Spacer(),
              _ActivityBarIcon(
                svgIcon: PhosphorIconsDuotone.gitCommit,
                tooltip: 'GitHub Repo for Releases',
                isActive: false,
                onTap: () {
                  const url =
                      'https://github.com/romiojoseph/sqlite-db-viewer/releases';
                  if (Platform.isWindows) {
                    Process.run('cmd', ['/c', 'start', '', url]);
                  } else if (Platform.isMacOS) {
                    Process.run('open', [url]);
                  } else if (Platform.isLinux) {
                    Process.run('xdg-open', [url]);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.xxxs),
              Text(
                '1.3.0',
                style: AppTypography.tagline.copyWith(
                  color: AppColors.neutral7,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ),
        ),

        // Sidebar Primary Panel (Database Object Tree)
        if (_isPanelOpen)
          Container(
            width: 250,
            decoration: const BoxDecoration(
              color: AppColors.neutral2,
              border: Border(
                right: BorderSide(color: AppColors.neutral3, width: 2),
              ),
            ),
            child: Column(
              children: [
                // Search Field
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xs,
                  ),
                  child: TableSearchField(
                    controller: _searchController,
                    onChanged: _onFilterChanged,
                    onClear: () {
                      _filterDebounce?.cancel();
                      _searchController.clear();
                      setState(() => _filterQuery = '');
                    },
                  ),
                ),

                // Accordion Object Tree (Full Height)
                Expanded(
                  child: Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. Tables Section (Open by default)
                          SidebarAccordionSection(
                            title: 'Tables',
                            count: filteredTables.length,
                            isExpanded: isTablesOpen,
                            trailingAction:
                                (widget.onImportCsv != null ||
                                    widget.onImportJson != null)
                                ? Builder(
                                    builder: (ctx) => Tooltip(
                                      message: 'Import Table',
                                      child: InkWell(
                                        onTap: () => _openImportMenu(ctx),
                                        borderRadius: BorderRadius.circular(
                                          4.0,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.xxs,
                                            vertical: AppSpacing.xxxs,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.neutral4,
                                            borderRadius: BorderRadius.circular(
                                              4.0,
                                            ),
                                          ),
                                          child: const PhosphorIcon(
                                            PhosphorIconsBold.plus,
                                            size: 14,
                                            color: AppColors.neutral8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                : null,
                            onToggle: () => setState(
                              () => _tablesExpanded = !_tablesExpanded,
                            ),
                            children: isTablesOpen
                                ? filteredTables
                                      .map(
                                        (table) => TableListItem(
                                          key: ValueKey('table:${table.name}'),
                                          table: table,
                                          isSelected:
                                              widget.selectedTableName ==
                                              table.name,
                                          onTap: () =>
                                              widget.onTableSelected(table),
                                        ),
                                      )
                                      .toList()
                                : const <Widget>[],
                          ),

                          const Divider(height: 2, color: AppColors.neutral4),

                          // 2. Views Section
                          SidebarAccordionSection(
                            title: 'Views',
                            count: filteredViews.length,
                            isExpanded: isViewsOpen,
                            onToggle: () => setState(
                              () => _viewsExpanded = !_viewsExpanded,
                            ),
                            children: isViewsOpen
                                ? filteredViews
                                      .map(
                                        (view) => TableListItem(
                                          key: ValueKey('view:${view.name}'),
                                          table: view,
                                          isSelected:
                                              widget.selectedTableName ==
                                              view.name,
                                          onTap: () =>
                                              widget.onTableSelected(view),
                                        ),
                                      )
                                      .toList()
                                : const <Widget>[],
                          ),

                          const Divider(height: 2, color: AppColors.neutral4),

                          // 3. Indexes Section
                          SidebarAccordionSection(
                            title: 'Indexes',
                            count: filteredIndexes.length,
                            isExpanded: isIndexesOpen,
                            onToggle: () => setState(
                              () => _indexesExpanded = !_indexesExpanded,
                            ),
                            children: isIndexesOpen
                                ? filteredIndexes
                                      .map(
                                        (item) => IndexListItem(
                                          key: ValueKey(
                                            'index:${item.tableName}.${item.index.name}',
                                          ),
                                          index: item.index,
                                          tableName: item.tableName,
                                        ),
                                      )
                                      .toList()
                                : const <Widget>[],
                          ),

                          const Divider(height: 2, color: AppColors.neutral4),

                          // 4. Sequences Section
                          SidebarAccordionSection(
                            title: 'Sequences',
                            count: filteredSequences.length,
                            isExpanded: isSequencesOpen,
                            onToggle: () => setState(
                              () => _sequencesExpanded = !_sequencesExpanded,
                            ),
                            children: isSequencesOpen
                                ? filteredSequences
                                      .map(
                                        (seq) => SequenceListItem(
                                          key: ValueKey('sequence:${seq.name}'),
                                          sequence: seq,
                                        ),
                                      )
                                      .toList()
                                : const <Widget>[],
                          ),

                          const Divider(height: 2, color: AppColors.neutral4),

                          // 5. Table Triggers Section
                          SidebarAccordionSection(
                            title: 'Table Triggers',
                            count: filteredTriggers.length,
                            isExpanded: isTriggersOpen,
                            onToggle: () => setState(
                              () => _triggersExpanded = !_triggersExpanded,
                            ),
                            children: isTriggersOpen
                                ? filteredTriggers
                                      .map(
                                        (trg) => TriggerListItem(
                                          key: ValueKey(
                                            'trigger:${trg.tableName}.${trg.name}',
                                          ),
                                          trigger: trg,
                                        ),
                                      )
                                      .toList()
                                : const <Widget>[],
                          ),

                          if (!hasAnyMatch)
                            Padding(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Center(
                                child: Text(
                                  'No matching database objects',
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.neutral9,
                                  ),
                                ),
                              ),
                            ),

                          const SizedBox(height: AppSpacing.xxxs),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ActivityBarIcon extends StatefulWidget {
  final IconData? icon;
  final Object? svgIcon;
  final String tooltip;
  final bool isActive;
  final VoidCallback onTap;

  const _ActivityBarIcon({
    this.icon,
    this.svgIcon,
    required this.tooltip,
    required this.isActive,
    required this.onTap,
  }) : assert(icon != null || svgIcon != null);

  @override
  State<_ActivityBarIcon> createState() => _ActivityBarIconState();
}

class _ActivityBarIconState extends State<_ActivityBarIcon> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.isActive;
    final color = active
        ? AppColors.neutral10
        : (_isHovered ? AppColors.neutral12 : AppColors.neutral7);

    final Widget iconWidget = widget.svgIcon != null
        ? PhosphorIcon(widget.svgIcon!, size: 19, color: color)
        : Icon(widget.icon!, size: 19, color: color);

    return Tooltip(
      message: widget.tooltip,
      preferBelow: false,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 48,
            height: 42,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: ShapeDecoration(
                  color: active
                      ? AppColors.neutral3
                      : (_isHovered ? AppColors.neutral4 : Colors.transparent),
                  shape: ContinuousRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                ),
                child: Center(child: iconWidget),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
