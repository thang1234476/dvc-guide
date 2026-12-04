import 'package:flutter/material.dart';
import '../../app/router/app_router.dart';
import '../../app/theme/app_colors.dart';
import '../../core/constants/app_strings.dart';

/// Menu điều hướng ngang dành cho web (thay cho thanh điều hướng dưới của điện thoại).
/// - [compact] = true: icon ở trên, chữ ở dưới (cửa sổ hẹp).
/// - [compact] = false: icon và chữ nằm cùng hàng, mục đang chọn là viên thuốc.
/// - [onRed] = true: dùng trên nền đỏ (chữ trắng); false: dùng trên nền sáng.
class WebNavItems extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool compact;
  final bool onRed;

  const WebNavItems({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    this.compact = false,
    this.onRed = true,
  });

  /// Đường dẫn gốc của 4 tab, theo thứ tự: Trang chủ, Trợ lý AI, Hồ sơ, Cài đặt.
  static const List<String> paths = [
    AppRoutes.home,
    AppRoutes.chat,
    AppRoutes.myCases,
    AppRoutes.settings,
  ];

  static const List<_NavDef> _items = [
    _NavDef(Icons.home_outlined, Icons.home_rounded, AppStrings.navHome),
    _NavDef(Icons.smart_toy_outlined, Icons.smart_toy_rounded,
        AppStrings.navAssistant),
    _NavDef(Icons.folder_shared_outlined, Icons.folder_shared_rounded,
        AppStrings.navMyCases),
    _NavDef(Icons.settings_outlined, Icons.settings_rounded,
        AppStrings.navSettings),
  ];

  Widget _buildItem(int index) {
    final def = _items[index];
    final selected = index == selectedIndex;

    final Color fg = selected
        ? AppColors.primary
        : (onRed ? Colors.white : AppColors.textPrimary);
    final Color bg = selected
        ? (onRed ? Colors.white : AppColors.primaryContainer)
        : Colors.transparent;
    final radius = BorderRadius.circular(compact ? 16 : 24);

    final icon = Icon(selected ? def.selectedIcon : def.icon,
        size: 20, color: fg);
    final label = Text(
      def.label,
      style: TextStyle(
        color: fg,
        fontSize: compact ? 11 : 14,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );

    return Material(
      color: bg,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => onSelected(index),
        child: Padding(
          padding: compact
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
              : const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: compact
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [icon, const SizedBox(height: 2), label],
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [icon, const SizedBox(width: 8), label],
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < _items.length; i++) ...[
          if (i > 0) SizedBox(width: compact ? 4 : 8),
          _buildItem(i),
        ],
      ],
    );
  }
}

class _NavDef {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const _NavDef(this.icon, this.selectedIcon, this.label);
}