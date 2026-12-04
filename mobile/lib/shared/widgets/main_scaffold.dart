import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_colors.dart';
import '../../core/constants/app_strings.dart';
import 'web_app_bar.dart';

/// Main scaffold with 4-tab bottom navigation bar wrapping StatefulNavigationShell.
class MainScaffold extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const MainScaffold({
    super.key,
    required this.navigationShell,
  });

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  /// Web: không dùng thanh điều hướng dưới. Trang chủ tự có menu trong phần đầu trang,
  /// các tab còn lại hiện thanh đầu trang đỏ có cùng menu.
  Widget _buildWeb(BuildContext context) {
    final index = navigationShell.currentIndex;
    return Scaffold(
      body: Column(
        children: [
          // Giữ nguyên vị trí của Expanded bên dưới để không làm mất trạng thái các tab.
          index == 0
              ? const SizedBox.shrink()
              : WebAppBar(
                  selectedIndex: index,
                  onSelected: _onDestinationSelected,
                ),
          Expanded(child: navigationShell),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return _buildWeb(context);

    final theme = Theme.of(context);

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: theme.brightness == Brightness.dark
              ? AppColors.navBarBackgroundDark
              : AppColors.navBarBackgroundLight,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(
              color: AppColors.cardBorder,
              width: 1.0,
            ),
          ),
          boxShadow: const [
            BoxShadow(
              color: AppColors.cardShadow,
              blurRadius: 16,
              offset: Offset(0, -3), // Bóng nâu vàng hướng lên: blur 16, offset (0, -3), #6B4A0F alpha 0.07
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _onDestinationSelected,
            height: 66,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined, size: 22),
                selectedIcon: Icon(Icons.home_rounded, size: 22),
                label: AppStrings.navHome,
              ),
              NavigationDestination(
                icon: Icon(Icons.smart_toy_outlined, size: 22),
                selectedIcon: Icon(Icons.smart_toy_rounded, size: 22),
                label: AppStrings.navAssistant,
              ),
              NavigationDestination(
                icon: Icon(Icons.folder_shared_outlined, size: 22),
                selectedIcon: Icon(Icons.folder_shared_rounded, size: 22),
                label: AppStrings.navMyCases,
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined, size: 22),
                selectedIcon: Icon(Icons.settings_rounded, size: 22),
                label: AppStrings.navSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}