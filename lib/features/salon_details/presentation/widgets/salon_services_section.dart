import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_icons.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/cubit/salon_details_page_cubit.dart';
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
        _buildGenderToggleBar(maleCount, femaleCount),
        SizedBox(height: 10.h),
        _buildServiceSearchField(),
        SizedBox(height: 10.h),
        _buildFilterChipBar(serviceCategories, currentCategory),
        Divider(
          height: 20.h,
          thickness: 1,
          color: isDarkMode ? AppColors.borderDark : const Color(0xFFF1F5F9),
        ),
        SizedBox(
          height: 34.h,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: categoriesWithAll.length,
            itemBuilder: (context, index) {
              final category = categoriesWithAll[index];
              final isActive = activeServiceCategoryIndex == index;
              final count = category == 'Featured'
                  ? salonDetail.services.length
                  : salonDetail.services
                      .where((s) => s.category == category)
                      .length;
              final label =
                  category == 'Featured' ? 'Popular · $count' : '$category · $count';

              return GestureDetector(
                onTap: () => onServiceCategoryChanged(index),
                child: Container(
                  margin: EdgeInsets.only(right: 8.w),
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  decoration: BoxDecoration(
                    color: isActive
                        ? const Color(0xFFEFF6FF)
                        : (isDarkMode ? AppColors.surfaceDark : Colors.white),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(
                      color: isActive
                          ? const Color(0xFF93C5FD)
                          : (isDarkMode
                              ? AppColors.borderDark
                              : const Color(0xFFE5E7EB)),
                      width: 1,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      label,
                      style: GoogleFonts.inter(
                        color: isActive
                            ? const Color(0xFF2563EB)
                            : (isDarkMode
                                ? AppColors.textSecondaryDark
                                : const Color(0xFF111827)),
                        fontSize: 12.sp,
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
          Container(
            decoration: BoxDecoration(
              color: isDarkMode ? AppColors.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(
                color: isDarkMode
                    ? AppColors.borderDark
                    : const Color(0xFFE5E7EB),
              ),
              boxShadow: isDarkMode ? null : HomeDesignTokens.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 6.h),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                : const Color(0xFF111827),
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        '${filteredServices.length} ${filteredServices.length == 1 ? 'service' : 'services'}',
                        style: GoogleFonts.inter(
                          fontSize: 12.sp,
                          color: HomeDesignTokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                for (var i = 0; i < filteredServices.length; i++) ...[
                  _buildServiceCardWithCallback(
                    service: filteredServices[i],
                    isDarkMode: isDarkMode,
                    salonGender: salonDetail.gender,
                  ),
                  if (i < filteredServices.length - 1)
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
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
            ),
          ),
      ],
    );
  }

  Widget _buildGenderToggleBar(int maleCount, int femaleCount) {
    return Container(
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : const Color(0xFFE5E7EB),
        borderRadius: BorderRadius.circular(10.r),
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
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(
          () => _selectedGender = _selectedGender == value ? 'all' : value,
        ),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 8.h),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active
                ? (isDarkMode ? AppColors.backgroundDark : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8.r),
            boxShadow: active ? HomeDesignTokens.cardShadow : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15.w,
                color: active
                    ? const Color(0xFF2563EB)
                    : HomeDesignTokens.textSecondary,
              ),
              SizedBox(width: 4.w),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12.sp,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active
                      ? (isDarkMode ? Colors.white : HomeDesignTokens.textPrimary)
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
      child: SingleChildScrollView(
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
              padding: EdgeInsets.symmetric(horizontal: 11.w),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: activeCount > 0
                    ? const Color(0xFFEFF6FF)
                    : HomeDesignTokens.surface,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(
                  color: activeCount > 0
                      ? const Color(0xFF93C5FD)
                      : const Color(0xFFE5E7EB),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tune_rounded,
                      size: 14.w,
                      color: activeCount > 0
                          ? const Color(0xFF2563EB)
                          : HomeDesignTokens.textPrimary),
                  SizedBox(width: 5.w),
                  Text(
                    'Filters',
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: activeCount > 0
                          ? const Color(0xFF2563EB)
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
                        color: Color(0xFF2563EB),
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
                    ? const Color(0xFFEFF6FF)
                    : HomeDesignTokens.surface,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(
                  color: _filterState.sortBy != 'recommended'
                      ? const Color(0xFF93C5FD)
                      : const Color(0xFFE5E7EB),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert_rounded,
                      size: 14.w,
                      color: _filterState.sortBy != 'recommended'
                          ? const Color(0xFF2563EB)
                          : HomeDesignTokens.textPrimary),
                  SizedBox(width: 4.w),
                  Text(
                    'Sort',
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: _filterState.sortBy != 'recommended'
                          ? const Color(0xFF2563EB)
                          : HomeDesignTokens.textPrimary,
                    ),
                  ),
                  SizedBox(width: 2.w),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      size: 15.w,
                      color: _filterState.sortBy != 'recommended'
                          ? const Color(0xFF2563EB)
                          : HomeDesignTokens.textSecondary),
                ],
              ),
            ),
          ),
          SizedBox(width: 8.w),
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
              () => setState(() => _filterState =
                  _filterState.copyWith(clearMaxDuration: true)),
            ),
          ],
          if (_filterState.maxPrice != null &&
              _filterState.maxPrice != 49 &&
              _filterState.maxPrice != 99) ...[
            SizedBox(width: 8.w),
            _removableChip(
              'Under ₹${_filterState.maxPrice!.toInt()}',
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
        ? (isDarkMode ? const Color(0xFF1E3A5F) : const Color(0xFFEFF6FF))
        : (isDarkMode ? AppColors.surfaceDark : HomeDesignTokens.surface);
    final borderColor = active
        ? (isDarkMode ? const Color(0xFF60A5FA) : const Color(0xFF93C5FD))
        : (isDarkMode ? AppColors.borderDark : const Color(0xFFE5E7EB));
    final textColor = active
        ? (isDarkMode ? const Color(0xFF93C5FD) : const Color(0xFF2563EB))
        : (isDarkMode ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 11.w),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12.sp,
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

  Widget _buildServiceCardWithCallback({
    required ServiceEntity service,
    required bool isDarkMode,
    required String salonGender,
  }) {
    final isSelected = selectedServices.containsKey(service.id);
    final gender = _resolveServiceGender(service, salonGender);
    final hasStrikePrice =
        service.originalPrice != null && service.originalPrice! > service.price;

    final primaryText =
        isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final secondaryText =
        isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
    final discountLabel = _formatDiscountLabel(service.discountPercentage);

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
                if (service.isPopular) ...[
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8.w,
                      vertical: 3.h,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: Text(
                      'Most booked',
                      style: GoogleFonts.inter(
                        color: const Color(0xFF2563EB),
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
                    if (_isUnisexSalon(salonGender)) ...[
                      _buildServiceGenderIcons(gender),
                      SizedBox(width: 6.w),
                    ],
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
                      '₹${service.price.toStringAsFixed(0)}',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.sp,
                        color: primaryText,
                      ),
                    ),
                    if (hasStrikePrice) ...[
                      SizedBox(width: 6.w),
                      Text(
                        '₹${service.originalPrice!.toStringAsFixed(0)}',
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
                    Text(
                      service.duration.formattedDuration,
                      style: GoogleFonts.inter(
                        color: secondaryText,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w400,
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

  Widget _buildPhotoAddButton(ServiceEntity service, bool isSelected) {
    final thumbUrl =
        salonDetail.images.isNotEmpty ? salonDetail.images.first : '';

    return SizedBox(
      width: 92.w,
      height: 94.h,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12.r),
            child: SalonNetworkImage(
              imageUrl: thumbUrl,
              width: 92.w,
              height: 82.h,
              showErrorLabel: false,
              logTag: 'SalonServiceThumb',
            ),
          ),
          Positioned(
            bottom: 0,
            child: GestureDetector(
              onTap: () => onToggleService(service),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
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
