import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/constants/salon_detail_design_tokens.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/services/app_analytics_service.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_event.dart'
    as fav_event;
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/shared/domain/usecases/get_salons_usecase.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/bloc/salon_detail_bloc.dart';
import 'package:tressy/features/salon_details/presentation/bloc/salon_detail_event.dart';
import 'package:tressy/features/salon_details/presentation/bloc/salon_detail_state.dart';
import 'package:tressy/features/salon_details/presentation/cubit/salon_details_page_cubit.dart';
import 'package:tressy/features/salon_details/presentation/cubit/salon_details_page_state.dart';
import 'package:tressy/features/salon_details/presentation/widgets/gloup_flash_card.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_details_action_bar.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_details_bottom_bar.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_details_sections.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_details_shimmers.dart';
import 'package:tressy/features/salon_details/presentation/utils/salon_share.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_all_reviews_sheet.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_gallery_section.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_header_section.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_reviews_section.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_services_section.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_team_section.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/widgets/error_widget.dart' as custom;

class SalonDetailsPage extends StatefulWidget {
  final String? salonId;

  const SalonDetailsPage({
    super.key,
    this.salonId,
  });

  @override
  State<SalonDetailsPage> createState() => _SalonDetailsPageState();
}

class SalonDetailsPageWrapper extends StatelessWidget {
  final String? salonId;

  const SalonDetailsPageWrapper({
    super.key,
    this.salonId,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) =>
              sl<SalonDetailBloc>()..add(LoadSalonDetailEvent(salonId ?? '')),
        ),
        BlocProvider(create: (context) => SalonDetailsPageCubit()),
      ],
      child: SalonDetailsPage(salonId: salonId),
    );
  }
}

