import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/widgets/error_widget.dart';
import '../../../../shared/widgets/header_pattern.dart';
import '../../../../shared/widgets/section_card.dart';
import '../../../../shared/widgets/skeleton_loading.dart';
import '../../../../shared/widgets/status_chip.dart';
import '../../../../shared/widgets/web_app_bar.dart';
import '../../../../shared/widgets/web_nav_items.dart';
import '../../../auth/presentation/viewmodels/auth_controller.dart';
import '../../../my_cases/data/models/my_case_models.dart';
import '../../../procedure/data/models/procedure_models.dart';
import '../../../procedure/data/repositories/procedure_repository_provider.dart';
import '../viewmodels/home_viewmodel.dart';
import '../widgets/home_filter_sheet.dart';

/// Giao diện trang chủ dành cho web (màn hình rộng).
/// Dùng chung ViewModel với bản mobile, chỉ khác bố cục:
/// menu điều hướng nằm trong phần đầu trang, hồ sơ cuộn ngang, thủ tục hiển thị 2 cột.
class HomeWebScreen extends ConsumerStatefulWidget {
  final String? initialQuery;

  const HomeWebScreen({super.key, this.initialQuery});

  @override
  ConsumerState<HomeWebScreen> createState() => _HomeWebScreenState();
}

class _HomeWebScreenState extends ConsumerState<HomeWebScreen> {
  static const double _maxContentWidth = 1400;
  static const double _searchRowHeight = 52;
  static const double _caseCardWidth = 420;

