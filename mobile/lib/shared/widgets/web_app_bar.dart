import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../core/constants/app_strings.dart';
import 'header_pattern.dart';
import 'web_nav_items.dart';

/// Hàng logo + tên app + menu điều hướng, dùng chung cho Trang chủ và các tab khác trên web.
/// [trailing] là phần ở góc phải (ví dụ nút tài khoản), có thể bỏ trống.
class WebBrandNavRow extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget? trailing;

  const WebBrandNavRow({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final compactNav = width < 1000;

    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3EF),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.account_balance_rounded,
            size: 24,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.appName,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            if (width >= 700)
              Text(
                AppStrings.appTagline,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.92),
                ),
              ),
          ],
        ),
        Expanded(
          child: Align(
            alignment: compactNav ? Alignment.centerRight : Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: WebNavItems(
                selectedIndex: selectedIndex,
                compact: compactNav,
                onSelected: onSelected,
              ),
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Thanh đầu trang đỏ gradient cho các tab ngoài Trang chủ (Hỏi trợ lý AI, Hồ sơ, Cài đặt),
/// giống phần đầu của Trang chủ nhưng không có nút tài khoản.
class WebAppBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const WebAppBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  static const double maxContentWidth = 1400;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final hPad =
        width > maxContentWidth + 32 ? (width - maxContentWidth) / 2 : 16.0;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  AppColors.headerGradientDarkStart,
                  AppColors.headerGradientDarkEnd,
                ]
              : [
                  AppColors.headerGradientStart,
                  AppColors.headerGradientEnd,
                ],
        ),
      ),
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(child: HeaderPattern(isDark: isDark)),
            Padding(
              padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 14),
              child: WebBrandNavRow(
                selectedIndex: selectedIndex,
                onSelected: onSelected,
              ),
            ),
          ],
        ),
      ),
    );
  }
}