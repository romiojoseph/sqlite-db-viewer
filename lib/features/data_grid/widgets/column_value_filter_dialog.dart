import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../data/models/column_filter.dart';
import '../../../data/services/sqlite_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_checkbox.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';

typedef DistinctValuesPageFetcher =
    Future<DistinctValuesPage> Function({
      String? searchQuery,
      int limit,
      int offset,
    });

class ColumnValueFilterDialog extends StatefulWidget {
  final String columnName;
  final List<DistinctColumnValue> distinctValues;
  final DistinctValuesPageFetcher? onFetchPage;
  final List<String> initialSelectedValues;

  const ColumnValueFilterDialog({
    super.key,
    required this.columnName,
    this.distinctValues = const [],
    this.onFetchPage,
    this.initialSelectedValues = const [],
  });

  static Future<ColumnFilter?> show(
    BuildContext context, {
    required String columnName,
    List<DistinctColumnValue> distinctValues = const [],
    DistinctValuesPageFetcher? onFetchPage,
    List<String> initialSelectedValues = const [],
  }) {
    return AppDialog.show<ColumnFilter>(
      context,
      builder: (ctx) => ColumnValueFilterDialog(
        columnName: columnName,
        distinctValues: distinctValues,
        onFetchPage: onFetchPage,
        initialSelectedValues: initialSelectedValues,
      ),
    );
  }

  @override
  State<ColumnValueFilterDialog> createState() =>
      _ColumnValueFilterDialogState();
}

class _ColumnValueFilterDialogState extends State<ColumnValueFilterDialog> {
  static const int _pageSize = 100;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Set<String> _selectedValues = {};
  final List<DistinctColumnValue> _items = [];
  String _searchQuery = '';
  bool _hasMore = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  int _requestId = 0;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _selectedValues.addAll(widget.initialSelectedValues);
    if (widget.onFetchPage != null) {
      _loadPage(reset: true);
    } else {
      _items.addAll(widget.distinctValues);
    }
    _searchController.addListener(_onSearchChanged);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final nextQuery = _searchController.text.trim();
    if (nextQuery == _searchQuery) return;
    _searchQuery = nextQuery;

