import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_icons.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/utils/category_image_resolver.dart';
import 'package:tressy/features/home/data/home_gender_store.dart';
import 'package:tressy/features/home/domain/entities/home_gender.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/cubit/salon_details_page_cubit.dart';
import 'package:tressy/features/salon_details/presentation/widgets/services_filter_sheet.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/shared/extensions/string_extensions.dart';
import 'package:tressy/shared/widgets/category_image.dart';
import 'package:tressy/shared/widgets/salon_network_image.dart';

class SalonServicesSection extends StatefulWidget {
  final bool isDarkMode;
  final SalonDetailEntity salonDetail;
  final Map<int, ServiceEntity> selectedServices;
  final int activeServiceCategoryIndex;
  final ValueChanged<int> onServiceCategoryChanged;
  final ValueChanged<ServiceEntity> onToggleService;
  final List<SalonEntity> nearbyUnisexSalons;

  const SalonServicesSection({
    super.key,
    required this.isDarkMode,
    required this.salonDetail,
    required this.selectedServices,
    required this.activeServiceCategoryIndex,
    required this.onServiceCategoryChanged,
    required this.onToggleService,
    this.nearbyUnisexSalons = const [],
    this.genderNotifier,
  });

  /// Told which gender's services are showing, so the Menu sheet counts the
  /// same services as the page.
  final ValueNotifier<String>? genderNotifier;

  @override
  State<SalonServicesSection> createState() => _SalonServicesSectionState();
}

