import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/utils/category_image_resolver.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/features/category/domain/category_subtypes.dart';
import 'package:tressy/features/category/domain/entities/category_entity.dart';
import 'package:tressy/features/category/presentation/bloc/category_bloc.dart';
import 'package:tressy/features/category/presentation/bloc/category_event.dart';
import 'package:tressy/features/category/presentation/bloc/category_state.dart';
import 'package:tressy/features/category/presentation/widgets/category_salon_row.dart';
import 'package:tressy/features/category/presentation/widgets/category_shimmers.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';
import 'package:tressy/features/home/domain/entities/filter_state.dart';
import 'package:tressy/features/home/presentation/widgets/category_section.dart';
import 'package:tressy/features/home/presentation/widgets/filters_sheet.dart';
import 'package:tressy/features/home/presentation/widgets/home_sort_sheet.dart';
import 'package:tressy/features/home/presentation/widgets/salon_list_header.dart';
import 'package:tressy/shared/domain/usecases/get_salons_usecase.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';

class CategoryPage extends StatefulWidget {
  final String? categoryName;
  final int? categoryIndex;
  final String? categoryId;

  const CategoryPage({
    super.key,
    this.categoryName,
    this.categoryIndex,
    this.categoryId,
  });

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  static const int _pageSize = 10;

  late int _selectedCategoryIndex;
  late String _selectedCategoryName;
  String? _selectedCategoryId;
  final ScrollController _scrollController = ScrollController();

  FilterState _filters = FilterState.empty;

  /// 0 = "All" (no sub-type); n = the nth sub-type of the main category.
  int _subtypeIndex = 0;
  List<CategorySubtype> _subtypes = const [];
  String? _subtypeSearch;

  /// Salons in this category with an offer, for the "N salons have offers" strip.
  int? _offerCount;

  // Track location changes
  double? _lastLatitude;
  double? _lastLongitude;
  LocationProvider? _locationProvider;

  @override
  void initState() {
    super.initState();
    _selectedCategoryIndex = widget.categoryIndex ?? 0;
    _selectedCategoryName = widget.categoryName ?? 'All';
    _selectedCategoryId = widget.categoryId;
    _scrollController.addListener(_onScroll);

    // Use LocationProvider's current location; don't fetch GPS here.
    _subtypes = CategorySubtypes.forCategory(_selectedCategoryName);
    _resolveCategoryId();
    _loadSalons();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.read<LocationProvider>();
    if (_locationProvider != provider) {
      _locationProvider?.removeListener(_onLocationProviderChanged);
      _locationProvider = provider;
      _lastLatitude = provider.latitude;
      _lastLongitude = provider.longitude;
      provider.addListener(_onLocationProviderChanged);
    }
  }

