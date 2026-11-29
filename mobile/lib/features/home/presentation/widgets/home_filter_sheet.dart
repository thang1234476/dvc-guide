import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../procedure/data/models/procedure_models.dart';

/// Mở bottom sheet bộ lọc lĩnh vực.
/// Trả về tập id lĩnh vực đã chọn khi bấm "Áp dụng", hoặc null nếu đóng sheet mà không áp dụng.
Future<Set<int>?> showHomeFilterSheet({
  required BuildContext context,
  required List<LinhVuc> categories,
  required Set<int> selectedIds,
  required IconData Function(String categoryName) iconBuilder,
}) {
  return showModalBottomSheet<Set<int>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _HomeFilterSheet(
      categories: categories,
      initialSelected: selectedIds,
      iconBuilder: iconBuilder,
    ),
  );
}

class _HomeFilterSheet extends StatefulWidget {
  final List<LinhVuc> categories;
  final Set<int> initialSelected;
  final IconData Function(String) iconBuilder;

  const _HomeFilterSheet({
    required this.categories,
    required this.initialSelected,
    required this.iconBuilder,
  });

  @override
  State<_HomeFilterSheet> createState() => _HomeFilterSheetState();
}

class _HomeFilterSheetState extends State<_HomeFilterSheet> {
  late Set<int> _selected;

  @override
  void initState() {
    super.initState();
    _selected = Set<int>.from(widget.initialSelected);
  }

  void _toggle(int id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final maxChipsHeight = MediaQuery.of(context).size.height * 0.5;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: const Border(top: BorderSide(color: AppColors.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Thanh kéo
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                decoration: BoxDecoration(
                  color: AppColors.outlineBorderWarm,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Tiêu đề + Đặt lại
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.filterTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => setState(() => _selected.clear()),
                    child: const Text(AppStrings.filterReset),
                  ),
                ],
              ),
            ),
            // Nhãn section "Lĩnh vực"
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Row(
                children: [
                  Container(
                    width: 3.5,
                    height: 16,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Text(
                    AppStrings.filterFieldSection,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '(${AppStrings.filterMultiHint})',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            // Danh sách chip lĩnh vực (cuộn được nếu nhiều)
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxChipsHeight),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final lv in widget.categories)
                      _buildChip(lv),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Nút Áp dụng cố định ở đáy
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(_selected),
                child: Text(
                  _selected.isEmpty
                      ? AppStrings.filterApply
                      : '${AppStrings.filterApply} (${_selected.length})',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChip(LinhVuc lv) {
    final isSelected = _selected.contains(lv.id);
    return FilterChip(
      avatar: Icon(
        widget.iconBuilder(lv.ten),
        size: 16,
        color: isSelected ? AppColors.onPrimaryContainer : AppColors.primary,
      ),
      label: Text(lv.ten),
      labelStyle: TextStyle(
        color: isSelected ? AppColors.onPrimaryContainer : AppColors.textPrimary,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
      ),
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primaryContainer,
      showCheckmark: false,
      side: BorderSide(
        color: isSelected ? AppColors.primary : AppColors.outlineBorderWarm,
      ),
      selected: isSelected,
      onSelected: (_) => _toggle(lv.id),
    );
  }
}