  late final TextEditingController _searchController;
  late final ScrollController _scrollController;
  final ScrollController _casesController = ScrollController();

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
  void didUpdateWidget(covariant HomeWebScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != null &&
        widget.initialQuery != oldWidget.initialQuery) {
      _searchController.text = widget.initialQuery!;
      ref
          .read(homeViewModelProvider.notifier)
          .onSearchChanged(widget.initialQuery!);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _casesController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
      ref.read(homeViewModelProvider.notifier).fetchProcedures();
    }
  }

  /// Cho phép kéo bằng chuột / bàn di chuột trên các danh sách cuộn ngang.
  ScrollBehavior _dragBehavior(BuildContext context) {
    return ScrollConfiguration.of(context).copyWith(
      scrollbars: false,
      dragDevices: {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      },
    );
  }

  void _scrollCases(double delta) {
    if (!_casesController.hasClients) return;
    final max = _casesController.position.maxScrollExtent;
    final target = (_casesController.offset + delta).clamp(0.0, max).toDouble();
    _casesController.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  IconData _getCategoryIcon(String categoryName) {
    final lower = categoryName.toLowerCase();
    if (lower.contains('căn cước') ||
        lower.contains('định danh') ||
        lower.contains('danh tính')) {
      return Icons.badge_outlined;
    }
    if (lower.contains('công tác') ||
        lower.contains('lao động') ||
        lower.contains('việc làm')) {
      return Icons.work_outline_rounded;
    }
    if (lower.contains('hộ tịch') ||
        lower.contains('kết hôn') ||
        lower.contains('khai sinh') ||
        lower.contains('dân sự')) {
      return Icons.people_outline_rounded;
    }
    if (lower.contains('xuất nhập cảnh') ||
        lower.contains('hộ chiếu') ||
        lower.contains('visa')) {
      return Icons.flight_takeoff_rounded;
    }
    if (lower.contains('đất đai') ||
        lower.contains('nhà ở') ||
        lower.contains('xây dựng')) {
      return Icons.home_work_outlined;
    }
    if (lower.contains('y tế') ||
        lower.contains('sức khỏe') ||
        lower.contains('bảo hiểm')) {
      return Icons.local_hospital_outlined;
    }
    if (lower.contains('giáo dục') || lower.contains('học')) {
      return Icons.school_outlined;
    }
    if (lower.contains('giao thông') ||
        lower.contains('xe') ||
        lower.contains('bằng lái')) {
      return Icons.directions_car_outlined;
    }
    return Icons.category_outlined;
  }

  /// Mở chi tiết thủ tục; nếu có nhiều trường hợp thì hỏi bằng hộp thoại (hợp với web).
  Future<void> _onProcedureTapped(ThuTucSummary procedure) async {
    try {
      final repo = ref.read(procedureRepositoryProvider);
      final detail = await repo.getProcedureDetail(procedure.id);
      if (!mounted) return;

      if (detail.truongHop.length >= 2) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) {
            return SimpleDialog(
              title: const Text(AppStrings.selectYourCase),
              children: [
                for (final th in detail.truongHop)
                  SimpleDialogOption(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      context.push(
                        '${AppRoutes.procedureDetailPath(procedure.id)}?truongHopId=${th.id}',
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            th.ten,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (th.cauHoiPhanLoai != null)
                            Text(th.cauHoiPhanLoai!)
                          else if (th.dieuKien != null)
                            Text(th.dieuKien!),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      } else {
        context.push(AppRoutes.procedureDetailPath(procedure.id));
      }
    } catch (_) {
      if (mounted) {
        context.push(AppRoutes.procedureDetailPath(procedure.id));
      }
    }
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

  // ───────────────────────── Header ─────────────────────────

  Widget _buildTopRow(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return WebBrandNavRow(
      selectedIndex: 0,
      onSelected: (i) => context.go(WebNavItems.paths[i]),
      trailing: IconButton(
        key: const ValueKey('home_user_action_button'),
        tooltip: AppStrings.accountTitle,
        onPressed: () => context.push(AppRoutes.account),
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
                  radius: 14,
                  backgroundColor: const Color(0xFFFFE9E4),
                  child: Text(
                    (authState.user?.tenHienThi != null &&
                            authState.user!.tenHienThi!.isNotEmpty)
                        ? authState.user!.tenHienThi![0].toUpperCase()
                        : (authState.user?.email.isNotEmpty == true
                            ? authState.user!.email[0].toUpperCase()
                            : 'U'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              )
            : const Icon(
                Icons.account_circle_outlined,
                size: 28,
                color: Colors.white,
              ),
      ),
    );
  }

  Widget _buildFilterButton(HomeState state, HomeViewModel notifier) {
    final count = state.selectedLinhVucIds.length;
    final active = count > 0;
    return Tooltip(
      message: AppStrings.filterTooltip,
      child: Material(
        color: active ? AppColors.primaryContainer : Colors.white,
        borderRadius: BorderRadius.circular(12),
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

  Widget _buildSearchRow(HomeState state, HomeViewModel notifier) {
    return SizedBox(
      height: _searchRowHeight,
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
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
                textAlignVertical: TextAlignVertical.center,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  hintText: AppStrings.searchProcedureHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          tooltip: AppStrings.clearSearch,
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            _searchController.clear();
                            notifier.onSearchChanged('');
                            setState(() {});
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
    );
  }

  Widget _buildHeader(
    BuildContext context,
    HomeState state,
    HomeViewModel notifier,
    double width,
    double hPad,
    bool isDark,
  ) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Nền đỏ gradient, mép dưới đi ngang qua giữa ô tìm kiếm
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: _searchRowHeight / 2,
          child: Container(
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
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(20)),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.cardShadow,
                  blurRadius: 12,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(20)),
              child: Stack(
                children: [
                  Positioned.fill(child: HeaderPattern(isDark: isDark)),
                ],
              ),
            ),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 18),
              child: _buildTopRow(context),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad),
              child: _buildSearchRow(state, notifier),
            ),
          ],
        ),
      ],
    );
  }

  // ─────────────────── Hồ sơ đang theo dõi ───────────────────

  Widget _buildSectionTitle(BuildContext context, String text,
      {Widget? trailing}) {
    final theme = Theme.of(context);
    return Row(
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
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const Spacer(),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _buildActiveCaseCard(BuildContext context, HoSoCuaToi c) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => context.go(AppRoutes.myCaseDetailPath(c.id)),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cardLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.cardBorder),
          boxShadow: const [
            BoxShadow(
              color: AppColors.cardShadow,
              blurRadius: 12,
              offset: Offset(0, 3),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.tenHoSo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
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
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveCases(BuildContext context, List<HoSoCuaToi> cases) {
    final hasMany = cases.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          context,
          AppStrings.activeTrackedCases,
          trailing: hasMany
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Trước',
                      icon: const Icon(Icons.chevron_left_rounded),
                      onPressed: () => _scrollCases(-(_caseCardWidth + 10)),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Sau',
                      icon: const Icon(Icons.chevron_right_rounded),
                      onPressed: () => _scrollCases(_caseCardWidth + 10),
                    ),
                  ],
                )
              : null,
        ),
        const SizedBox(height: 8),
        ScrollConfiguration(
          behavior: _dragBehavior(context),
          child: SingleChildScrollView(
            controller: _casesController,
            scrollDirection: Axis.horizontal,
            // padding dọc chừa chỗ cho bóng đổ của thẻ
            padding: const EdgeInsets.only(bottom: 6),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < cases.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    SizedBox(
                      width: _caseCardWidth,
                      child: _buildActiveCaseCard(context, cases[i]),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── Bộ lọc ─────────────────────────

  Widget _buildFilterChipsRow(
    BuildContext context,
    HomeState state,
    HomeViewModel notifier,
  ) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 48,
      child: ScrollConfiguration(
        behavior: _dragBehavior(context),
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            FilterChip(
              avatar: Icon(
                state.onlyFavorites
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 16,
                color: state.onlyFavorites
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.primary,
              ),
              label: const Text(AppStrings.filterSaved),
              labelStyle: TextStyle(
                color: state.onlyFavorites
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurface,
                fontWeight:
                    state.onlyFavorites ? FontWeight.bold : FontWeight.w500,
              ),
              backgroundColor: Colors.white,
              selectedColor: theme.colorScheme.primaryContainer,
              side: BorderSide(
                color: state.onlyFavorites
                    ? theme.colorScheme.primary
                    : AppColors.outline,
              ),
              selected: state.onlyFavorites,
              onSelected: (_) => notifier.toggleOnlyFavorites(),
            ),
            const SizedBox(width: 8),
            for (final lv in state.categories) ...[
              Builder(
                builder: (context) {
                  final isSelected = state.selectedLinhVucIds.contains(lv.id);
                  return FilterChip(
                    avatar: Icon(
                      _getCategoryIcon(lv.ten),
                      size: 16,
                      color: isSelected
                          ? AppColors.onPrimaryContainer
                          : AppColors.primary,
                    ),
                    label: Text(lv.ten),
                    labelStyle: TextStyle(
                      color: isSelected
                          ? AppColors.onPrimaryContainer
                          : AppColors.textPrimary,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                    ),
                    backgroundColor: AppColors.surface,
                    selectedColor: AppColors.primaryContainer,
                    side: BorderSide(
                      color:
                          isSelected ? AppColors.primary : AppColors.outline,
                    ),
                    selected: isSelected,
                    onSelected: (_) => notifier.toggleLinhVuc(lv.id),
                  );
                },
              ),
              const SizedBox(width: 8),
            ],
            if (state.hasActiveFilter)
              ActionChip(
                avatar: const Icon(
                  Icons.clear_rounded,
                  size: 16,
                  color: AppColors.textPrimary,
                ),
                label: const Text(
                  AppStrings.clearFilters,
                  style: TextStyle(color: AppColors.textPrimary),
                ),
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.outline),
                onPressed: () {
                  _searchController.clear();
                  notifier.clearFilters();
                  setState(() {});
                },
              ),
          ],
        ),
      ),
    );
  }

  // ───────────────────── Thẻ thủ tục (lưới) ─────────────────────

  Widget _buildProcedureCard(
    BuildContext context,
    ThuTucSummary p,
    bool isFavorite,
    HomeViewModel notifier,
  ) {
    final theme = Theme.of(context);
    final mainLinhVuc = p.linhVuc.isNotEmpty ? p.linhVuc.first.ten : null;

    return SectionCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 10),
      onTap: () => _onProcedureTapped(p),
      // Chiều cao cố định để Spacer đẩy nhãn xuống đáy thẻ (thẻ cao 116 trừ viền và lề).
      child: SizedBox(
        height: 94,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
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
                      const SizedBox(height: 2),
                      Text(
                        p.ten,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: isFavorite
                    ? AppStrings.favoriteTooltipRemove
                    : AppStrings.favoriteTooltipAdd,
                icon: Icon(
                  isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isFavorite ? AppColors.error : AppColors.textSecondary,
                  size: 22,
                ),
                onPressed: () => notifier.toggleFavorite(p.id),
              ),
            ],
          ),
          const Spacer(),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (p.capThucHien != null)
                StatusChip.administrativeLevel(context, p.capThucHien!),
              if (mainLinhVuc != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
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
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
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
          ),
          const SizedBox(height: 8),
          Text(
            AppStrings.tryDifferentKeywords,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.tonalIcon(
            onPressed: () => context.go(AppRoutes.chat),
            icon: const Icon(Icons.smart_toy_outlined, size: 18),
            label: const Text(AppStrings.askAssistantNotFound),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── Build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(homeViewModelProvider);
    final notifier = ref.read(homeViewModelProvider.notifier);
    final isDark = theme.brightness == Brightness.dark;

    final width = MediaQuery.of(context).size.width;
    final hPad =
        width > _maxContentWidth + 32 ? (width - _maxContentWidth) / 2 : 16.0;
    final columns = width >= 900 ? 2 : 1;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: notifier.loadHomeData,
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverToBoxAdapter(
              child:
                  _buildHeader(context, state, notifier, width, hPad, isDark),
            ),

            // Hồ sơ đang theo dõi (cuộn ngang)
            if (state.activeCases.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 0),
                sliver: SliverToBoxAdapter(
                  child: _buildActiveCases(context, state.activeCases),
                ),
              ),

            // Hàng chip lọc (cuộn ngang)
            if (state.categories.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  hPad,
                  state.activeCases.isNotEmpty ? 6 : 12,
                  hPad,
                  0,
                ),
                sliver: SliverToBoxAdapter(
                  child: _buildFilterChipsRow(context, state, notifier),
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 10)),

            // Danh sách thủ tục
            if (state.isLoading)
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                sliver: const SliverToBoxAdapter(
                  child: Column(
                    children: [
                      SkeletonCard(),
                      SkeletonCard(),
                      SkeletonCard(),
                      SkeletonCard(),
                    ],
                  ),
                ),
              )
            else if (state.error != null)
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                sliver: SliverToBoxAdapter(
                  child: AppErrorWidget(
                    message: state.error!,
                    onRetry: notifier.loadHomeData,
                  ),
                ),
              )
            else if (state.procedures.isEmpty)
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                sliver: SliverToBoxAdapter(child: _buildEmptyState(context)),
              )
            else ...[
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisExtent: 116,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 10,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final p = state.procedures[index];
                      final isFav = state.favoriteIds.contains(p.id);
                      return _buildProcedureCard(context, p, isFav, notifier);
                    },
                    childCount: state.procedures.length,
                  ),
                ),
              ),
              if (state.isLoadingMore)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ],
        ),
      ),
    );
  }
}