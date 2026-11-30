import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_icons.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/constants/salon_detail_design_tokens.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/cubit/salon_details_page_cubit.dart';
import 'package:tressy/features/salon_details/presentation/widgets/gloup_flash_card.dart';
import 'package:tressy/features/salon_details/presentation/widgets/services_filter_sheet.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/extensions/string_extensions.dart';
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
  });

  @override
  State<SalonServicesSection> createState() => _SalonServicesSectionState();
}

class _SalonServicesSectionState extends State<SalonServicesSection> {
  ServiceFilterState _filterState = ServiceFilterState.empty;
  String _selectedGender = 'all'; // 'all' | 'male' | 'female'
  String _serviceSearchQuery = '';
  final TextEditingController _serviceSearchController = TextEditingController();
  late final DateTime _flashEndTime;

  @override
  void initState() {
    super.initState();
    _flashEndTime = DateTime.now().add(const Duration(hours: 2, minutes: 14));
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

  int _parseDurationMinutes(String raw) {
    final lower = raw.toLowerCase();
    final numMatch = RegExp(r'\d+').firstMatch(lower);
    final val = int.tryParse(numMatch?.group(0) ?? '') ?? 30;
    if (lower.contains('hr') || lower.contains('hour')) return val * 60;
    return val;
  }

  List<ServiceEntity> _applyFilters(
    List<ServiceEntity> source,
    ServiceFilterState f,
    String genderFilter,
    String currentCategory,
  ) {
    var list = source.where((s) {
      if (_serviceSearchQuery.isNotEmpty) {
        final q = _serviceSearchQuery.toLowerCase();
        if (!s.name.toLowerCase().contains(q) &&
            !s.category.toLowerCase().contains(q)) {
          return false;
        }
      }
      if (genderFilter != 'all') {
        final g = _resolveServiceGender(s, salonDetail.gender);
        if (g != 'unisex' && g != genderFilter) return false;
      }
      if (f.category != null && s.category != f.category) return false;
      if (f.category == null &&
          currentCategory != 'Featured' &&
          s.category != currentCategory) {
        return false;
      }
      if (f.maxPrice != null && s.price > f.maxPrice!) return false;
      if (f.maxDurationMinutes != null &&
          _parseDurationMinutes(s.duration) > f.maxDurationMinutes!) {
        return false;
      }
      if (f.withOffersOnly &&
          !(s.originalPrice != null && s.originalPrice! > s.price)) {
        return false;
      }
      if (f.popularOnly && !s.isPopular) return false;
      return true;
    }).toList();

    switch (f.sortBy) {
      case 'price_low':
        list.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'price_high':
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      case 'duration_short':
        list.sort((a, b) => _parseDurationMinutes(a.duration)
            .compareTo(_parseDurationMinutes(b.duration)));
        break;
      case 'popular':
        list.sort((a, b) => (b.isPopular ? 1 : 0).compareTo(a.isPopular ? 1 : 0));
        break;
      case 'biggest_discount':
        list.sort((a, b) {
          final discA = (a.originalPrice != null && a.originalPrice! > a.price)
              ? (a.originalPrice! - a.price) / a.originalPrice!
              : 0.0;
          final discB = (b.originalPrice != null && b.originalPrice! > b.price)
              ? (b.originalPrice! - b.price) / b.originalPrice!
              : 0.0;
          return discB.compareTo(discA);
        });
        break;
      default:
        if (currentCategory == 'Featured') {
          final popular = list.where((s) => s.isPopular).toList();
          final others = list.where((s) => !s.isPopular).toList();
          list = [...popular, ...others];
        }
    }
    return list;
  }

  ServiceEntity? _pickFlashService() {
    final discounted = salonDetail.services
        .where((s) => s.originalPrice != null && s.originalPrice! > s.price)
        .toList();
    if (discounted.isEmpty) return null;
    discounted.sort((a, b) {
      final discA = ((a.originalPrice! - a.price) / a.originalPrice!);
      final discB = ((b.originalPrice! - b.price) / b.originalPrice!);
      return discB.compareTo(discA);
    });
    return discounted.first;
  }

  Widget _buildServicesSection(
      BuildContext context, bool isDarkMode, SalonDetailEntity salonDetail) {
    if (salonDetail.services.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(AppSizes.paddingXL),
          child: Column(
            children: [
              Icon(
                Icons.content_cut,
                size: 48,
                color: isDarkMode
                    ? AppColors.textSecondaryDark.withValues(alpha: 0.5)
                    : AppColors.textSecondary.withValues(alpha: 0.5),
              ),
              SizedBox(height: AppSizes.spaceM),
              Text(
                'No services available',
                style: context.textTheme.bodyMedium?.copyWith(
                  color: isDarkMode
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final serviceCategories =
        SalonDetailsPageCubit.getUniqueCategories(salonDetail.services);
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

    final flashService = _pickFlashService();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildOffersForYouStrip(),
        if (flashService != null)
          GloUpFlashCard(
            salonDetail: salonDetail,
            flashService: flashService,
            flashEndTime: _flashEndTime,
            isAdded: selectedServices.containsKey(flashService.id),
            onBookFlash: onToggleService,
          ),
        _buildGenderToggleBar(maleCount, femaleCount),
        SizedBox(height: 10.h),
        _buildServiceSearchField(),
        SizedBox(height: 10.h),
        _buildFilterChipBar(serviceCategories, currentCategory),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: categoriesWithAll.length,
            itemBuilder: (context, index) {
              final category = categoriesWithAll[index];
              final isActive = activeServiceCategoryIndex == index;

              return GestureDetector(
                onTap: () => onServiceCategoryChanged(index),
                child: Container(
                  margin: EdgeInsets.only(right: AppSizes.paddingS),
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSizes.paddingM,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? (isDarkMode
                            ? AppColors.primaryDark
                            : SalonDetailDesignTokens.textPrimary)
                        : (isDarkMode
                            ? AppColors.textSecondary.withValues(alpha: 0.15)
                            : SalonDetailDesignTokens.chipCategoryBg),
                    borderRadius: BorderRadius.circular(99),
                    border: isActive
                        ? null
                        : Border.all(
                            color: isDarkMode
                                ? AppColors.borderDark
                                : SalonDetailDesignTokens.serviceCardBorder,
                            width: 1,
                          ),
                  ),
                  child: Center(
                    child: Text(
                      category,
                      style: GoogleFonts.inter(
                        color: isActive
                            ? (isDarkMode ? AppColors.black : Colors.white)
                            : (isDarkMode
                                ? AppColors.textSecondaryDark
                                : SalonDetailDesignTokens.chipCategoryText),
                        fontSize: 12,
                        fontWeight:
                            isActive ? FontWeight.w600 : FontWeight.w500,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        if (_selectedGender != 'all' && genderServices.isEmpty)
          _buildGenderEmptyState(
            context,
            maleCount: maleCount,
            femaleCount: femaleCount,
          )
        else if (filteredServices.isEmpty && !_filterState.isEmpty)
          _buildNoMatchFilterState(context, currentCategory)
        else
          Column(
            children: filteredServices
                .map((service) => _buildServiceCardWithCallback(
                      service: service,
                      isDarkMode: isDarkMode,
                      salonGender: salonDetail.gender,
                    ))
                .toList(),
          ),
      ],
    );
  }

  Widget _buildOffersForYouStrip() {
    final discountedCount = salonDetail.services
        .where((s) => s.originalPrice != null && s.originalPrice! > s.price)
        .length;
    final offers = [
      (
        true,
        Icons.percent_rounded,
        discountedCount > 0 ? 'Save on $discountedCount services' : '50% off up to ₹100',
        'Use GLOWNEW · first booking',
      ),
      (
        false,
        Icons.account_balance_wallet_outlined,
        '₹50 cashback',
        'Pay via GloUp Wallet or UPI',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Offers for you',
              style: GoogleFonts.inter(
                fontSize: 15.sp,
                fontWeight: FontWeight.w700,
                color: isDarkMode ? Colors.white : HomeDesignTokens.textPrimary,
              ),
            ),
            Text(
              '${offers.length} offers',
              style: GoogleFonts.inter(
                fontSize: 12.sp,
                color: HomeDesignTokens.textSecondary,
              ),
            ),
          ],
        ),
        SizedBox(height: 10.h),
        SizedBox(
          height: 66.h,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: offers.length,
            separatorBuilder: (_, __) => SizedBox(width: 10.w),
            itemBuilder: (_, index) {
              final (highlighted, icon, title, subtitle) = offers[index];
              return Container(
                width: 230.w,
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: highlighted
                      ? const Color(0xFFEFF6FF)
                      : (isDarkMode ? AppColors.surfaceDark : Colors.white),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: highlighted
                        ? const Color(0xFF93C5FD)
                        : (isDarkMode
                            ? AppColors.borderDark
                            : HomeDesignTokens.border),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34.w,
                      height: 34.w,
                      decoration: BoxDecoration(
                        color: highlighted
                            ? const Color(0xFFDBEAFE)
                            : HomeDesignTokens.pageBackground,
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Icon(
                        icon,
                        size: 18.w,
                        color: highlighted
                            ? const Color(0xFF2563EB)
                            : HomeDesignTokens.textSecondary,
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
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: isDarkMode
                                  ? Colors.white
                                  : HomeDesignTokens.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
              );
            },
          ),
        ),
        SizedBox(height: 14.h),
      ],
    );
  }

  Widget _buildGenderToggleBar(int maleCount, int femaleCount) {
    return Container(
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: HomeDesignTokens.pageBackground,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: HomeDesignTokens.border),
      ),
      child: Row(
        children: [
          _genderPill('All', 'all'),
          _genderPill('Male · $maleCount', 'male'),
          _genderPill('Female · $femaleCount', 'female'),
        ],
      ),
    );
  }

  Widget _genderPill(String label, String value) {
    final active = _selectedGender == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedGender = value),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 8.h),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? HomeDesignTokens.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(9.r),
            boxShadow: active ? HomeDesignTokens.cardShadow : null,
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12.sp,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active
                  ? HomeDesignTokens.textPrimary
                  : HomeDesignTokens.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildServiceSearchField() {
    return Container(
      height: 40.h,
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: TextField(
        controller: _serviceSearchController,
        onChanged: (v) => setState(() => _serviceSearchQuery = v.trim()),
        style: GoogleFonts.inter(
          fontSize: 13.sp,
          color: isDarkMode ? Colors.white : HomeDesignTokens.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: 'Search in ${salonDetail.name} services',
          hintStyle: GoogleFonts.inter(
            fontSize: 13.sp,
            color: HomeDesignTokens.textSecondary,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 18.w,
            color: HomeDesignTokens.textSecondary,
          ),
          suffixIcon: _serviceSearchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    size: 16.w,
                    color: HomeDesignTokens.textSecondary,
                  ),
                  onPressed: () {
                    _serviceSearchController.clear();
                    setState(() => _serviceSearchQuery = '');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 10.h),
        ),
      ),
    );
  }

  Widget _buildFilterChipBar(
    List<String> serviceCategories,
    String currentCategory,
  ) {
    final activeCount = _filterState.activeCount;
    return SizedBox(
      height: 34.h,
      child: ListView(
        scrollDirection: Axis.horizontal,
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
              padding: EdgeInsets.symmetric(horizontal: 12.w),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: activeCount > 0
                    ? HomeDesignTokens.accentBlueBg
                    : HomeDesignTokens.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: activeCount > 0
                      ? HomeDesignTokens.accentBlueBorder
                      : HomeDesignTokens.border,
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
                  SizedBox(width: 6.w),
                  Text(
                    'Filters',
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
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
              padding: EdgeInsets.symmetric(horizontal: 11.w),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _filterState.sortBy != 'recommended'
                    ? HomeDesignTokens.accentBlueBg
                    : HomeDesignTokens.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: _filterState.sortBy != 'recommended'
                      ? HomeDesignTokens.accentBlueBorder
                      : HomeDesignTokens.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert_rounded,
                      size: 14.w,
                      color: _filterState.sortBy != 'recommended'
                          ? HomeDesignTokens.accentBlue
                          : HomeDesignTokens.textPrimary),
                  SizedBox(width: 4.w),
                  Text(
                    'Sort',
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: _filterState.sortBy != 'recommended'
                          ? HomeDesignTokens.accentBlue
                          : HomeDesignTokens.textPrimary,
                    ),
                  ),
                  SizedBox(width: 2.w),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      size: 15.w,
                      color: _filterState.sortBy != 'recommended'
                          ? HomeDesignTokens.accentBlue
                          : HomeDesignTokens.textSecondary),
                ],
              ),
            ),
          ),
          if (_filterState.category != null) ...[
            SizedBox(width: 8.w),
            _removableChip(
              _filterState.category!,
              () => setState(
                  () => _filterState = _filterState.copyWith(clearCategory: true)),
            ),
          ],
          if (_filterState.maxDurationMinutes != null) ...[
            SizedBox(width: 8.w),
            _removableChip(
              'Under ${_filterState.maxDurationMinutes} min',
              () => setState(() =>
                  _filterState = _filterState.copyWith(clearMaxDuration: true)),
            ),
          ],
          if (_filterState.maxPrice != null) ...[
            SizedBox(width: 8.w),
            _removableChip(
              'Under ₹${_filterState.maxPrice!.toInt()}',
              () => setState(() =>
                  _filterState = _filterState.copyWith(clearMaxPrice: true)),
            ),
          ],
          if (_filterState.withOffersOnly) ...[
            SizedBox(width: 8.w),
            _removableChip(
              'With offers',
              () => setState(() => _filterState =
                  _filterState.copyWith(withOffersOnly: false)),
            ),
          ],
        ],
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
                      flex: 2,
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
                  if (_filterState.withOffersOnly) 'with offers',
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
                  onPressed: () =>
                      setState(() => _selectedGender = otherGender),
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

  bool _isUnisexSalon(String salonGender) {
    return salonGender.toLowerCase().trim().contains('unisex');
  }

  /// male | female | unisex — unisex shows both icons (same as salon header).
  String _resolveServiceGender(ServiceEntity service, String salonGender) {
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

  String _formatDiscountLabel(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final cleaned = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return raw.trim();
    return '$cleaned% off';
  }

  Widget _buildServiceGenderIcons(String gender) {
    final icons = <Widget>[];
    if (gender == 'unisex' || gender == 'male') {
      icons.add(SvgPicture.asset(
        AppIcons.icMale,
        height: 18,
        fit: BoxFit.fitHeight,
      ));
    }
    if (gender == 'unisex' || gender == 'female') {
      if (icons.isNotEmpty) icons.add(const SizedBox(width: 4));
      icons.add(SvgPicture.asset(
        AppIcons.icFemale,
        height: 18,
        fit: BoxFit.fitHeight,
      ));
    }
    return Row(mainAxisSize: MainAxisSize.min, children: icons);
  }

  Widget _buildDiscountSeal() {
    return Container(
      width: 14,
      height: 14,
      decoration: const BoxDecoration(
        color: SalonDetailDesignTokens.priceGreen,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        '%',
        style: GoogleFonts.inter(
          color: Colors.white,
          fontSize: 8,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
    );
  }

  Widget _buildServiceCardWithCallback({
    required ServiceEntity service,
    required bool isDarkMode,
    required String salonGender,
  }) {
    final isSelected = selectedServices.containsKey(service.id);
    final gender = _resolveServiceGender(service, salonGender);
    final hasStrikePrice =
        service.originalPrice != null && service.originalPrice! > service.price;
    final showGreenPrice = hasStrikePrice || service.isPopular;

    final cardBg = isDarkMode
        ? AppColors.surfaceDark.withValues(alpha: 0.5)
        : (service.isPopular
            ? SalonDetailDesignTokens.serviceCardPopularBg
            : SalonDetailDesignTokens.serviceCardDefaultBg);

    final primaryText =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF171717);
    final secondaryText =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF737373);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? SalonDetailDesignTokens.accentBlue.withValues(alpha: 0.4)
              : (isDarkMode ? AppColors.borderDark : const Color(0xFFE6E6E6)),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (_isUnisexSalon(salonGender)) ...[
                      _buildServiceGenderIcons(gender),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        service.name,
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w400,
                          fontSize: 14,
                          height: 20 / 14,
                          color: primaryText,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (service.isPopular) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x1A0C8CE9),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'POPULAR',
                          style: GoogleFonts.inter(
                            color: const Color(0xFF0C8CE9),
                            fontSize: 9,
                            fontWeight: FontWeight.w400,
                            height: 14 / 9,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    SvgPicture.asset(
                      AppIcons.icClock,
                      width: 12,
                      height: 12,
                      colorFilter: ColorFilter.mode(
                        secondaryText,
                        BlendMode.srcIn,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      service.duration.formattedDuration,
                      style: GoogleFonts.inter(
                        color: secondaryText,
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        height: 16 / 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      '₹${service.price.toStringAsFixed(0)}',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        height: 20 / 14,
                        color: showGreenPrice
                            ? SalonDetailDesignTokens.priceGreen
                            : primaryText,
                      ),
                    ),
                    if (hasStrikePrice) ...[
                      const SizedBox(width: 4),
                      Text(
                        '₹${service.originalPrice!.toStringAsFixed(0)}',
                        style: GoogleFonts.inter(
                          color: const Color(0xFF727272),
                          fontSize: 10,
                          fontWeight: FontWeight.w400,
                          decoration: TextDecoration.lineThrough,
                          decorationColor: const Color(0xFF727272),
                          height: 20 / 10,
                        ),
                      ),
                    ],
                    if (service.discountPercentage != null &&
                        service.discountPercentage!.trim().isNotEmpty) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                        ),
                        height: 20,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: SalonDetailDesignTokens.discountBadgeBg,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildDiscountSeal(),
                            const SizedBox(width: 4),
                            Text(
                              _formatDiscountLabel(service.discountPercentage),
                              style: GoogleFonts.inter(
                                color: SalonDetailDesignTokens.priceGreen,
                                fontSize: 10,
                                fontWeight: FontWeight.w400,
                                height: 20 / 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _buildPhotoAddButton(service, isSelected),
        ],
      ),
    );
  }

  Widget _buildPhotoAddButton(ServiceEntity service, bool isSelected) {
    final thumbUrl =
        salonDetail.images.isNotEmpty ? salonDetail.images.first : '';

    return SizedBox(
      width: 78.w,
      height: 82.h,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10.r),
            child: SalonNetworkImage(
              imageUrl: thumbUrl,
              width: 74.w,
              height: 66.h,
              showErrorLabel: false,
              logTag: 'SalonServiceThumb',
            ),
          ),
          Positioned(
            bottom: 0,
            child: GestureDetector(
              onTap: () => onToggleService(service),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF1F2937) : Colors.white,
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF1F2937)
                        : const Color(0xFF93C5FD),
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
                          color: const Color(0xFF2563EB),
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