class _SalonServicesSectionState extends State<SalonServicesSection> {
  ServiceFilterState _filterState = ServiceFilterState.empty;
  late String _selectedGender; // Always 'male' or 'female' (Fixes #3)
  String _serviceSearchQuery = '';
  final Set<String> _expandedCategories = <String>{};
  final TextEditingController _serviceSearchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedGender = _initialGenderSelection();
    widget.genderNotifier?.value = _selectedGender;
  }

  void _setGender(String value) {
    setState(() => _selectedGender = value);
    widget.genderNotifier?.value = value;
  }

  /// 'male' / 'female' for a salon that serves only one gender, else null.
  /// Such a salon has no Male/Female selector (it showed "Male 30" for a
  /// women's salon).
  String? get _singleGenderSalon {
    final sg = widget.salonDetail.gender.toLowerCase();
    if (sg.contains('unisex') || sg.contains('both')) return null;
    final women = sg.contains('women') || sg.contains('female');
    final men = RegExp(r'\bmen\b|\bmale\b|gents').hasMatch(sg);
    if (women && !men) return 'female';
    if (men && !women) return 'male';
    return null;
  }

  String _initialGenderSelection() {
    final only = _singleGenderSalon;
    if (only != null) return only;
    final maleCount = widget.salonDetail.services.where((s) {
      final g = _resolveServiceGender(s, widget.salonDetail.gender);
      return g == 'male' || g == 'unisex';
    }).length;
    final femaleCount = widget.salonDetail.services.where((s) {
      final g = _resolveServiceGender(s, widget.salonDetail.gender);
      return g == 'female' || g == 'unisex';
    }).length;

    HomeGender? stored;
    try {
      stored = HomeGenderStore.load();
    } catch (_) {}

    if (stored?.tab == HomeGenderTab.female && femaleCount > 0) return 'female';
    if (stored?.tab == HomeGenderTab.male && maleCount > 0) return 'male';
    final sg = widget.salonDetail.gender.toLowerCase();
    if ((sg.contains('women') || sg.contains('female')) && femaleCount > 0) {
      return 'female';
    }
    if ((sg.contains('men') || sg.contains('male')) &&
        !sg.contains('women') &&
        !sg.contains('female') &&
        maleCount > 0) {
      return 'male';
    }
    return maleCount >= femaleCount ? 'male' : 'female';
  }

  @override
  void dispose() {
    _serviceSearchController.dispose();
    super.dispose();
  }

  bool get isDarkMode => widget.isDarkMode;
  SalonDetailEntity get salonDetail => widget.salonDetail;
  Map<int, ServiceEntity> get selectedServices => widget.selectedServices;
  int get activeServiceCategoryIndex => widget.activeServiceCategoryIndex;
  ValueChanged<int> get onServiceCategoryChanged =>
      widget.onServiceCategoryChanged;
  ValueChanged<ServiceEntity> get onToggleService => widget.onToggleService;

  @override
  Widget build(BuildContext context) {
    return _buildServicesSection(context, isDarkMode, salonDetail);
  }

  List<ServiceEntity> _applyFilters(
    List<ServiceEntity> source,
    ServiceFilterState f,
    String genderFilter,
    String currentCategory,
  ) {
    return ServiceFilterState.apply(
      source,
      filter: f,
      salonGender: salonDetail.gender,
      genderFilter: genderFilter,
      currentCategory: currentCategory,
      searchQuery: _serviceSearchQuery,
    );
  }

  Widget _buildServicesSection(
      BuildContext context, bool isDarkMode, SalonDetailEntity salonDetail) {
    if (salonDetail.services.isEmpty) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16.w, 24.h, 16.w, 28.h),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            color: isDarkMode ? AppColors.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: isDarkMode ? AppColors.borderDark : HomeDesignTokens.border,
            ),
          ),
          child: Column(
            children: [
              Container(
                width: 56.w,
                height: 56.w,
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? AppColors.backgroundDark
                      : HomeDesignTokens.pageBackground,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.content_cut_rounded,
                  size: 26.w,
                  color: HomeDesignTokens.textHint,
                ),
              ),
              SizedBox(height: 14.h),
              Text(
                'No services listed yet',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: isDarkMode
                      ? AppColors.textPrimaryDark
                      : HomeDesignTokens.textPrimary,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                'This salon hasn\'t published its service menu yet. Explore nearby salons to book right away.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13.sp,
                  color: isDarkMode
                      ? AppColors.textSecondaryDark
                      : HomeDesignTokens.textSecondary,
                ),
              ),
              SizedBox(height: 16.h),
              SizedBox(
                width: double.infinity,
                height: 44.h,
                child: ElevatedButton(
                  onPressed: () =>
                      GoRouter.of(context).push(RouteNames.salonSearch),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: HomeDesignTokens.textPrimary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: Text(
                    'Explore nearby salons',
                    style: GoogleFonts.inter(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final serviceCategories =
        SalonDetailsPageCubit.getUniqueCategories(salonDetail.services)
            .where((c) =>
                c.toLowerCase() != 'popular' &&
                c.toLowerCase() != 'featured')
            .toList();
    final categoriesWithAll = ['Featured', ...serviceCategories];
    final currentCategory = categoriesWithAll[
        activeServiceCategoryIndex.clamp(0, categoriesWithAll.length - 1)];

    final maleCount = salonDetail.services.where((s) {
      final g = _resolveServiceGender(s, salonDetail.gender);
      return g == 'male' || g == 'unisex';
    }).length;
    final femaleCount = salonDetail.services.where((s) {
      final g = _resolveServiceGender(s, salonDetail.gender);
      return g == 'female' || g == 'unisex';
    }).length;

    final genderServices = _selectedGender == 'all'
        ? salonDetail.services
        : salonDetail.services.where((s) {
            final g = _resolveServiceGender(s, salonDetail.gender);
            return g == 'unisex' || g == _selectedGender;
          }).toList();

    final filteredServices = _applyFilters(
      salonDetail.services,
      _filterState,
      _selectedGender,
      currentCategory,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(0, 14.h, 0, 12.h),
          decoration: BoxDecoration(
            color: isDarkMode ? AppColors.surfaceDark : HomeDesignTokens.surface,
            border: Border(
              bottom: BorderSide(
                color: isDarkMode ? AppColors.borderDark : HomeDesignTokens.border,
                width: 1,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_singleGenderSalon == null)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: _buildGenderToggleBar(maleCount, femaleCount),
                ),
              SizedBox(height: 12.h),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: _buildServiceSearchField(),
              ),
              SizedBox(height: 12.h),
              _buildFilterChipBar(serviceCategories, currentCategory),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: 12.h),
          child: SizedBox(
            height: 34.h,
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var index = 0; index < categoriesWithAll.length; index++) ...[
                    Builder(
                      builder: (_) {
                        final category = categoriesWithAll[index];
                        final isActive = activeServiceCategoryIndex == index;
                        // "Popular" lists the top 4 when there are other types.
                        final count = category == 'Featured'
                            ? (serviceCategories.length > 1
                                ? math.min(genderServices.length, 4)
                                : genderServices.length)
                            : genderServices
                                .where((s) => s.category == category)
                                .length;
                        final label = category == 'Featured'
                            ? 'Popular · $count'
                            : '$category · $count';
                        // A type with nothing for this gender is not shown.
                        if (count == 0 && !isActive && category != 'Featured') {
                          return const SizedBox.shrink();
                        }

                        return GestureDetector(
                          onTap: () => onServiceCategoryChanged(index),
                          child: Container(
                            height: 34.h,
                            margin: EdgeInsets.only(
                              right: index == categoriesWithAll.length - 1
                                  ? 0
                                  : 8.w,
                            ),
                            padding: EdgeInsets.symmetric(horizontal: 12.w),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? (isDarkMode
                                      ? const Color(0xFF1E3A5F)
                                      : HomeDesignTokens.accentBlueBg)
                                  : (isDarkMode
                                      ? AppColors.surfaceDark
                                      : HomeDesignTokens.surface),
                              borderRadius: BorderRadius.circular(10.r),
                              border: Border.all(
                                color: isActive
                                    ? HomeDesignTokens.accentBlueBorder
                                    : (isDarkMode
                                        ? AppColors.borderDark
                                        : HomeDesignTokens.border),
                                width: 1,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                label,
                                style: GoogleFonts.inter(
                                  color: isActive
                                      ? (isDarkMode
                                          ? const Color(0xFF93C5FD)
                                          : HomeDesignTokens.accentBlue)
                                      : (isDarkMode
                                          ? AppColors.textPrimaryDark
                                          : HomeDesignTokens.textPrimary),
                                  fontSize: 13.sp,
                                  fontWeight: isActive
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  height: 16 / 13,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h),
          child: (_selectedGender != 'all' && genderServices.isEmpty)
              ? _buildGenderEmptyState(
                  context,
                  maleCount: maleCount,
                  femaleCount: femaleCount,
                )
              : (filteredServices.isEmpty && !_filterState.isEmpty)
                  ? _buildNoMatchFilterState(context, currentCategory)
                  : filteredServices.isEmpty
                      ? _buildEmptyCategoryState(currentCategory)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: isDarkMode
                                ? AppColors.surfaceDark
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16.r),
                            border: Border.all(
                              color: isDarkMode
                                  ? AppColors.borderDark
                                  : HomeDesignTokens.border,
                            ),
                            boxShadow: isDarkMode
                                ? null
                                : HomeDesignTokens.cardShadow,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding:
                                    EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 6.h),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        currentCategory == 'Featured'
                                            ? 'Popular at ${salonDetail.name}'
                                            : currentCategory,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 15.sp,
                                          fontWeight: FontWeight.w700,
                                          color: isDarkMode
                                              ? Colors.white
                                              : HomeDesignTokens.textPrimary,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 8.w),
                                    Builder(builder: (_) {
                                      final shown = _popularCapped(
                                              currentCategory,
                                              serviceCategories.length,
                                              filteredServices.length)
                                          ? 4
                                          : filteredServices.length;
                                      return Text(
                                      '$shown ${shown == 1 ? 'service' : 'services'}',
                                      style: GoogleFonts.inter(
                                        fontSize: 12.sp,
                                        color: HomeDesignTokens.textSecondary,
                                      ),
                                    );
                                    }),
                                  ],
                                ),
                              ),
                              Builder(
                                builder: (_) {
                                  final capInline = _popularCapped(
                                      currentCategory,
                                      serviceCategories.length,
                                      filteredServices.length);
                                  final displayed = capInline
                                      ? filteredServices.take(4).toList()
                                      : filteredServices;
                                  return Column(
                                    children: [
                                      for (var i = 0; i < displayed.length; i++) ...[
                                        _buildServiceCardWithCallback(
                                          service: displayed[i],
                                          isDarkMode: isDarkMode,
                                          salonGender: salonDetail.gender,
                                        ),
                                        if (i < displayed.length - 1)
                                          Padding(
                                            padding: EdgeInsets.symmetric(
                                                horizontal: 16.w),
                                            child: Divider(
                                              height: 1,
                                              thickness: 1,
                                              color: isDarkMode
                                                  ? AppColors.borderDark
                                                  : const Color(0xFFF1F5F9),
                                            ),
                                          ),
                                      ],
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        if (currentCategory == 'Featured' &&
                            _filterState.category == null &&
                            serviceCategories.isNotEmpty) ...[
                          SizedBox(height: 12.h),
                          _buildCategoryAccordionsCard(
                            serviceCategories: serviceCategories,
                            isDarkMode: isDarkMode,
                          ),
                        ],
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _buildGenderToggleBar(int maleCount, int femaleCount) {
    return Container(
      height: 42.h,
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : const Color(0xFFE9EBEE),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          _genderPill(
            icon: Icons.male_rounded,
            label: 'Male · $maleCount',
            value: 'male',
          ),
          _genderPill(
            icon: Icons.female_rounded,
            label: 'Female · $femaleCount',
            value: 'female',
          ),
        ],
      ),
    );
  }

  Widget _genderPill({
    required IconData icon,
    required String label,
    required String value,
  }) {
    final active = _selectedGender == value;
    final iconColor = value == 'female'
        ? HomeDesignTokens.accentBlue
        : HomeDesignTokens.textSecondary;

    return Expanded(
      child: GestureDetector(
        onTap: () => _setGender(value),
        child: Container(
          height: 36.h,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active
                ? (isDarkMode ? AppColors.backgroundDark : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(9.r),
            boxShadow: active
                ? const [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14.w,
                color: iconColor,
              ),
              SizedBox(width: 6.w),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 13.sp,
                  height: 16 / 13,
                  fontWeight: FontWeight.w600,
                  color: active
                      ? (isDarkMode
                          ? Colors.white
                          : HomeDesignTokens.textPrimary)
                      : HomeDesignTokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServiceSearchField() {
    return Container(
      height: 44.h,
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: isDarkMode ? AppColors.borderDark : const Color(0xFFF3F4F6),
        ),
      ),
      child: TextField(
        controller: _serviceSearchController,
        onChanged: (v) => setState(() => _serviceSearchQuery = v.trim()),
        style: GoogleFonts.inter(
          fontSize: 14.sp,
          color: isDarkMode ? Colors.white : HomeDesignTokens.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: 'Search in ${salonDetail.name} services',
          hintStyle: GoogleFonts.inter(
            fontSize: 14.sp,
            height: 17 / 14,
            color: HomeDesignTokens.textHint,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 17.w,
            color: HomeDesignTokens.textHint,
          ),
          suffixIcon: _serviceSearchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    size: 16.w,
                    color: HomeDesignTokens.textHint,
                  ),
                  onPressed: () {
                    _serviceSearchController.clear();
                    setState(() => _serviceSearchQuery = '');
                  },
                )
              : null,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          filled: false,
          contentPadding: EdgeInsets.symmetric(vertical: 11.h),
        ),
      ),
    );
  }

  Widget _buildFilterChipBar(
    List<String> serviceCategories,
    String currentCategory,
  ) {
    final activeCount = _filterState.activeCount;
    const chipBorder = Color(0xFFD9DDE2);
    return SizedBox(
      height: 32.h,
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
          GestureDetector(
            onTap: () async {
              final picked = await ServicesFilterSheet.show(
                context,
                initial: _filterState,
                categories: serviceCategories,
                countFor: (draft) => _applyFilters(
                  salonDetail.services,
                  draft,
                  _selectedGender,
                  currentCategory,
                ).length,
              );
              if (picked != null && mounted) {
                setState(() => _filterState = picked);
              }
            },
            child: Container(
              height: 32.h,
              padding: EdgeInsets.symmetric(horizontal: 11.w),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: activeCount > 0
                    ? HomeDesignTokens.accentBlueBg
                    : HomeDesignTokens.surface,
                borderRadius: BorderRadius.circular(9.r),
                border: Border.all(
                  color: activeCount > 0
                      ? HomeDesignTokens.accentBlueBorder
                      : chipBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tune_rounded,
                      size: 14.w,
                      color: activeCount > 0
                          ? HomeDesignTokens.accentBlue
                          : HomeDesignTokens.textPrimary),
                  SizedBox(width: 5.w),
                  Text(
                    'Filters',
                    style: GoogleFonts.inter(
                      fontSize: 12.5.sp,
                      height: 15 / 12.5,
                      fontWeight:
                          activeCount > 0 ? FontWeight.w600 : FontWeight.w500,
                      color: activeCount > 0
                          ? HomeDesignTokens.accentBlue
                          : HomeDesignTokens.textPrimary,
                    ),
                  ),
                  if (activeCount > 0) ...[
                    SizedBox(width: 5.w),
                    Container(
                      width: 17.w,
                      height: 17.w,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: HomeDesignTokens.accentBlue,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$activeCount',
                        style: GoogleFonts.inter(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(width: 8.w),
          GestureDetector(
            onTap: () async {
              final picked = await ServicesFilterSheet.show(
                context,
                initial: _filterState,
                categories: serviceCategories,
                countFor: (draft) => _applyFilters(
                  salonDetail.services,
                  draft,
                  _selectedGender,
                  currentCategory,
                ).length,
              );
              if (picked != null && mounted) {
                setState(() => _filterState = picked);
              }
            },
            child: Container(
              height: 32.h,
              padding: EdgeInsets.symmetric(horizontal: 11.w),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _filterState.sortBy != 'popular'
                    ? HomeDesignTokens.accentBlueBg
                    : HomeDesignTokens.surface,
                borderRadius: BorderRadius.circular(9.r),
                border: Border.all(
                  color: _filterState.sortBy != 'popular'
                      ? HomeDesignTokens.accentBlueBorder
                      : chipBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert_rounded,
                      size: 14.w,
                      color: _filterState.sortBy != 'popular'
                          ? HomeDesignTokens.accentBlue
                          : HomeDesignTokens.textPrimary),
                  SizedBox(width: 5.w),
                  Text(
                    'Sort',
                    style: GoogleFonts.inter(
                      fontSize: 12.5.sp,
                      height: 15 / 12.5,
                      fontWeight: _filterState.sortBy != 'popular'
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: _filterState.sortBy != 'popular'
                          ? HomeDesignTokens.accentBlue
                          : HomeDesignTokens.textPrimary,
                    ),
                  ),
                  SizedBox(width: 4.w),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      size: 12.w,
                      color: _filterState.sortBy != 'popular'
                          ? HomeDesignTokens.accentBlue
                          : HomeDesignTokens.textPrimary),
                ],
              ),
            ),
          ),
          SizedBox(width: 8.w),
          // Ticket #78 quick picks, then the Figma 10 ones.
          _inlineToggleChip(
            label: 'Highly booked',
            active: _filterState.popularOnly,
            onTap: () => setState(() => _filterState = _filterState.copyWith(
                popularOnly: !_filterState.popularOnly)),
          ),
          SizedBox(width: 8.w),
          _inlineToggleChip(
            label: 'Top offers',
            active: _filterState.withOffersOnly,
            onTap: () => setState(() => _filterState = _filterState.copyWith(
                withOffersOnly: !_filterState.withOffersOnly)),
          ),
          SizedBox(width: 8.w),
          _inlineToggleChip(
            label: 'Under ₹49',
            active: _filterState.maxPrice == 49,
            onTap: () => setState(() => _filterState = _filterState.copyWith(
                  maxPrice: _filterState.maxPrice == 49 ? null : 49,
                  clearMaxPrice: _filterState.maxPrice == 49,
                )),
          ),
          SizedBox(width: 8.w),
          _inlineToggleChip(
            label: 'Under ₹99',
            active: _filterState.maxPrice == 99,
            onTap: () => setState(() => _filterState = _filterState.copyWith(
                  maxPrice: _filterState.maxPrice == 99 ? null : 99,
                  clearMaxPrice: _filterState.maxPrice == 99,
                )),
          ),
          SizedBox(width: 8.w),
          _inlineToggleChip(
            label: 'Under ₹500',
            active: _filterState.maxPrice == 500,
            onTap: () => setState(() => _filterState = _filterState.copyWith(
                  maxPrice: _filterState.maxPrice == 500 ? null : 500,
                  clearMaxPrice: _filterState.maxPrice == 500,
                )),
          ),
          SizedBox(width: 8.w),
          _inlineToggleChip(
            label: 'Under 30 min',
            active: _filterState.maxDurationMinutes == 30,
            onTap: () => setState(() => _filterState = _filterState.copyWith(
                  maxDurationMinutes:
                      _filterState.maxDurationMinutes == 30 ? null : 30,
                  clearMaxDuration: _filterState.maxDurationMinutes == 30,
                )),
          ),
          if (_filterState.category != null) ...[
            SizedBox(width: 8.w),
            _removableChip(
              _filterState.category!,
              () => setState(
                  () => _filterState = _filterState.copyWith(clearCategory: true)),
            ),
          ],
          if (_filterState.maxDurationMinutes != null &&
              _filterState.maxDurationMinutes != 30) ...[
            SizedBox(width: 8.w),
            _removableChip(
              'Under ${_filterState.maxDurationMinutes} min',
              () => setState(() => _filterState =
                  _filterState.copyWith(clearMaxDuration: true)),
            ),
          ],
          if (_filterState.maxPrice != null &&
              _filterState.maxPrice != 49 &&
              _filterState.maxPrice != 99 &&
              _filterState.maxPrice != 500) ...[
            SizedBox(width: 8.w),
            _removableChip(
              'Under ${BookingFormatters.rupees(_filterState.maxPrice!)}',
              () => setState(() =>
                  _filterState = _filterState.copyWith(clearMaxPrice: true)),
            ),
          ],
          ],
        ),
      ),
    );
  }

  Widget _inlineToggleChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    final bgColor = active
        ? (isDarkMode ? const Color(0xFF1E3A5F) : HomeDesignTokens.accentBlueBg)
        : (isDarkMode ? AppColors.surfaceDark : HomeDesignTokens.surface);
    final borderColor = active
        ? (isDarkMode
            ? const Color(0xFF60A5FA)
            : HomeDesignTokens.accentBlueBorder)
        : (isDarkMode ? AppColors.borderDark : const Color(0xFFD9DDE2));
    final textColor = active
        ? (isDarkMode ? const Color(0xFF93C5FD) : HomeDesignTokens.accentBlue)
        : (isDarkMode ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 32.h,
        padding: EdgeInsets.symmetric(horizontal: 11.w),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(9.r),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12.5.sp,
            height: 15 / 12.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: textColor,
          ),
        ),
      ),
    );
  }

  Widget _removableChip(String label, VoidCallback onRemove) {
    return GestureDetector(
      onTap: onRemove,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: HomeDesignTokens.accentBlueBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: HomeDesignTokens.accentBlueBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12.sp,
                fontWeight: FontWeight.w500,
                color: HomeDesignTokens.accentBlue,
              ),
            ),
            SizedBox(width: 4.w),
            Icon(Icons.close_rounded,
                size: 13.w, color: HomeDesignTokens.accentBlue),
          ],
        ),
      ),
    );
  }

  /// 102-2 No-match service filter empty state + Closest matches
  /// A category (or search) with nothing in it: same look as the filter
  /// no-match screen instead of a bare "0 services" box.
  Widget _buildEmptyCategoryState(String currentCategory) {
    final label = currentCategory == 'Featured' ? 'this salon' : currentCategory;
    return Padding(
      key: const Key('empty_category_state'),
      padding: EdgeInsets.symmetric(vertical: 20.h),
      child: Column(
        children: [
          Container(
            width: 64.w,
            height: 64.w,
            decoration: BoxDecoration(
              color: HomeDesignTokens.pageBackground,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: HomeDesignTokens.border),
            ),
            child: Icon(Icons.search_off_rounded,
                size: 28.w, color: HomeDesignTokens.textHint),
          ),
          SizedBox(height: 14.h),
          Text(
            'No services in $label',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 16.sp,
              fontWeight: FontWeight.w700,
              color: HomeDesignTokens.textPrimary,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            'Try another category or clear your search.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13.sp,
              color: HomeDesignTokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoMatchFilterState(BuildContext context, String currentCategory) {
    final loosened = _applyFilters(
      salonDetail.services,
      _filterState.copyWith(clearMaxDuration: true, clearMaxPrice: true),
      _selectedGender,
      currentCategory,
    ).take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 20.h),
          child: Column(
            children: [
              Container(
                width: 64.w,
                height: 64.w,
                decoration: BoxDecoration(
                  color: HomeDesignTokens.pageBackground,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: HomeDesignTokens.border),
                ),
                child: Icon(Icons.filter_list_off_rounded,
                    size: 28.w, color: HomeDesignTokens.textHint),
              ),
              SizedBox(height: 14.h),
              Text(
                'No services match all ${_filterState.activeCount} ${_filterState.activeCount == 1 ? 'filter' : 'filters'}',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                'Remove a filter to see what\'s available.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13.sp,
                  color: HomeDesignTokens.textSecondary,
                ),
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(
                          () => _filterState = ServiceFilterState.empty),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HomeDesignTokens.textPrimary,
                        side: const BorderSide(color: HomeDesignTokens.border),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text(
                        'Clear all',
                        style: GoogleFonts.inter(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  if (_filterState.maxDurationMinutes != null) ...[
                    SizedBox(width: 10.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => setState(() => _filterState =
                            _filterState.copyWith(clearMaxDuration: true)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: HomeDesignTokens.textPrimary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        child: Text(
                          'Remove time filter',
                          style: GoogleFonts.inter(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ] else if (_filterState.maxPrice != null) ...[
                    SizedBox(width: 10.w),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () => setState(() => _filterState =
                            _filterState.copyWith(clearMaxPrice: true)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: HomeDesignTokens.textPrimary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        child: Text(
                          'Remove price filter',
                          style: GoogleFonts.inter(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        if (loosened.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Closest matches',
                style: GoogleFonts.inter(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
              Text(
                [
                  if (_filterState.category != null) _filterState.category!,
                  if (_filterState.popularOnly) 'highly booked',
                  if (_filterState.withOffersOnly) 'top offers',
                ].join(' · '),
                style: GoogleFonts.inter(
                  fontSize: 12.sp,
                  color: HomeDesignTokens.textSecondary,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          for (final s in loosened)
            _buildServiceCardWithCallback(
              service: s,
              isDarkMode: isDarkMode,
              salonGender: salonDetail.gender,
            ),
        ],
      ],
    );
  }

  /// 103-2 Gender empty state + nearby unisex salons carousel
  Widget _buildGenderEmptyState(
    BuildContext context, {
    required int maleCount,
    required int femaleCount,
  }) {
    final isMaleSelected = _selectedGender == 'male';
    final otherGender = isMaleSelected ? 'female' : 'male';
    final otherCount = isMaleSelected ? femaleCount : maleCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 22.h),
          child: Column(
            children: [
              Container(
                width: 64.w,
                height: 64.w,
                decoration: const BoxDecoration(
                  color: HomeDesignTokens.pageBackground,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isMaleSelected ? Icons.male_rounded : Icons.female_rounded,
                  size: 30.w,
                  color: HomeDesignTokens.textHint,
                ),
              ),
              SizedBox(height: 14.h),
              Text(
                isMaleSelected
                    ? 'No male services here yet'
                    : 'No female services here yet',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                '${salonDetail.name} currently serves ${isMaleSelected ? 'women' : 'men'} only. Switch to $otherGender services or try a unisex salon nearby.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13.sp,
                  color: HomeDesignTokens.textSecondary,
                ),
              ),
              SizedBox(height: 18.h),
              SizedBox(
                width: double.infinity,
                height: 44.h,
                child: ElevatedButton(
                  onPressed: () =>
                      GoRouter.of(context).push(RouteNames.salonSearch),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: HomeDesignTokens.textPrimary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: Text(
                    isMaleSelected
                        ? "See men's salons nearby"
                        : "See women's salons nearby",
                    style: GoogleFonts.inter(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (otherCount > 0) ...[
                SizedBox(height: 10.h),
                TextButton(
                  onPressed: () => _setGender(otherGender),
                  child: Text(
                    'View $otherGender services ($otherCount)',
                    style: GoogleFonts.inter(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                      color: HomeDesignTokens.accentBlue,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (widget.nearbyUnisexSalons.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Unisex salons near you',
                style: GoogleFonts.inter(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
              GestureDetector(
                onTap: () => GoRouter.of(context).push(RouteNames.salonSearch),
                child: Text(
                  'See all',
                  style: GoogleFonts.inter(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: HomeDesignTokens.accentBlue,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          SizedBox(
            height: 148.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.nearbyUnisexSalons.length,
              separatorBuilder: (_, __) => SizedBox(width: 12.w),
              itemBuilder: (_, index) {
                final s = widget.nearbyUnisexSalons[index];
                final img = s.images.isNotEmpty ? s.images.first : s.salonImage;
                return GestureDetector(
                  onTap: () => GoRouter.of(context).push(
                    RouteNames.salonDetails,
                    extra: {'salonId': s.id},
                  ),
                  child: Container(
                    width: 150.w,
                    decoration: BoxDecoration(
                      color: HomeDesignTokens.surface,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: HomeDesignTokens.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.vertical(
                              top: Radius.circular(12.r)),
                          child: SalonNetworkImage(
                            imageUrl: img,
                            width: 150.w,
                            height: 86.h,
                            showErrorLabel: false,
                            logTag: 'NearbyUnisex',
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.all(8.w),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.salonName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w700,
                                  color: HomeDesignTokens.textPrimary,
                                ),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                '${s.rating.toStringAsFixed(1)} ★ · ${s.distance.toStringAsFixed(1)} km',
                                style: GoogleFonts.inter(
                                  fontSize: 11.sp,
                                  color: HomeDesignTokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  /// "Popular" shows only the top 4 when the salon has other service types.
  bool _popularCapped(String category, int typeCount, int serviceCount) =>
      category == 'Featured' &&
      _filterState.isEmpty &&
      _serviceSearchQuery.isEmpty &&
      typeCount > 1 &&
      serviceCount > 4;

  String _resolveServiceGender(ServiceEntity service, String salonGender) =>
      resolveServiceGender(service, salonGender);

  String _formatDiscountLabel(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final cleaned = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return raw.trim();
    return '$cleaned% off';
  }

  (String label, Color bg, Color fg)? _serviceBadge(ServiceEntity service) {
    if (service.isPopular) {
      return ('Most booked', const Color(0xFFEFF6FF), const Color(0xFF2E6FA6));
    }
    return null;
  }

  Widget _buildServiceCardWithCallback({
    required ServiceEntity service,
    required bool isDarkMode,
    required String salonGender,
  }) {
    final isSelected = selectedServices.containsKey(service.id);
    final hasStrikePrice =
        service.originalPrice != null && service.originalPrice! > service.price;

    final primaryText =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final secondaryText =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
    final discountLabel = _formatDiscountLabel(service.discountPercentage);
    final badge = _serviceBadge(service);
    final durationText = service.duration.formattedDuration;
    final detailLine = durationText;

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (badge != null) ...[
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8.w,
                      vertical: 3.h,
                    ),
                    decoration: BoxDecoration(
                      color: badge.$2,
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: Text(
                      badge.$1,
                      style: GoogleFonts.inter(
                        color: badge.$3,
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SizedBox(height: 6.h),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        service.name,
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: 15.sp,
                          height: 20 / 15,
                          color: primaryText,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 5.h),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      BookingFormatters.rupees(service.price),
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.sp,
                        color: primaryText,
                      ),
                    ),
                    if (hasStrikePrice) ...[
                      SizedBox(width: 6.w),
                      Text(
                        BookingFormatters.rupees(service.originalPrice!),
                        style: GoogleFonts.inter(
                          color: const Color(0xFF9CA3AF),
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w400,
                          decoration: TextDecoration.lineThrough,
                          decorationColor: const Color(0xFF9CA3AF),
                        ),
                      ),
                    ],
                    if (discountLabel.isNotEmpty) ...[
                      SizedBox(width: 6.w),
                      Text(
                        discountLabel.toUpperCase(),
                        style: GoogleFonts.inter(
                          color: const Color(0xFF15803D),
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: 5.h),
                Row(
                  children: [
                    SvgPicture.asset(
                      AppIcons.icClock,
                      width: 12.w,
                      height: 12.w,
                      colorFilter: ColorFilter.mode(
                        secondaryText,
                        BlendMode.srcIn,
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Flexible(
                      child: Text(
                        detailLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: secondaryText,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: 12.w),
          _buildPhotoAddButton(service, isSelected),
        ],
      ),
    );
  }

  Widget _buildCategoryAccordionsCard({
    required List<String> serviceCategories,
    required bool isDarkMode,
  }) {
    final sections = <(String, List<ServiceEntity>)>[];
    for (final cat in serviceCategories) {
      final matching = _applyFilters(
        salonDetail.services,
        _filterState,
        _selectedGender,
        cat,
      );
      if (matching.isNotEmpty) {
        sections.add((cat, matching));
      }
    }
    if (sections.isEmpty) return const SizedBox.shrink();

    final dividerColor =
        isDarkMode ? AppColors.borderDark : HomeDesignTokens.border;

    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : HomeDesignTokens.surface,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: isDarkMode ? AppColors.borderDark : HomeDesignTokens.border,
        ),
        boxShadow: isDarkMode ? null : HomeDesignTokens.cardShadow,
      ),
      child: Column(
        children: [
          for (var sIdx = 0; sIdx < sections.length; sIdx++) ...[
            if (sIdx > 0) Divider(height: 1, thickness: 1, color: dividerColor),
            Builder(
              builder: (_) {
                final (cat, services) = sections[sIdx];
                final expanded = _expandedCategories.contains(cat);
                return Column(
                  children: [
                    GestureDetector(
                      key: Key('category_accordion_$cat'),
                      onTap: () => setState(() {
                        if (expanded) {
                          _expandedCategories.remove(cat);
                        } else {
                          _expandedCategories.add(cat);
                        }
                      }),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16.w,
                          vertical: 15.h,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                cat,
                                style: GoogleFonts.inter(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w700,
                                  color: isDarkMode
                                      ? AppColors.textPrimaryDark
                                      : HomeDesignTokens.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              '${services.length} ${services.length == 1 ? 'service' : 'services'}',
                              style: GoogleFonts.inter(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w500,
                                color: isDarkMode
                                    ? AppColors.textSecondaryDark
                                    : HomeDesignTokens.textSecondary,
                              ),
                            ),
                            SizedBox(width: 6.w),
                            Icon(
                              expanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 18.w,
                              color: isDarkMode
                                  ? AppColors.textSecondaryDark
                                  : HomeDesignTokens.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (expanded) ...[
                      Divider(height: 1, thickness: 1, color: dividerColor),
                      for (var i = 0; i < services.length; i++) ...[
                        _buildServiceCardWithCallback(
                          service: services[i],
                          isDarkMode: isDarkMode,
                          salonGender: salonDetail.gender,
                        ),
                        if (i < services.length - 1)
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16.w),
                            child: Divider(
                              height: 1,
                              thickness: 1,
                              color: dividerColor,
                            ),
                          ),
                      ],
                    ],
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPhotoAddButton(ServiceEntity service, bool isSelected) {
    final fallbackUrl = salonDetail.images.isNotEmpty
        ? salonDetail.images[service.id.abs() % salonDetail.images.length]
        : '';
    final specificNameAsset =
        CategoryImageResolver.localAssetForCategory(service.name);
    final categoryAsset =
        CategoryImageResolver.localAssetForCategory(service.category);
    final hasLocalAsset = specificNameAsset != null || categoryAsset != null;
    final resolvedCategoryKey = specificNameAsset != null
        ? service.name
        : (service.category.isNotEmpty ? service.category : service.name);
    final networkUrl = (service.categoryImage ?? '').isNotEmpty
        ? service.categoryImage!
        : (hasLocalAsset ? '' : fallbackUrl);

    return SizedBox(
      width: 92.w,
      height: 94.h,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12.r),
            child: CategoryImage(
              categoryName: resolvedCategoryKey,
              imageUrl: networkUrl,
              width: 92.w,
              height: 82.h,
              fit: BoxFit.cover,
              isDarkMode: isDarkMode,
            ),
          ),
          Positioned(
            bottom: 0,
            child: GestureDetector(
              onTap: () => onToggleService(service),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: isSelected ? HomeDesignTokens.textPrimary : Colors.white,
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(
                    color: isSelected
                        ? HomeDesignTokens.textPrimary
                        : HomeDesignTokens.accentBlueBorder,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected) ...[
                      Icon(Icons.check_rounded,
                          size: 13.w, color: Colors.white),
                      SizedBox(width: 3.w),
                      Text(
                        'ADDED',
                        style: GoogleFonts.inter(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ] else ...[
                      Text(
                        'ADD +',
                        style: GoogleFonts.inter(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          color: HomeDesignTokens.accentBlue,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// male | female | unisex — unisex shows both icons (same as salon header).
String resolveServiceGender(ServiceEntity service, String salonGender) {
  final raw = service.serviceFor?.toLowerCase().trim();
  if (raw != null && raw.isNotEmpty) {
    if (raw.contains('unisex') || raw == 'both' || raw == 'all') {
      return 'unisex';
    }
    if (raw.contains('female') || raw == 'women' || raw == 'f') {
      return 'female';
    }
    // "male" must not match inside "female"
    if ((raw.contains('male') && !raw.contains('female')) ||
        raw == 'men' ||
        raw == 'm') {
      return 'male';
    }
  }

  final name = service.name.toLowerCase();
  if (RegExp(r'\bfemale\b').hasMatch(name) || name.contains(' women')) {
    return 'female';
  }
  if (RegExp(r'\bmale\b').hasMatch(name) && !name.contains('female')) {
    return 'male';
  }

  final salon = salonGender.toLowerCase();
  if (salon.contains('unisex')) return 'unisex';
  if (salon.contains('women') || salon.contains('female')) {
    return 'female';
  }
  if ((salon.contains('men') || salon.contains('male')) &&
      !salon.contains('women') &&
      !salon.contains('female')) {
    return 'male';
  }
  return 'unisex';
}
