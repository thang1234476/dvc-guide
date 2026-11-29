import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/theme/app_colors.dart';
import 'header_pattern.dart';

/// Standard red gradient header with Dong Son drum pattern in top-right.
/// Preserves existing AppBar height and layout constraints.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final double? elevation;
  final bool centerTitle;

  const AppHeader({
    super.key,
    this.title,
    this.leading,
    this.actions,
    this.bottom,
    this.elevation = 0,
    this.centerTitle = false,
  });

  @override
  Size get preferredSize => Size.fromHeight(
        kToolbarHeight + (bottom?.preferredSize.height ?? 0.0),
      );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: isDark
          ? [AppColors.headerGradientDarkStart, AppColors.headerGradientDarkEnd]
          : [AppColors.headerGradientStart, AppColors.headerGradientEnd],
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light, // White icons on red header
        statusBarBrightness: Brightness.dark,      // iOS status bar style
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
          boxShadow: const [
            BoxShadow(
              color: AppColors.cardShadow,
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              // Real Dong Son drum PNG pattern in top-right corner with fade to left
              Positioned.fill(
                child: HeaderPattern(isDark: isDark),
              ),
              // Standard AppBar content with white icons & text
              Theme(
                data: Theme.of(context).copyWith(
                  appBarTheme: const AppBarTheme(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    foregroundColor: Colors.white,
                    iconTheme: IconThemeData(color: Colors.white, size: 22),
                    actionsIconTheme: IconThemeData(color: Colors.white, size: 22),
                  ),
                ),
                child: AppBar(
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  centerTitle: centerTitle,
                  leading: leading,
                  title: DefaultTextStyle(
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                    child: title ?? const SizedBox.shrink(),
                  ),
                  actions: actions,
                  bottom: bottom,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