  void _onLocationProviderChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final location = context.read<LocationProvider>();
      if (_lastLatitude != location.latitude ||
          _lastLongitude != location.longitude) {
        _lastLatitude = location.latitude;
        _lastLongitude = location.longitude;
        _resolveCategoryId();
        _loadSalons();
      }
    });
  }

  @override
  void dispose() {
    _locationProvider?.removeListener(_onLocationProviderChanged);
    _scrollController.dispose();
    super.dispose();
  }

  /// Matches passed id/name to the loaded category chips (handling Popular
  /// Services entries that omit `categoryIndex`, or falling back cleanly).
  void _resolveCategoryId() {
    final categories = context.read<CategoryBloc>().state.categories;
    if (categories.isEmpty) {
      _selectedCategoryId ??= 'all';
      return;
    }

    if (_selectedCategoryId != null && _selectedCategoryId!.isNotEmpty) {
      if (_selectedCategoryId == 'all') {
        _selectedCategoryIndex = 0;
        return;
      }
      final idxById = categories.indexWhere((c) => c.id == _selectedCategoryId);
      if (idxById >= 0) {
        _selectedCategoryIndex = idxById + 1;
        return;
      }
    }

    final targetName = _selectedCategoryName.trim().toLowerCase();
    if (targetName == 'all') {
      _selectedCategoryIndex = 0;
      _selectedCategoryId = 'all';
      return;
    }

    final idxByName = categories.indexWhere(
      (c) => c.label.trim().toLowerCase() == targetName,
    );
    if (idxByName >= 0) {
      _selectedCategoryIndex = idxByName + 1;
      _selectedCategoryId ??= categories[idxByName].id;
      return;
    }

    if (widget.categoryIndex != null &&
        widget.categoryIndex! > 0 &&
        widget.categoryIndex! <= categories.length) {
      _selectedCategoryIndex = widget.categoryIndex!;
      _selectedCategoryId ??= categories[widget.categoryIndex! - 1].id;
      return;
    }

    _selectedCategoryId ??= 'all';
    if (_selectedCategoryId == 'all') {
      _selectedCategoryIndex = 0;
    }
  }

  void _loadSalons({bool loadMore = false}) {
    final id = _selectedCategoryId;
    if (id == null) return;
    final location = context.read<LocationProvider>();
    context.read<CategoryBloc>().add(LoadCategorySalonsEvent(
          latitude: location.latitude,
          longitude: location.longitude,
          categoryId: id,
          limit: _pageSize,
          page: loadMore ? null : 1,
          isLoadMore: loadMore,
          search: _subtypeSearch,
          filters: _filters.toRequest(),
        ));
    if (!loadMore) _loadOfferCount();
  }

  /// Salons in this category that have an offer, ignoring the offers filter
  /// itself so the strip does not flip while it is toggled.
  Future<void> _loadOfferCount() async {
    final id = _selectedCategoryId;
    if (id == null) return;
    final count = await _countSalons(
      _filters.copyWith(hasOffers: true),
    );
    if (!mounted || id != _selectedCategoryId) return;
    setState(() => _offerCount = count);
  }

  /// Number of salons matching a draft filter in this category.
  Future<int?> _countSalons(FilterState draft) async {
    final id = _selectedCategoryId;
    if (id == null) return null;
    final location = context.read<LocationProvider>();
    final result = await sl<GetSalonsUseCase>().callPage(GetSalonsParams(
      latitude: location.latitude,
      longitude: location.longitude,
      category: id == 'all' || id.isEmpty ? null : id,
      search: _subtypeSearch,
      limit: 1,
      page: 1,
      filters: draft.toRequest(),
    ));
    return result.fold((_) => null, (page) => page.totalRecords);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final remaining = _scrollController.position.maxScrollExtent -
        _scrollController.position.pixels;
    if (remaining <= 200) _loadSalons(loadMore: true);
  }

  /// Round sub-type chip: keeps the main category and narrows it by a search
  /// word and/or gender.
  void _onSubtypeTap(String label, int index, String id) {
    final subtype = index == 0 ? null : _subtypes[index - 1];
    setState(() {
      _subtypeIndex = index;
      _subtypeSearch = subtype?.search;
      _filters = subtype?.gender != null
          ? _filters.copyWith(gender: subtype!.gender)
          : (index == 0 || subtype?.search != null
              ? _filters.copyWith(clearGender: true)
              : _filters);
      _offerCount = null;
    });
    _loadSalons();
  }

  void _onCategoryTap(
      String categoryName, int categoryIndex, String categoryId) {
    setState(() {
      _selectedCategoryIndex = categoryIndex;
      _selectedCategoryName = categoryName;
      _selectedCategoryId = categoryId;
      _offerCount = null;
    });
    _loadSalons();
  }

  void _onFiltersChanged(FilterState next) {
    if (next == _filters) return;
    setState(() => _filters = next);
    _loadSalons();
  }

  Future<void> _openFilters() async {
    final picked = await FiltersSheet.show(
      context,
      initial: _filters,
      countFor: _countSalons,
      serviceOptions: FiltersSheet.optionsFromCategories(
        context.read<CategoryBloc>().state.categories,
      ),
    );
    if (picked != null) _onFiltersChanged(picked);
  }

  Future<void> _openSort() async {
    final picked = await HomeSortSheet.show(context, _filters.sort);
    if (picked != null) _onFiltersChanged(_filters.copyWith(sort: picked));
  }

  void _openSalon(String id, String name) {
    GoRouter.of(context).push(
      RouteNames.salonDetails,
      extra: {'salonId': id, 'salonName': name},
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.theme.brightness == Brightness.dark;
    return _buildContent(context, isDarkMode);
  }

  /// "All" under Haircut shows the Haircut picture the user just tapped (the
  /// line-drawn chair was hard to see, and vanished in dark mode).
  String _allChipImage() {
    final name = _selectedCategoryName.trim().toLowerCase();
    for (final c in context.read<CategoryBloc>().state.categories) {
      if (c.label.trim().toLowerCase() == name && c.imageUrl.isNotEmpty) {
        return c.imageUrl;
      }
    }
    return CategoryImageResolver.localAssetForCategory(_selectedCategoryName) ??
        CategoryImageResolver.defaultAsset;
  }

  Widget _buildTitle(BuildContext context, CategoryState state) {
    final location = context.watch<LocationProvider>();
    final area = location.area.trim().isNotEmpty
        ? location.area.trim()
        : location.city.trim();
    final subtitle = [
      if (state.totalSalons != null)
        state.totalSalons == 1 ? '1 salon' : '${state.totalSalons} salons',
      if (area.isNotEmpty) area,
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _selectedCategoryName,
          style: context.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            key: const Key('category_subtitle'),
            style: context.textTheme.bodySmall?.copyWith(
              color: HomeDesignTokens.textSecondary,
            ),
          ),
      ],
    );
  }

  Widget _buildOffersStrip() {
    final count = _offerCount;
    if (count == null || count <= 0) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        HomeDesignTokens.screenGutter.w,
        14.h,
        HomeDesignTokens.screenGutter.w,
        0,
      ),
      child: GestureDetector(
        key: const Key('offers_strip'),
        onTap: () => _onFiltersChanged(
          _filters.copyWith(hasOffers: !_filters.hasOffers),
        ),
        child: Row(
          children: [
            const Icon(Icons.percent_rounded,
                size: 16, color: HomeDesignTokens.textSecondary),
            const SizedBox(width: 6),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: context.textTheme.bodyMedium?.copyWith(
                    fontSize: 13,
                    color: HomeDesignTokens.textSecondary,
                  ),
                  children: [
                    TextSpan(
                      text: count == 1 ? '1 salon' : '$count salons',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: HomeDesignTokens.textPrimary,
                      ),
                    ),
                    TextSpan(
                      text: _selectedCategoryName.toLowerCase() == 'all'
                          ? (count == 1
                              ? ' has offers today'
                              : ' have offers today')
                          : (count == 1
                              ? ' has offers on $_selectedCategoryName today'
                              : ' have offers on $_selectedCategoryName today'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, bool isDarkMode) {
    final surface =
        isDarkMode ? AppColors.surfaceDark : HomeDesignTokens.surface;
    final textPrimary =
        isDarkMode ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;

    return MultiBlocListener(
      listeners: [
        BlocListener<CategoryBloc, CategoryState>(
          listenWhen: (prev, curr) => prev.categories != curr.categories,
          listener: (context, _) {
            setState(_resolveCategoryId);
          },
        ),
        BlocListener<FavoritesBloc, FavoritesState>(
          listenWhen: (previous, current) =>
              current.toastCounter != previous.toastCounter,
          listener: (context, state) {
            if (state.status == FavoritesStatus.success) {
              CustomToast.showSuccess(
                  context, state.message ?? 'Favorite updated');
            } else if (state.status == FavoritesStatus.failure) {
              CustomToast.showError(
                  context, state.errorMessage ?? 'Failed to update favorite');
            }
          },
        ),
      ],
      child: Scaffold(
        backgroundColor: isDarkMode
            ? AppColors.backgroundDark
            : HomeDesignTokens.pageBackground,
        appBar: AppBar(
          backgroundColor: surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          titleSpacing: 0,
          centerTitle: false,
          leadingWidth: 52.w,
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 20,
              color: textPrimary,
            ),
            onPressed: () => GoRouter.of(context).pop(),
          ),
          title: BlocBuilder<CategoryBloc, CategoryState>(
            buildWhen: (a, b) => a.totalSalons != b.totalSalons,
            builder: (context, state) => _buildTitle(context, state),
          ),
          actions: [
            IconButton(
              key: const Key('category_search'),
              icon: Icon(Icons.search, color: textPrimary),
              onPressed: () =>
                  GoRouter.of(context).push(RouteNames.salonSearch),
            ),
          ],
        ),
        body: SafeArea(
          // 3-button / gesture nav bar: keep content above it.
          top: false,
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              // Sticky circular category chip row
              SliverPersistentHeader(
                pinned: true,
                delegate: _CategorySectionDelegate(
                  selectedCategoryIndex: _subtypes.isEmpty
                      ? _selectedCategoryIndex
                      : _subtypeIndex,
                  allImageUrl: _subtypes.isEmpty ? null : _allChipImage(),
                  onCategoryTap:
                      _subtypes.isEmpty ? _onCategoryTap : _onSubtypeTap,
                  categories: _subtypes.isEmpty
                      ? null
                      : [
                          for (var i = 0; i < _subtypes.length; i++)
                            CategoryEntity(
                              id: 'sub_$i',
                              label: _subtypes[i].label,
                              imageUrl: _subtypes[i].image,
                            ),
                        ],
                ),
              ),

              // Filters / Sort / Gender / Rating strip with bottom divider
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    color: surface,
                    border: Border(
                      bottom: BorderSide(
                        color: isDarkMode
                            ? AppColors.borderDark
                            : HomeDesignTokens.border,
                        width: 1,
                      ),
                    ),
                  ),
                  padding: EdgeInsets.only(top: 6.h, bottom: 12.h),
                  child: SalonListHeader(
                    showHeading: false,
                    totalRecords: null,
                    filters: _filters,
                    showNearestChip: false,
                    showGenderChip: true,
                    showOpenNowChip: true,
                    onChanged: _onFiltersChanged,
                    onSortTap: _openSort,
                    onFiltersTap: _openFilters,
                  ),
                ),
              ),

              SliverToBoxAdapter(child: _buildOffersStrip()),

              SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceM)),

              BlocBuilder<CategoryBloc, CategoryState>(
                builder: (context, state) {
                  if (state.isSalonsLoading && state.salons.isEmpty) {
                    return CategoryShimmers.buildSliverSalonListShimmer(context,
                        count: 5);
                  }

                  if (state.salonsError != null && state.salons.isEmpty) {
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(AppSizes.paddingXL),
                        child: Column(
                          children: [
                            Text(
                              state.salonsError!,
                              style: context.textTheme.bodyMedium?.copyWith(
                                color: Colors.red,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            TextButton(
                              key: const Key('category_retry'),
                              onPressed: _loadSalons,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  if (state.salons.isEmpty) {
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(AppSizes.paddingXL),
                        child: Center(
                          child: Text(
                            _filters.activeCount > 0
                                ? 'No salons match these filters'
                                : 'No salons offer $_selectedCategoryName nearby',
                            key: const Key('category_empty'),
                            style: context.textTheme.bodyMedium?.copyWith(
                              color: context.colorScheme.onSurface
                                  .withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: EdgeInsets.symmetric(
                      horizontal: HomeDesignTokens.screenGutter.w,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final salon = state.salons[index];
                          return Padding(
                            padding: EdgeInsets.only(bottom: 14.h),
                            child: CategorySalonRow(
                              salon: salon,
                              categoryName: _selectedCategoryName,
                              onTap: () =>
                                  _openSalon(salon.id, salon.salonName),
                              onBook: () =>
                                  _openSalon(salon.id, salon.salonName),
                            ),
                          );
                        },
                        childCount: state.salons.length,
                      ),
                    ),
                  );
                },
              ),

              // Loading indicator for infinite scroll
              BlocBuilder<CategoryBloc, CategoryState>(
                builder: (context, state) {
                  if (!state.isLoadingMoreSalons) {
                    return const SliverToBoxAdapter(child: SizedBox.shrink());
                  }
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(AppSizes.paddingL),
                      child: const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                      ),
                    ),
                  );
                },
              ),

              SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceXXL)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Delegate for sticky category section
class _CategorySectionDelegate extends SliverPersistentHeaderDelegate {
  final int selectedCategoryIndex;
  final Function(String categoryName, int categoryIndex, String categoryId)
      onCategoryTap;
  final List<CategoryEntity>? categories;
  final String? allImageUrl;

  _CategorySectionDelegate({
    required this.selectedCategoryIndex,
    required this.onCategoryTap,
    this.categories,
    this.allImageUrl,
  });

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return CategorySection(
      selectedCategoryIndex: selectedCategoryIndex,
      onCategoryTap: onCategoryTap,
      categories: categories,
      allImageUrl: allImageUrl,
    );
  }

  @override
  double get maxExtent => 108;

  @override
  double get minExtent => 108;

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) {
    return true;
  }
}