    if (widget.onFetchPage == null) {
      setState(() {});
      return;
    }

    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 180), () {
      _loadPage(reset: true);
    });
  }

  void _onScroll() {
    if (widget.onFetchPage == null ||
        !_hasMore ||
        _isLoading ||
        _isLoadingMore) {
      return;
    }
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 100) {
      _loadPage(reset: false);
    }
  }

  Future<void> _loadPage({required bool reset}) async {
    final fetcher = widget.onFetchPage;
    if (fetcher == null) return;

    final reqId = ++_requestId;
    final offset = reset ? 0 : _items.length;

    setState(() {
      if (reset) {
        _isLoading = true;
      } else {
        _isLoadingMore = true;
      }
    });

    try {
      final page = await fetcher(
        searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
        limit: _pageSize,
        offset: offset,
      );
      if (!mounted || reqId != _requestId) return;

      setState(() {
        if (reset) {
          _items.clear();
        }
        _items.addAll(page.items);
        _hasMore = page.hasMore;
        _isLoading = false;
        _isLoadingMore = false;
      });
      if (reset && _scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    } catch (_) {
      if (!mounted || reqId != _requestId) return;
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  List<DistinctColumnValue> get _filteredValues {
    if (widget.onFetchPage != null) return _items;
    if (_searchQuery.isEmpty) return _items;
    final lower = _searchQuery.toLowerCase();
    return _items.where((item) {
      final str = item.isNull ? '(null)' : item.value.toString().toLowerCase();
      return str.contains(lower);
    }).toList();
  }

  String _itemKey(DistinctColumnValue item) {
    return item.isNull ? '__NULL__' : item.value.toString();
  }

  void _toggleItem(DistinctColumnValue item) {
    final key = _itemKey(item);
    setState(() {
      if (_selectedValues.contains(key)) {
        _selectedValues.remove(key);
      } else {
        _selectedValues.add(key);
      }
    });
  }

  void _selectAll() {
    setState(() {
      for (final item in _filteredValues) {
        _selectedValues.add(_itemKey(item));
      }
    });
  }

  void _clearAll() {
    setState(() {
      _selectedValues.clear();
    });
  }

  void _applyFilter() {
    if (_selectedValues.isEmpty) {
      Navigator.of(context).pop(null);
      return;
    }

    Navigator.of(context).pop(
      ColumnFilter(
        column: widget.columnName,
        operator: FilterOperator.inList,
        values: _selectedValues.toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayedItems = _filteredValues;
    final allFilteredSelected =
        displayedItems.isNotEmpty &&
        displayedItems.every(
          (item) => _selectedValues.contains(_itemKey(item)),
        );
    final someFilteredSelected = displayedItems.any(
      (item) => _selectedValues.contains(_itemKey(item)),
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Choose value(s) to filter by:',
          style: AppTypography.label.copyWith(
            color: AppColors.neutral7,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),

        // Search Field
        AppTextField(
          controller: _searchController,
          size: AppInputSize.small,
          hintText: 'Search values...',
          customPrefixIcon: const PhosphorIcon(
            PhosphorIconsDuotone.magnifyingGlass,
            size: 14,
            color: AppColors.neutral8,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => _searchController.clear(),
                    child: const Padding(
                      padding: EdgeInsets.only(right: AppSpacing.xs),
                      child: PhosphorIcon(
                        PhosphorIconsBold.x,
                        size: 13,
                        color: AppColors.neutral9,
                      ),
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.sm),

        // Distinct Values Table
        Expanded(
          child: Container(
            decoration: ShapeDecoration(
              color: AppColors.neutral1,
              shape: ContinuousRectangleBorder(
                borderRadius: BorderRadius.circular(12.0),
                side: const BorderSide(color: AppColors.neutral4),
              ),
            ),
            child: Column(
              children: [
                // Table Header
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.neutral3,
                    border: Border(
                      bottom: BorderSide(color: AppColors.neutral4),
                    ),
                  ),
                  child: Row(
                    children: [
                      AppCheckbox(
                        value: allFilteredSelected
                            ? true
                            : (someFilteredSelected ? null : false),
                        tristate: true,
                        onChanged: (val) {
                          if (val == true) {
                            _selectAll();
                          } else {
                            _clearAll();
                          }
                        },
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Value',
                          style: AppTypography.caption.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.neutral8,
                          ),
                        ),
                      ),
                      Text(
                        'Count',
                        style: AppTypography.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.neutral8,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                  ),
                ),

                if (_isLoading && displayedItems.isNotEmpty)
                  const LinearProgressIndicator(minHeight: 2),
                // Table Body List
                Expanded(
                  child: _isLoading && displayedItems.isEmpty
                      ? const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : displayedItems.isEmpty
                      ? Center(
                          child: Text(
                            'No matching values',
                            style: AppTypography.caption.copyWith(
                              color: AppColors.neutral8,
                            ),
                          ),
                        )
                      : Scrollbar(
                          controller: _scrollController,
                          thumbVisibility: true,
                          child: ListView.builder(
                            controller: _scrollController,
                            itemExtent: 32.0,
                            itemCount:
                                displayedItems.length + (_hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= displayedItems.length) {
                                return Center(
                                  child: _isLoadingMore
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Text(
                                          'Type to search more values',
                                          style: AppTypography.tagline.copyWith(
                                            color: AppColors.neutral7,
                                          ),
                                        ),
                                );
                              }

                              final item = displayedItems[index];
                              final key = _itemKey(item);
                              final isChecked = _selectedValues.contains(key);

                              return InkWell(
                                onTap: () => _toggleItem(item),
                                hoverColor: AppColors.neutral3,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                  ),
                                  child: Row(
                                    children: [
                                      AppCheckbox(
                                        value: isChecked,
                                        onChanged: (_) => _toggleItem(item),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: item.isNull
                                            ? Text(
                                                '(NULL)',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTypography.caption
                                                    .copyWith(
                                                      color: AppColors.neutral9,
                                                      fontStyle:
                                                          FontStyle.italic,
                                                    ),
                                              )
                                            : Text(
                                                () {
                                                  final raw = item.value
                                                      .toString();
                                                  return raw.length > 200
                                                      ? '${raw.substring(0, 200)}...'
                                                      : raw;
                                                }(),
                                                style: AppTypography.caption
                                                    .copyWith(
                                                      color:
                                                          AppColors.neutral10,
                                                    ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                      ),
                                      if (item.count > 0)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10.0,
                                            vertical: 2.0,
                                          ),
                                          decoration: ShapeDecoration(
                                            color: AppColors.neutral2,
                                            shape: ContinuousRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12.0),
                                              side: const BorderSide(
                                                color: AppColors.neutral3,
                                                width: 1.0,
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            '${item.count}',
                                            style: AppTypography.label.copyWith(
                                              color: AppColors.neutral8,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    return AppDialog(
      title: 'Filter by \'${widget.columnName}\'',
      maxWidth: 500,
      maxHeight: 620,
      footerLeading: AppButton(
        label: 'Clear All',
        variant: AppButtonVariant.ghost,
        size: AppButtonSize.small,
        onPressed: _selectedValues.isNotEmpty ? _clearAll : null,
      ),
      footerActions: [
        AppButton(
          label: 'Cancel',
          variant: AppButtonVariant.ghost,
          size: AppButtonSize.small,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: _selectedValues.isNotEmpty
              ? 'Apply (${_selectedValues.length})'
              : 'Apply',
          variant: AppButtonVariant.primary,
          size: AppButtonSize.small,
          onPressed: _selectedValues.isNotEmpty ? _applyFilter : null,
        ),
      ],
      child: content,
    );
  }
}
