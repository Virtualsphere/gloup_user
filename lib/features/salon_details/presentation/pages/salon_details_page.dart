import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
  late AnimationController _bottomNavController;
  late Animation<Offset> _bottomNavAnimation;
  List<SalonEntity> _nearbyUnisexSalons = const [];
  bool _isFavoriteLocal = false;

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

  void _openMenuSheet(BuildContext context, SalonDetailEntity salon) {
    final categories = SalonDetailsPageCubit.getUniqueCategories(salon.services);
    final allCats = ['Featured', ...categories];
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
                itemCount: allCats.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, color: HomeDesignTokens.border),
                itemBuilder: (_, idx) {
                  final cat = allCats[idx];
                  final count = cat == 'Featured'
                      ? salon.services.length
                      : salon.services.where((s) => s.category == cat).length;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      cat,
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
                      cubit.setActiveTab(0);
                      cubit.setServiceCategoryIndex(idx);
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
    _bottomNavController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!mounted) return;
    final screenHeight = context.screenHeight;
    final carouselHeight =
        screenHeight * SalonDetailDesignTokens.carouselHeightFraction;
    final isCollapsed = _scrollController.hasClients &&
        _scrollController.offset > (carouselHeight * 0.5);
    context.read<SalonDetailsPageCubit>().setCollapsed(isCollapsed);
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
    final collapsedHeight = screenHeight * 0.08;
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
            return Scaffold(
              backgroundColor: isDarkMode
                  ? AppColors.surfaceDark
                  : SalonDetailDesignTokens.pageBackground,
              floatingActionButton: detailState.salonDetail != null &&
                      detailState.salonDetail!.services.isNotEmpty
                  ? FloatingActionButton.extended(
                      onPressed: () =>
                          _openMenuSheet(context, detailState.salonDetail!),
                      backgroundColor: const Color(0xFF1F2937),
                      foregroundColor: Colors.white,
                      elevation: 4,
                      icon: const Icon(Icons.list_rounded, size: 18),
                      label: Text(
                        'Menu',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  : null,
              bottomNavigationBar: SalonDetailsBottomBar(
                isDarkMode: isDarkMode,
                bottomNavAnimation: _bottomNavAnimation,
                selectedServices: pageState.selectedServices,
                totalPrice: pageCubit.totalPrice,
                serviceCount: pageCubit.serviceCount,
                highestOfferPercentage: pageCubit.highestOfferPercentage,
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
                              onTabChanged: (index) {
                                context
                                    .read<SalonDetailsPageCubit>()
                                    .setActiveTab(index);
                              },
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
                                      EdgeInsets.only(top: heroHeight - 24),
                                  child: headerWidget.buildFloatingCard(context),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: SalonStickyHeaderDelegate(
                          extent: 48 +
                              (pageState.isCollapsed
                                  ? collapsedHeight
                                  : 0),
                          child: Container(
                            color: isDarkMode
                                ? AppColors.surfaceDark
                                : SalonDetailDesignTokens.pageBackground,
                            alignment: Alignment.bottomCenter,
                            child: SalonHeaderSection(
                              isDarkMode: isDarkMode,
                              state: detailState,
                              activeTabIndex: pageState.activeTabIndex,
                              tabs: pageCubit.tabs,
                              onTabChanged: (index) {
                                context
                                    .read<SalonDetailsPageCubit>()
                                    .setActiveTab(index);
                              },
                            ).buildPinnedTabBar(context),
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
    final activeTitle = pageCubit.tabs[pageState.activeTabIndex];

    return Column(
      children: [
        SalonDetailsSections(
          title: activeTitle,
          isDarkMode: isDarkMode,
          salonDetail: salonDetail,
          sectionKey: pageCubit.sectionKeys[activeTitle],
          onReviewsSeeAll: salonDetail.reviews.isNotEmpty
              ? () => SalonAllReviewsSheet.show(
                    context,
                    salonDetail: salonDetail,
                    isDarkMode: isDarkMode,
                    initialFilterIndex: pageState.activeReviewFilterIndex,
                  )
              : null,
          servicesSection: SalonServicesSection(
            isDarkMode: isDarkMode,
            salonDetail: salonDetail,
            selectedServices: pageState.selectedServices,
            activeServiceCategoryIndex: pageState.activeServiceCategoryIndex,
            onServiceCategoryChanged: (index) {
              context
                  .read<SalonDetailsPageCubit>()
                  .setServiceCategoryIndex(index);
            },
            onToggleService: _toggleService,
            nearbyUnisexSalons: _nearbyUnisexSalons,
          ),
          teamSection: SalonTeamSection(
            isDarkMode: isDarkMode,
            salonDetail: salonDetail,
          ),
          reviewsSection: SalonReviewsSection(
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
          ),
        ),
        const SizedBox(height: 100),
      ],
    );
  }
}
