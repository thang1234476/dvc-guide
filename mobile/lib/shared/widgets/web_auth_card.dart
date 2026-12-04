import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';

/// Chỉ dành cho web rộng (>= 900px): đặt form đăng nhập/đăng ký vào một thẻ
/// trắng căn giữa, rộng tối đa [maxWidth]. Ở điện thoại hoặc web hẹp, widget
/// trả về đúng [child] nên giao diện cũ không thay đổi.
class WebAuthCard extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const WebAuthCard({super.key, required this.child, this.maxWidth = 480});

  static bool isWide(BuildContext context) =>
      kIsWeb && MediaQuery.of(context).size.width >= 900;

  @override
  Widget build(BuildContext context) {
    if (!isWide(context)) return child;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Container(
          padding: const EdgeInsets.fromLTRB(36, 32, 36, 28),
          decoration: BoxDecoration(
            color: isDark ? theme.colorScheme.surface : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark
                  ? theme.colorScheme.outlineVariant
                  : const Color(0xFFF0E4CC),
            ),
            boxShadow: const [
              BoxShadow(
                color: AppColors.cardShadow,
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}