class _SalonDetailsPageState extends State<SalonDetailsPage>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<String> _servicesGender = ValueNotifier<String>('all');
  final GlobalKey _tabsAnchorKey = GlobalKey();
  final ValueNotifier<bool> _tabsPinnedNotifier = ValueNotifier<bool>(false);
  late AnimationController _bottomNavController;
  late Animation<Offset> _bottomNavAnimation;
  List<SalonEntity> _nearbyUnisexSalons = const [];
  bool _isFavoriteLocal = false;
  bool _isProgrammaticScroll = false;
  bool _scrollSyncScheduled = false;

  bool _resolveIsFavorite(BuildContext context) {
    try {
      final favState = context.read<FavoritesBloc?>()?.state;
      final storeIdInt = int.tryParse(widget.salonId ?? '');
      if (favState is FavoritesState) {
        if (storeIdInt != null &&
            favState.optimisticUpdates.containsKey(storeIdInt)) {
          return favState.optimisticUpdates[storeIdInt]!;
        }
        return favState.favoritesList.any((s) => s.id == widget.salonId) ||
            _isFavoriteLocal;
      }
    } catch (_) {}
    return _isFavoriteLocal;
  }

  void _toggleFavorite(BuildContext context) {
    final current = _resolveIsFavorite(context);
    setState(() => _isFavoriteLocal = !current);
    final storeIdInt = int.tryParse(widget.salonId ?? '');
    if (storeIdInt == null) return;
    try {
      context
          .read<FavoritesBloc?>()
          ?.add(fav_event.ToggleFavoriteEvent(storeIdInt, current));
    } catch (_) {}
  }

  Widget _buildOffersAndFlashSection(
    BuildContext context,
    bool isDarkMode,
    SalonDetailEntity salon,
    Map<int, ServiceEntity> selectedServices,
  ) {
    final discounted = salon.services
        .where((s) => s.originalPrice != null && s.originalPrice! > s.price)
        .toList();
    final maxPct = discounted
        .map((s) => (((s.originalPrice! - s.price) / s.originalPrice!) * 100)
            .round())
        .fold<int>(0, (a, b) => a > b ? a : b);
    final offers = discounted.isEmpty
        ? const <(bool, IconData, String, String)>[]
        : [
            (
              true,
              Icons.percent_rounded,
              'Save on ${discounted.length} ${discounted.length == 1 ? 'service' : 'services'}',
              maxPct > 0
                  ? 'Up to $maxPct% off menu prices'
                  : 'Special menu pricing',
            ),
          ];
    final now = DateTime.now();
    final todayEvening = DateTime(now.year, now.month, now.day, 18, 30);
    final flashEndTime = todayEvening.isAfter(now)
        ? todayEvening
        : now.add(const Duration(hours: 2, minutes: 30));
    // Only a service that really has a lower price can be a flash deal.
    final flashService = discounted.isNotEmpty ? discounted.first : null;

    return ColoredBox(
      color: isDarkMode
          ? AppColors.surfaceDark
          : HomeDesignTokens.pageBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (discounted.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 20.h, 16.w, 10.h),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Offers for you',
                    style: GoogleFonts.inter(
                      fontSize: 16.sp,
                      height: 22 / 16,
                      fontWeight: FontWeight.w600,
                      color: isDarkMode
                          ? Colors.white
                          : HomeDesignTokens.textPrimary,
                    ),
                  ),
                  Text(
                    '${offers.length} ${offers.length == 1 ? 'offer' : 'offers'}',
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      height: 16 / 12,
                      fontWeight: FontWeight.w400,
                      color: isDarkMode
                          ? AppColors.textSecondaryDark
                          : HomeDesignTokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 62.h,
              child: ListView.separated(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                scrollDirection: Axis.horizontal,
                itemCount: offers.length,
                separatorBuilder: (_, __) => SizedBox(width: 10.w),
                itemBuilder: (_, index) {
                  final (highlighted, icon, title, subtitle) = offers[index];
                  return Container(
                    width: 250.w,
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    decoration: BoxDecoration(
                      color: highlighted
                          ? (isDarkMode
                              ? const Color(0xFF1E3A5F)
                              : HomeDesignTokens.accentBlueBg)
                          : (isDarkMode
                              ? AppColors.surfaceDark
                              : HomeDesignTokens.surface),
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(
                        color: highlighted
                            ? HomeDesignTokens.accentBlueBorder
                            : (isDarkMode
                                ? AppColors.borderDark
                                : HomeDesignTokens.border),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36.w,
                          height: 36.w,
                          decoration: BoxDecoration(
                            color: highlighted
                                ? Colors.white
                                : const Color(0xFFEEF0F3),
                            borderRadius: BorderRadius.circular(11.r),
                          ),
                          child: Icon(
                            icon,
                            size: 18.w,
                            color: highlighted
                                ? HomeDesignTokens.accentBlue
                                : HomeDesignTokens.textPrimary,
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 14.sp,
                                  height: 20 / 14,
                                  fontWeight: FontWeight.w700,
                                  color: isDarkMode
                                      ? Colors.white
                                      : HomeDesignTokens.textPrimary,
                                ),
                              ),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 12.sp,
                                  height: 16 / 12,
                                  color: isDarkMode
                                      ? AppColors.textSecondaryDark
                                      : HomeDesignTokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
          if (flashService != null)
            GloUpFlashCard(
              salonDetail: salon,
              flashService: flashService,
              flashEndTime: flashEndTime,
              isAdded: selectedServices.containsKey(flashService.id),
              onBookFlash: _toggleService,
            ),
        ],
      ),
    );
  }

  void _openMenuSheet(BuildContext context, SalonDetailEntity salon) {
    // Same services as the page: only the chosen gender, and no empty types.
    final gender = _servicesGender.value;
    final shown = salon.services.where((s) {
      if (gender == 'all') return true;
      final g = resolveServiceGender(s, salon.gender);
      return g == 'unisex' || g == gender;
    }).toList();
    // Keep the page's own category order so the tapped row maps to its index.
    final allCats = [
      'Featured',
      ...SalonDetailsPageCubit.getUniqueCategories(salon.services),
    ];
    final rows = <int>[
      for (var i = 0; i < allCats.length; i++)
        if (allCats[i] == 'Featured' ||
            shown.any((s) => s.category == allCats[i]))
          i,
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Service menu',
              style: GoogleFonts.inter(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: HomeDesignTokens.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: rows.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, color: HomeDesignTokens.border),
                itemBuilder: (_, row) {
                  final idx = rows[row];
                  final cat = allCats[idx];
                  final count = cat == 'Featured'
                      ? shown.length
                      : shown.where((s) => s.category == cat).length;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      cat == 'Featured' ? 'All services' : cat,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: HomeDesignTokens.textPrimary,
                      ),
                    ),
                    trailing: Text(
                      '$count',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: HomeDesignTokens.textSecondary,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      final cubit = context.read<SalonDetailsPageCubit>();
                      cubit.setServiceCategoryIndex(idx);
                      _scrollToSection(0);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _bottomNavController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _bottomNavAnimation = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _bottomNavController,
      curve: Curves.easeOutCubic,
    ));
    _loadNearbyUnisexSalons();
  }

  Future<void> _loadNearbyUnisexSalons() async {
    try {
      final loc = context.read<LocationProvider>();
      final res = await sl<GetSalonsUseCase>().callPage(
        GetSalonsParams(
          latitude: loc.latitude,
          longitude: loc.longitude,
          gender: 'unisex',
          limit: 6,
          page: 1,
        ),
      );
      res.fold((_) {}, (page) {
        if (mounted) {
          setState(() {
            _nearbyUnisexSalons = page.salons
                .where((s) => s.id != widget.salonId)
                .toList();
          });
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _tabsPinnedNotifier.dispose();
    _servicesGender.dispose();
    _bottomNavController.dispose();
    super.dispose();
  }

  Future<void> _scrollToSection(int index) async {
    if (!mounted) return;
    final pageCubit = context.read<SalonDetailsPageCubit>();
    if (index < 0 || index >= pageCubit.tabs.length) return;
    pageCubit.setActiveTab(index);
    await _scrollToSectionByName(pageCubit.tabs[index]);
  }

  Future<void> _scrollToSectionByName(String sectionName) async {
    if (!mounted) return;
    final pageCubit = context.read<SalonDetailsPageCubit>();
    final targetKey = pageCubit.sectionKeys[sectionName];
    final targetCtx = targetKey?.currentContext;
    if (targetCtx == null || !_scrollController.hasClients) return;

    final ro = targetCtx.findRenderObject();
    if (ro is! RenderBox || !ro.attached) return;

    final stickyHeaderBottom = SalonDetailsActionBar.barHeight(context) + 44.0;
    final rawTarget =
        _scrollController.offset + ro.localToGlobal(Offset.zero).dy - stickyHeaderBottom;
    final clamped = rawTarget.clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );

    _isProgrammaticScroll = true;
    try {
      await _scrollController.animateTo(
        clamped,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } finally {
      _isProgrammaticScroll = false;
    }
  }

  void _onScroll() {
    if (!mounted) return;
    _syncScrollState();
    // ScrollController fires before layout flushes RenderBox coordinates, so
    // re-sync post-frame to read accurate localToGlobal positions when settled.
    if (!_scrollSyncScheduled) {
      _scrollSyncScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollSyncScheduled = false;
        if (mounted) {
          _syncScrollState();
        }
      });
    }
  }

  void _syncScrollState() {
    if (!mounted) return;
    final screenHeight = context.screenHeight;
    final carouselHeight =
        screenHeight * SalonDetailDesignTokens.carouselHeightFraction;
    final actionBarH = SalonDetailsActionBar.barHeight(context);
    final pageCubit = context.read<SalonDetailsPageCubit>();

    final ctx = _tabsAnchorKey.currentContext;
    final ro = ctx?.findRenderObject();
    final tabHeight = (ro is RenderBox && ro.hasSize) ? ro.size.height : 44.0;

    bool? resolvedPinned;
    if (ro is RenderBox && ro.attached && ro.hasSize) {
      resolvedPinned = ro.localToGlobal(Offset.zero).dy <= actionBarH;
    }
    final servicesCtx = pageCubit.sectionKeys['Services']?.currentContext;
    final servicesRo = servicesCtx?.findRenderObject();
    if (servicesRo is RenderBox && servicesRo.attached && servicesRo.hasSize) {
      final servicesPinned =
          servicesRo.localToGlobal(Offset.zero).dy <= actionBarH + tabHeight;
      if (resolvedPinned == null || servicesPinned) {
        resolvedPinned = servicesPinned;
      }
    }
    if (resolvedPinned != null && _tabsPinnedNotifier.value != resolvedPinned) {
      _tabsPinnedNotifier.value = resolvedPinned;
    }

    final isCollapsed = _tabsPinnedNotifier.value ||
        (_scrollController.hasClients &&
            _scrollController.offset > (carouselHeight * 0.5));
    pageCubit.setCollapsed(isCollapsed);

    // Sync active tab with whichever stacked section is below the sticky tab bar.
    if (!_isProgrammaticScroll && _tabsPinnedNotifier.value) {
      final atBottom = _scrollController.hasClients &&
          _scrollController.position.maxScrollExtent > 0 &&
          (_scrollController.position.maxScrollExtent -
                  _scrollController.offset) <=
              8;
      // A section counts as "on screen" once its heading reaches the top
      // third, so a short section above it (Photos) does not keep the tab.
      final thresholdY = atBottom
          ? screenHeight * 0.65
          : actionBarH + 44.0 + screenHeight * 0.3;
      var matchedIndex = 0;
      var bestDy = double.negativeInfinity;
      for (var i = 0; i < pageCubit.tabs.length; i++) {
        final secCtx = pageCubit.sectionKeys[pageCubit.tabs[i]]?.currentContext;
        if (secCtx == null) continue;
        final secRo = secCtx.findRenderObject();
        if (secRo is RenderBox && secRo.attached) {
          final dy = secRo.localToGlobal(Offset.zero).dy;
          if (dy <= thresholdY && dy > bestDy) {
            bestDy = dy;
            matchedIndex = i;
          }
        }
      }
      pageCubit.setActiveTab(matchedIndex);
    } else if (!_isProgrammaticScroll && !_tabsPinnedNotifier.value) {
      pageCubit.setActiveTab(0);
    }
  }

  Widget _buildTabBarRow(
    BuildContext context, {
    required bool isDarkMode,
    required SalonDetailState detailState,
    required SalonDetailsPageState pageState,
    required SalonDetailsPageCubit pageCubit,
  }) {
    return SalonHeaderSection(
      isDarkMode: isDarkMode,
      state: detailState,
      activeTabIndex: pageState.activeTabIndex,
      tabs: pageCubit.tabs,
      onTabChanged: _scrollToSection,
      onHoursTap: () => _scrollToSectionByName('Opening Hours'),
    ).buildPinnedTabBar(context);
  }

  Widget _buildFloatingMenuButton(
    BuildContext context, {
    required SalonDetailEntity? salon,
  }) {
    if (salon == null || salon.services.isEmpty) {
      return const SizedBox.shrink();
    }
    return Positioned(
      right: 16,
      bottom: 16,
      child: SafeArea(
        top: false,
        child: Material(
          color: const Color(0xFF262A30),
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            key: const Key('salon_floating_menu_btn'),
            onTap: () => _openMenuSheet(context, salon),
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.restaurant_menu_rounded,
                    size: 15,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Menu',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _toggleService(ServiceEntity service) {
    final cubit = context.read<SalonDetailsPageCubit>();
    final isAlreadySelected = cubit.state.selectedServices.containsKey(service.id);
    final wasEmpty = cubit.serviceCount == 0;
    cubit.toggleService(service);

    final storeId = int.tryParse(widget.salonId ?? '') ?? 0;
    AppAnalyticsService.instance.trackCart(
      screen: 'salon_details',
      action: isAlreadySelected ? 'remove' : 'add',
      storeId: storeId,
      serviceId: service.id,
    );
    AppAnalyticsService.instance.trackTap(
      isAlreadySelected ? 'remove_from_cart' : 'add_to_cart',
      screen: 'salon_details',
    );

    if (wasEmpty && cubit.serviceCount > 0) {
      _bottomNavController.forward();
    } else if (!wasEmpty && cubit.serviceCount == 0) {
      _bottomNavController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = context.screenHeight;
    final carouselHeight =
        screenHeight * SalonDetailDesignTokens.carouselHeightFraction;
    final isDarkMode = context.theme.brightness == Brightness.dark;

    return BlocConsumer<SalonDetailBloc, SalonDetailState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: AppColors.error,
            ),
          );
        }
      },
      builder: (context, detailState) {
        return BlocBuilder<SalonDetailsPageCubit, SalonDetailsPageState>(
          builder: (context, pageState) {
            final pageCubit = context.read<SalonDetailsPageCubit>();
            final tabBarWidget = _buildTabBarRow(
              context,
              isDarkMode: isDarkMode,
              detailState: detailState,
              pageState: pageState,
              pageCubit: pageCubit,
            );
            return Scaffold(
              backgroundColor: isDarkMode
                  ? AppColors.surfaceDark
                  : HomeDesignTokens.pageBackground,
              bottomNavigationBar: SalonDetailsBottomBar(
                isDarkMode: isDarkMode,
                bottomNavAnimation: _bottomNavAnimation,
                selectedServices: pageState.selectedServices,
                totalPrice: pageCubit.totalPrice,
                serviceCount: pageCubit.serviceCount,
                highestOfferPercentage: pageCubit.highestOfferPercentage,
                totalDurationMinutes: pageCubit.totalDurationMinutes,
                totalSavings: pageCubit.totalSavings,
                salonId: widget.salonId,
              ),
              body: Stack(
                children: [
                  CustomScrollView(
                    controller: _scrollController,
                    clipBehavior: Clip.none,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Builder(
                          builder: (context) {
                            final headerWidget = SalonHeaderSection(
                              isDarkMode: isDarkMode,
                              state: detailState,
                              activeTabIndex: pageState.activeTabIndex,
                              tabs: pageCubit.tabs,
                              onTabChanged: _scrollToSection,
                              onHoursTap: () =>
                                  _scrollToSectionByName('Opening Hours'),
                            );
                            final heroHeight = carouselHeight +
                                MediaQuery.of(context).padding.top;
                            return Stack(
                              children: [
                                SizedBox(
                                  height: heroHeight,
                                  child: detailState.isLoading
                                      ? SalonDetailsShimmers
                                          .buildCarouselShimmer(
                                              context, isDarkMode)
                                      : detailState.salonDetail != null
                                          ? SalonGallerySection(
                                              carouselHeight: heroHeight,
                                              isDarkMode: isDarkMode,
                                              isFullyExpanded: true,
                                              salonDetail:
                                                  detailState.salonDetail!,
                                              currentImageIndex:
                                                  pageState.currentImageIndex,
                                              onImageChanged: (index) {
                                                context
                                                    .read<
                                                        SalonDetailsPageCubit>()
                                                    .setImageIndex(index);
                                              },
                                            )
                                          : const SizedBox.shrink(),
                                ),
                                Padding(
                                  padding:
                                      EdgeInsets.only(top: heroHeight - 28),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      headerWidget.buildFloatingCard(context),
                                      if (detailState.salonDetail != null)
                                        _buildOffersAndFlashSection(
                                          context,
                                          isDarkMode,
                                          detailState.salonDetail!,
                                          pageState.selectedServices,
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(top: 20.h),
                          child: KeyedSubtree(
                            key: _tabsAnchorKey,
                            child: tabBarWidget,
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: _buildContent(
                          context: context,
                          isDarkMode: isDarkMode,
                          detailState: detailState,
                          pageState: pageState,
                          pageCubit: pageCubit,
                        ),
                      ),
                    ],
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: _tabsPinnedNotifier,
                    builder: (context, pinned, _) {
                      if (!pinned) return const SizedBox.shrink();
                      return Positioned(
                        top: SalonDetailsActionBar.barHeight(context),
                        left: 0,
                        right: 0,
                        child: tabBarWidget,
                      );
                    },
                  ),
                  SalonDetailsActionBar(
                    isCollapsed: pageState.isCollapsed,
                    isDarkMode: isDarkMode,
                    isFavorite: _resolveIsFavorite(context),
                    onToggleFavorite: detailState.salonDetail != null
                        ? () => _toggleFavorite(context)
                        : null,
                    onShare: detailState.salonDetail != null
                        ? () => SalonShare.shareSalon(detailState.salonDetail!)
                        : null,
                  ),
                  // Hidden at the top of an empty cart (it sat on the flash
                  // card's "Book at" button); once a service is added it
                  // stays above the cart bar, as in Figma.
                  ValueListenableBuilder<bool>(
                    valueListenable: _tabsPinnedNotifier,
                    builder: (context, pinned, _) =>
                        pinned || pageState.selectedServices.isNotEmpty
                        ? _buildFloatingMenuButton(
                            context,
                            salon: detailState.salonDetail,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildContent({
    required BuildContext context,
    required bool isDarkMode,
    required SalonDetailState detailState,
    required SalonDetailsPageState pageState,
    required SalonDetailsPageCubit pageCubit,
  }) {
    if (detailState.isLoading) {
      return Column(
        children: [
          ...SalonDetailsSections.buildSectionShimmers(
            context: context,
            tabs: pageCubit.tabs,
            isDarkMode: isDarkMode,
            sectionKeys: pageCubit.sectionKeys,
          ),
          const SizedBox(height: 100),
        ],
      );
    }

    if (detailState.errorMessage != null && detailState.salonDetail == null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(AppSizes.paddingXL),
          child: custom.ErrorDisplayWidget(
            message: detailState.errorMessage!,
            onRetry: () {
              context
                  .read<SalonDetailBloc>()
                  .add(LoadSalonDetailEvent(widget.salonId ?? ''));
            },
          ),
        ),
      );
    }

    if (detailState.salonDetail == null) {
      return const SizedBox.shrink();
    }

    final salonDetail = detailState.salonDetail!;
    final servicesSection = SalonServicesSection(
      isDarkMode: isDarkMode,
      salonDetail: salonDetail,
      selectedServices: pageState.selectedServices,
      activeServiceCategoryIndex: pageState.activeServiceCategoryIndex,
      onServiceCategoryChanged: (index) {
        context.read<SalonDetailsPageCubit>().setServiceCategoryIndex(index);
      },
      onToggleService: _toggleService,
      nearbyUnisexSalons: _nearbyUnisexSalons,
      genderNotifier: _servicesGender,
    );
    final teamSection = SalonTeamSection(
      isDarkMode: isDarkMode,
      salonDetail: salonDetail,
    );
    final reviewsSection = SalonReviewsSection(
      isDarkMode: isDarkMode,
      salonDetail: salonDetail,
      activeReviewFilterIndex: pageState.activeReviewFilterIndex,
      onReviewFilterChanged: (index) {
        context.read<SalonDetailsPageCubit>().setReviewFilterIndex(index);
      },
      onSeeAll: salonDetail.reviews.isNotEmpty
          ? () => SalonAllReviewsSheet.show(
                context,
                salonDetail: salonDetail,
                isDarkMode: isDarkMode,
                initialFilterIndex: pageState.activeReviewFilterIndex,
              )
          : null,
    );
    final sectionDividerColor =
        isDarkMode ? AppColors.borderDark : HomeDesignTokens.border;

    return Column(
      children: [
        for (var i = 0; i < SalonDetailsPageCubit.sectionOrder.length; i++) ...[
          if (i > 0)
            Divider(height: 1, thickness: 1, color: sectionDividerColor),
          SalonDetailsSections(
            title: SalonDetailsPageCubit.sectionOrder[i],
            isDarkMode: isDarkMode,
            salonDetail: salonDetail,
            sectionKey:
                pageCubit.sectionKeys[SalonDetailsPageCubit.sectionOrder[i]],
            onReviewsSeeAll: salonDetail.reviews.isNotEmpty
                ? () => SalonAllReviewsSheet.show(
                      context,
                      salonDetail: salonDetail,
                      isDarkMode: isDarkMode,
                      initialFilterIndex: pageState.activeReviewFilterIndex,
                    )
                : null,
            servicesSection: servicesSection,
            teamSection: teamSection,
            reviewsSection: reviewsSection,
          ),
        ],
        const SizedBox(height: 100),
      ],
    );
  }
}
