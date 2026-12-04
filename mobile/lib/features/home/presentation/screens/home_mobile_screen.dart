import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/widgets/header_pattern.dart';
import '../../../../shared/widgets/error_widget.dart';
import '../../../../shared/widgets/section_card.dart';
import '../../../../shared/widgets/skeleton_loading.dart';
import '../../../../shared/widgets/status_chip.dart';
import '../../../auth/presentation/viewmodels/auth_controller.dart';
import '../../../my_cases/data/models/my_case_models.dart';
import '../../../procedure/data/models/procedure_models.dart';
import '../../../procedure/data/repositories/procedure_repository_provider.dart';
import '../viewmodels/home_viewmodel.dart';
import '../widgets/home_filter_sheet.dart';

class HomeMobileScreen extends ConsumerStatefulWidget {
  final String? initialQuery;

  const HomeMobileScreen({super.key, this.initialQuery});

  @override
  ConsumerState<HomeMobileScreen> createState() => _HomeMobileScreenState();
}

class _HomeMobileScreenState extends ConsumerState<HomeMobileScreen> {
  late final TextEditingController _searchController;
  late final ScrollController _scrollController;
  final GlobalKey _searchBarKey = GlobalKey();
  double _searchBarHeight = 48.0;

  void _measureSearchBar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _searchBarKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        final h = box.size.height;
        if ((h - _searchBarHeight).abs() > 0.5) {
          setState(() {
            _searchBarHeight = h;
          });
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialQuery;
    _searchController = TextEditingController(text: initial ?? '');
    _scrollController = ScrollController()..addListener(_onScroll);

    if (initial != null && initial.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(homeViewModelProvider.notifier).onSearchChanged(initial);
      });
    }
  }

  @override
  void didUpdateWidget(covariant HomeMobileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != null && widget.initialQuery != oldWidget.initialQuery) {
      _searchController.text = widget.initialQuery!;
      ref.read(homeViewModelProvider.notifier).onSearchChanged(widget.initialQuery!);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(homeViewModelProvider.notifier).fetchProcedures();
    }
  }

  Future<void> _onProcedureTapped(BuildContext context, ThuTucSummary procedure) async {
    try {
      final repo = ref.read(procedureRepositoryProvider);
      final detail = await repo.getProcedureDetail(procedure.id);

      if (!context.mounted) return;

      if (detail.truongHop.length >= 2) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          builder: (sheetContext) {
            final theme = Theme.of(sheetContext);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Text(
                        AppStrings.selectYourCase,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Divider(),
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: detail.truongHop.length,
                        itemBuilder: (context, index) {
                          final th = detail.truongHop[index];
                          return ListTile(
                            title: Text(
                              th.ten,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: th.cauHoiPhanLoai != null
                                ? Text(th.cauHoiPhanLoai!)
                                : (th.dieuKien != null ? Text(th.dieuKien!) : null),
                            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              context.push(
                                '${AppRoutes.procedureDetailPath(procedure.id)}?truongHopId=${th.id}',
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      } else {
        context.push(AppRoutes.procedureDetailPath(procedure.id));
      }
    } catch (_) {
      if (context.mounted) {
        context.push(AppRoutes.procedureDetailPath(procedure.id));
      }
    }
  }

  IconData _getCategoryIcon(String categoryName) {
    final lower = categoryName.toLowerCase();
    if (lower.contains('căn cước') || lower.contains('định danh') || lower.contains('danh tính')) {
      return Icons.badge_outlined;
    }
    if (lower.contains('công tác') || lower.contains('lao động') || lower.contains('việc làm')) {
      return Icons.work_outline_rounded;
    }
    if (lower.contains('hộ tịch') || lower.contains('kết hôn') || lower.contains('khai sinh') || lower.contains('dân sự')) {
      return Icons.people_outline_rounded;
    }
    if (lower.contains('xuất nhập cảnh') || lower.contains('hộ chiếu') || lower.contains('visa')) {
      return Icons.flight_takeoff_rounded;
    }
    if (lower.contains('đất đai') || lower.contains('nhà ở') || lower.contains('xây dựng')) {
      return Icons.home_work_outlined;
    }
    if (lower.contains('y tế') || lower.contains('sức khỏe') || lower.contains('bảo hiểm')) {
      return Icons.local_hospital_outlined;
    }
    if (lower.contains('giáo dục') || lower.contains('học')) {
      return Icons.school_outlined;
    }
    if (lower.contains('giao thông') || lower.contains('xe') || lower.contains('bằng lái')) {
      return Icons.directions_car_outlined;
    }
    return Icons.category_outlined;
  }

  Widget _buildActiveCaseCardContent(BuildContext context, HoSoCuaToi c) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder, width: 1.0),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            // Watermark building icon in bottom-right corner (~6% opacity, shifted below chevron so not overlapping)
            Positioned(
              right: 6,
              bottom: -16,
              child: IgnorePointer(
                child: Icon(
                  Icons.account_balance_rounded,
                  size: 54,
                  color: AppColors.primary.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Left icon box (#FBDAD5 background, primary icon)
                  Container(
                    width: 32,
                    height: 32,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.description_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ),
                  // Text details: full title up to 2 lines without premature ellipsis
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          c.tenHoSo,
                          maxLines: 2,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            c.trangThai.displayName,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.onPrimaryContainer,
                              fontWeight: FontWeight.w600,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Chevron icon vertically centered on the right
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveCasesSection(BuildContext context, List<HoSoCuaToi> cases) {
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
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
                AppStrings.activeTrackedCases,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < cases.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  SizedBox(
                    width: cases.length == 1 ? (screenWidth - 32) : (screenWidth * 0.82),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => context.go(AppRoutes.myCaseDetailPath(cases[i].id)),
                      child: _buildActiveCaseCardContent(context, cases[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openFilterSheet(HomeState state, HomeViewModel notifier) async {
    final result = await showHomeFilterSheet(
      context: context,
      categories: state.categories,
      selectedIds: state.selectedLinhVucIds,
      iconBuilder: _getCategoryIcon,
    );
    if (result != null) notifier.setLinhVucIds(result);
  }

  Widget _buildFilterButton(HomeState state, HomeViewModel notifier) {
    final count = state.selectedLinhVucIds.length;
    final active = count > 0;
    return Tooltip(
      message: AppStrings.filterTooltip,
      child: Material(
        color: active ? AppColors.primaryContainer : const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(12),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openFilterSheet(state, notifier),
          child: Container(
            width: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active ? AppColors.primary : Colors.transparent,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x336B4A0F),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(Icons.tune_rounded, color: AppColors.primary),
                if (active)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 16),
                      height: 16,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$count',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChipsRow(
    BuildContext context,
    HomeState state,
    HomeViewModel notifier,
  ) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 48,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        children: [
          // Chip "Đã lưu"
          FilterChip(
            avatar: Icon(
              state.onlyFavorites ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: 16,
              color: state.onlyFavorites ? theme.colorScheme.onPrimaryContainer : theme.colorScheme.primary,
            ),
            label: const Text(AppStrings.filterSaved),
            labelStyle: TextStyle(
              color: state.onlyFavorites ? theme.colorScheme.onPrimaryContainer : theme.colorScheme.onSurface,
              fontWeight: state.onlyFavorites ? FontWeight.bold : FontWeight.w500,
            ),
            backgroundColor: Colors.white,
            selectedColor: theme.colorScheme.primaryContainer,
            side: BorderSide(
              color: state.onlyFavorites ? theme.colorScheme.primary : AppColors.outline,
            ),
            selected: state.onlyFavorites,
            onSelected: (_) => notifier.toggleOnlyFavorites(),
          ),
          const SizedBox(width: 8),

          // Chips Lĩnh vực (chọn được nhiều)
          for (final lv in state.categories) ...[
            Builder(
              builder: (context) {
                final isSelected = state.selectedLinhVucIds.contains(lv.id);
                return FilterChip(
                  avatar: Icon(
                    _getCategoryIcon(lv.ten),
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
                  side: BorderSide(
                    color: isSelected ? AppColors.primary : AppColors.outline,
                  ),
                  selected: isSelected,
                  onSelected: (_) => notifier.toggleLinhVuc(lv.id),
                );
              },
            ),
            const SizedBox(width: 8),
          ],

          // Nút "Xóa bộ lọc" khi có lọc
          if (state.hasActiveFilter)
            ActionChip(
              avatar: const Icon(Icons.clear_rounded, size: 16, color: AppColors.textPrimary),
              label: const Text(
                AppStrings.clearFilters,
                style: TextStyle(color: AppColors.textPrimary),
              ),
              backgroundColor: Colors.white,
              side: const BorderSide(color: AppColors.outline),
              onPressed: () {
                _searchController.clear();
                notifier.clearFilters();
              },
            ),
        ],
      ),
    );
  }

  Widget _buildProcedureItem(
    BuildContext context,
    ThuTucSummary p,
    bool isFavorite,
    HomeViewModel notifier,
  ) {
    final theme = Theme.of(context);
    final mainLinhVuc = p.linhVuc.isNotEmpty ? p.linhVuc.first.ten : null;

    return SectionCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: () => _onProcedureTapped(context, p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      p.maThuTuc,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.maThuTuc,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2.5),
                    Text(
                      p.ten,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              // Tim yêu thích (>= 48dp, có tooltip, không chuyển màn hình)
              SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: IconButton(
                    tooltip: isFavorite
                        ? AppStrings.favoriteTooltipRemove
                        : AppStrings.favoriteTooltipAdd,
                    icon: Icon(
                      isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: isFavorite ? AppColors.error : AppColors.textSecondary,
                      size: 22,
                    ),
                    onPressed: () => notifier.toggleFavorite(p.id),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (p.capThucHien != null)
                StatusChip.administrativeLevel(context, p.capThucHien!),
              if (mainLinhVuc != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: AppColors.categoryTagBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _getCategoryIcon(mainLinhVuc),
                        size: 14,
                        color: AppColors.categoryTagText,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        mainLinhVuc,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.categoryTagText,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 64,
            color: theme.colorScheme.onSurfaceVariant.withAlpha(120),
          ),
          const SizedBox(height: 16),
          Text(
            AppStrings.noProceduresFound,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            AppStrings.tryDifferentKeywords,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton.tonalIcon(
            onPressed: () => context.go(AppRoutes.chat),
            icon: const Icon(Icons.smart_toy_outlined, size: 18),
            label: const Text(
              AppStrings.askAssistantNotFound,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
            ),
          ),
        ],
      ),
    );
  }

    Widget _buildLoadingSkeleton(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        children: [
          SkeletonCard(),
          SkeletonCard(),
          SkeletonCard(),
          SkeletonCard(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _measureSearchBar();
    final theme = Theme.of(context);
    final state = ref.watch(homeViewModelProvider);
    final notifier = ref.read(homeViewModelProvider.notifier);
    final authState = ref.watch(authControllerProvider);

    final isDark = theme.brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light, // Light icons on red header
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: RefreshIndicator(
          onRefresh: notifier.loadHomeData,
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              // Red Gradient Header with overlapping search bar
              SliverToBoxAdapter(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Lớp dưới: Vùng nền đỏ gradient bo cong ở 2 góc dưới (mép dưới đi ngang qua giữa ô tìm kiếm)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      bottom: _searchBarHeight / 2,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isDark
                                ? [AppColors.headerGradientDarkStart, AppColors.headerGradientDarkEnd]
                                : [AppColors.headerGradientStart, AppColors.headerGradientEnd],
                          ),
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.cardShadow,
                              blurRadius: 12,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                          child: Stack(
                            children: [
                              // Real Dong Son drum PNG watermark in top-right with fade
                              Positioned.fill(
                                child: HeaderPattern(isDark: isDark),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Lớp trên: Hàng logo/app name/avatar + khoảng hở 8dp + Ô tìm kiếm đè lên mép đỏ
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                            child: Row(
                              children: [
                                // Logo box with #FFF3EF background, primary icon
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFF3EF),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: const Icon(
                                    Icons.account_balance_rounded,
                                    size: 20,
                                    color: AppColors.primary,
                                  ),
                                ),
                                // Vertical divider line (1px white alpha 0.5)
                                Container(
                                  width: 1,
                                  height: 22,
                                  margin: const EdgeInsets.symmetric(horizontal: 10),
                                  color: Colors.white.withValues(alpha: 0.5),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppStrings.appName,
                                        style: theme.textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      Text(
                                        AppStrings.appTagline,
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: Colors.white.withValues(alpha: 0.92),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // User profile / login icon
                                IconButton(
                                  key: const ValueKey('home_user_action_button'),
                                  tooltip: AppStrings.accountTitle,
                                  icon: authState.isAuthenticated
                                      ? Container(
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white.withValues(alpha: 0.6),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: CircleAvatar(
                                            radius: 13,
                                            backgroundColor: const Color(0xFFFFE9E4),
                                            child: Text(
                                              (authState.user?.tenHienThi != null &&
                                                      authState.user!.tenHienThi!.isNotEmpty)
                                                  ? authState.user!.tenHienThi![0].toUpperCase()
                                                  : (authState.user?.email.isNotEmpty == true
                                                      ? authState.user!.email[0].toUpperCase()
                                                      : 'U'),
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                height: 1.25,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.account_circle_outlined,
                                          size: 26,
                                          color: Colors.white,
                                        ),
                                  onPressed: () {
                                    context.push(AppRoutes.account);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: IntrinsicHeight(
                            key: _searchBarKey,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFFFF),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x336B4A0F),
                                  blurRadius: 10,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: TextField(
                              controller: _searchController,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFFFFFFFF),
                                hintText: AppStrings.searchProcedureHint,
                                prefixIcon: const Icon(Icons.search_rounded),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        tooltip: AppStrings.clearSearch,
                                        icon: const Icon(Icons.clear_rounded),
                                        onPressed: () {
                                          _searchController.clear();
                                          notifier.onSearchChanged('');
                                        },
                                      )
                                    : null,
                              ),
                              onChanged: (val) {
                                setState(() {});
                                notifier.onSearchChanged(val);
                              },
                            ),
                                  ),
                                ),
                                if (state.categories.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  _buildFilterButton(state, notifier),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Khối "Hồ sơ đang theo dõi" (chỉ hiện khi có hồ sơ chưa ở trạng thái daNhanKetQua)
              if (state.activeCases.isNotEmpty) ...[
                const SliverToBoxAdapter(child: SizedBox(height: 12)),
                SliverToBoxAdapter(
                  child: _buildActiveCasesSection(context, state.activeCases),
                ),
              ],

              // Hàng chip lọc cuộn ngang ("Đã lưu" + Lĩnh vực multi-select + "Xóa bộ lọc")
              if (state.categories.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SizedBox(height: state.activeCases.isNotEmpty ? 10 : 12),
                ),
                SliverToBoxAdapter(
                  child: _buildFilterChipsRow(context, state, notifier),
                ),
              ],

              const SliverToBoxAdapter(child: SizedBox(height: 10)),

              // Nội dung danh sách kết quả, loading, error, hoặc empty
              if (state.isLoading)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildLoadingSkeleton(context),
                )
              else if (state.error != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: AppErrorWidget(
                    message: state.error!,
                    onRetry: notifier.loadHomeData,
                  ),
                )
              else if (state.procedures.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmptyState(context),
                )
              else ...[
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final p = state.procedures[index];
                      final isFav = state.favoriteIds.contains(p.id);
                      return _buildProcedureItem(context, p, isFav, notifier);
                    },
                    childCount: state.procedures.length,
                  ),
                ),
                if (state.isLoadingMore)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}