import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';

/// Filter & sort state for services inside Salon Details & GloUp Flash (101-2).
class ServiceFilterState {
  final String sortBy; // recommended | price_low | price_high | duration_short | popular | biggest_discount
  final String? category;
  final double? maxPrice;
  final int? maxDurationMinutes;
  final bool withOffersOnly;
  final bool popularOnly;

  const ServiceFilterState({
    this.sortBy = 'popular',
    this.category,
    this.maxPrice,
    this.maxDurationMinutes,
    this.withOffersOnly = false,
    this.popularOnly = false,
  });

  static const empty = ServiceFilterState();

  int get activeCount {
    var count = 0;
    if (sortBy != 'popular') count++;
    if (category != null) count++;
    if (maxPrice != null) count++;
    if (maxDurationMinutes != null) count++;
    if (withOffersOnly) count++;
    if (popularOnly) count++;
    return count;
  }

  bool get isEmpty => activeCount == 0;

  static int parseDurationMinutes(String raw) {
    final lower = raw.toLowerCase();
    final numMatch = RegExp(r'\d+').firstMatch(lower);
    final val = int.tryParse(numMatch?.group(0) ?? '') ?? 30;
    if (lower.contains('hr') || lower.contains('hour')) return val * 60;
    return val;
  }

  static int discountPercent(ServiceEntity service) {
    if (service.originalPrice != null && service.originalPrice! > service.price) {
      return (((service.originalPrice! - service.price) /
                  service.originalPrice!) *
              100)
          .round();
    }
    final rawPct = service.discountPercentage;
    if (rawPct == null || rawPct.isEmpty) return 0;
    final match = RegExp(r'\d+').firstMatch(rawPct);
    return int.tryParse(match?.group(0) ?? '') ?? 0;
  }

  static bool hasOffer(ServiceEntity service) {
    if (service.originalPrice != null && service.originalPrice! > service.price) {
      return true;
    }
    return discountPercent(service) > 0;
  }

  static String resolveServiceGender(ServiceEntity s, String salonGender) {
    final raw = (s.serviceFor ?? '').trim().toLowerCase();
    if (raw == 'male' || raw == 'men' || raw == 'm') return 'male';
    if (raw == 'female' || raw == 'women' || raw == 'f') return 'female';
    if (raw == 'unisex' || raw == 'all' || raw == 'both') return 'unisex';
    final sg = salonGender.toLowerCase();
    if (sg == 'men' || sg == 'male') return 'male';
    if (sg == 'women' || sg == 'female') return 'female';
    return 'unisex';
  }

  /// Applies service search, gender, category tab, and [ServiceFilterState].
  static List<ServiceEntity> apply(
    List<ServiceEntity> source, {
    required ServiceFilterState filter,
    required String salonGender,
    String genderFilter = 'all',
    String currentCategory = 'Featured',
    String searchQuery = '',
  }) {
    final q = searchQuery.trim().toLowerCase();
    var list = source.where((s) {
      if (q.isNotEmpty) {
        if (!s.name.toLowerCase().contains(q) &&
            !s.category.toLowerCase().contains(q)) {
          return false;
        }
      }
      if (genderFilter != 'all') {
        final g = resolveServiceGender(s, salonGender);
        if (g != 'unisex' && g != genderFilter) return false;
      }
      if (filter.category != null && s.category != filter.category) return false;
      if (filter.category == null &&
          currentCategory != 'Featured' &&
          s.category != currentCategory) {
        return false;
      }
      if (filter.maxPrice != null && s.price > filter.maxPrice!) return false;
      if (filter.maxDurationMinutes != null &&
          parseDurationMinutes(s.duration) > filter.maxDurationMinutes!) {
        return false;
      }
      if (filter.withOffersOnly && !hasOffer(s)) return false;
      if (filter.popularOnly && !s.isPopular) return false;
      return true;
    }).toList();

    switch (filter.sortBy) {
      case 'price_low':
        list.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'price_high':
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      case 'duration_short':
        list.sort((a, b) => parseDurationMinutes(a.duration)
            .compareTo(parseDurationMinutes(b.duration)));
        break;
      case 'popular':
        list.sort((a, b) => (b.isPopular ? 1 : 0).compareTo(a.isPopular ? 1 : 0));
        break;
      case 'biggest_discount':
        list.sort((a, b) => _compareDiscountDesc(a, b));
        break;
      default:
        if (filter.withOffersOnly) {
          list.sort((a, b) => _compareDiscountDesc(a, b));
        } else if (currentCategory == 'Featured') {
          final popular = list.where((s) => s.isPopular).toList();
          final others = list.where((s) => !s.isPopular).toList();
          list = [...popular, ...others];
        }
    }
    return list;
  }

  static int _compareDiscountDesc(ServiceEntity a, ServiceEntity b) {
    final pctCmp = discountPercent(b).compareTo(discountPercent(a));
    if (pctCmp != 0) return pctCmp;
    final saveA = (a.originalPrice != null && a.originalPrice! > a.price)
        ? a.originalPrice! - a.price
        : 0.0;
    final saveB = (b.originalPrice != null && b.originalPrice! > b.price)
        ? b.originalPrice! - b.price
        : 0.0;
    return saveB.compareTo(saveA);
  }

  ServiceFilterState copyWith({
    String? sortBy,
    String? category,
    bool clearCategory = false,
    double? maxPrice,
    bool clearMaxPrice = false,
    int? maxDurationMinutes,
    bool clearMaxDuration = false,
    bool? withOffersOnly,
    bool? popularOnly,
  }) {
    return ServiceFilterState(
      sortBy: sortBy ?? this.sortBy,
      category: clearCategory ? null : (category ?? this.category),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      maxDurationMinutes: clearMaxDuration
          ? null
          : (maxDurationMinutes ?? this.maxDurationMinutes),
      withOffersOnly: withOffersOnly ?? this.withOffersOnly,
      popularOnly: popularOnly ?? this.popularOnly,
    );
  }
}

enum _ServiceFilterPane {
  sortBy,
  category,
  price,
  duration,
  offers,
  popularity,
}

class ServicesFilterSheet extends StatefulWidget {
  final ServiceFilterState initial;
  final List<String> categories;
  final int Function(ServiceFilterState draft) countFor;

  const ServicesFilterSheet({
    super.key,
    required this.initial,
    required this.categories,
    required this.countFor,
  });

  static Future<ServiceFilterState?> show(
    BuildContext context, {
    required ServiceFilterState initial,
    required List<String> categories,
    required int Function(ServiceFilterState draft) countFor,
  }) {
    return showModalBottomSheet<ServiceFilterState>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ServicesFilterSheet(
        initial: initial,
        categories: categories,
        countFor: countFor,
      ),
    );
  }

  @override
  State<ServicesFilterSheet> createState() => _ServicesFilterSheetState();
}

class _ServicesFilterSheetState extends State<ServicesFilterSheet> {
  late ServiceFilterState _draft;
  _ServiceFilterPane _activePane = _ServiceFilterPane.sortBy;

  @override
  void initState() {
    super.initState();
    _draft = widget.initial;
  }

  bool _paneHasValue(_ServiceFilterPane pane) {
    switch (pane) {
      case _ServiceFilterPane.sortBy:
        return _draft.sortBy != 'popular';
      case _ServiceFilterPane.category:
        return _draft.category != null;
      case _ServiceFilterPane.price:
        return _draft.maxPrice != null;
      case _ServiceFilterPane.duration:
        return _draft.maxDurationMinutes != null;
      case _ServiceFilterPane.offers:
        return _draft.withOffersOnly;
      case _ServiceFilterPane.popularity:
        return _draft.popularOnly;
    }
  }

  @override
  Widget build(BuildContext context) {
    final matchingCount = widget.countFor(_draft);
    final panes = const [
      (_ServiceFilterPane.sortBy, 'Sort by'),
      (_ServiceFilterPane.category, 'Category'),
      (_ServiceFilterPane.price, 'Price'),
      (_ServiceFilterPane.duration, 'Duration'),
      (_ServiceFilterPane.offers, 'Offers'),
      (_ServiceFilterPane.popularity, 'Popularity'),
    ];

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: BoxDecoration(
        color: HomeDesignTokens.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      child: Column(
        children: [
          SizedBox(height: 8.h),
          Center(
            child: Container(
              width: 36.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: HomeDesignTokens.border,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 10.h, 12.w, 10.h),
            child: Row(
              children: [
                Text(
                  'Sort & filter',
                  style: GoogleFonts.inter(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w700,
                    color: HomeDesignTokens.textPrimary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 22.w,
                    color: HomeDesignTokens.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: HomeDesignTokens.border),
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 122.w,
                  color: HomeDesignTokens.pageBackground,
                  child: ListView(
                    children: [
                      for (final (pane, label) in panes)
                        InkWell(
                          onTap: () => setState(() => _activePane = pane),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 14.w, vertical: 16.h),
                            decoration: BoxDecoration(
                              color: _activePane == pane
                                  ? HomeDesignTokens.surface
                                  : Colors.transparent,
                              border: _activePane == pane
                                  ? Border(
                                      left: BorderSide(
                                        color: HomeDesignTokens.textPrimary,
                                        width: 3.w,
                                      ),
                                    )
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    label,
                                    style: GoogleFonts.inter(
                                      fontSize: 13.sp,
                                      fontWeight: _activePane == pane
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: _activePane == pane
                                          ? HomeDesignTokens.textPrimary
                                          : HomeDesignTokens.textSecondary,
                                    ),
                                  ),
                                ),
                                if (_paneHasValue(pane))
                                  Container(
                                    width: 6.w,
                                    height: 6.w,
                                    decoration: const BoxDecoration(
                                      color: HomeDesignTokens.accentBlue,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const VerticalDivider(width: 1, color: HomeDesignTokens.border),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.all(16.w),
                    children: [
                      ..._buildRightPane(),
                      SizedBox(height: 22.h),
                      Text(
                        'QUICK PICKS',
                        style: GoogleFonts.inter(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.7,
                          color: HomeDesignTokens.textHint,
                        ),
                      ),
                      SizedBox(height: 10.h),
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: [
                          _quickPickChip(
                            'Highly booked',
                            _draft.popularOnly,
                            () => setState(() => _draft = _draft.copyWith(
                                popularOnly: !_draft.popularOnly)),
                          ),
                          _quickPickChip(
                            'Top offers',
                            _draft.withOffersOnly,
                            () => setState(() => _draft = _draft.copyWith(
                                withOffersOnly: !_draft.withOffersOnly)),
                          ),
                          _quickPickChip(
                            'Under ₹49',
                            _draft.maxPrice == 49,
                            () => setState(() => _draft = _draft.copyWith(
                                  maxPrice: _draft.maxPrice == 49 ? null : 49,
                                  clearMaxPrice: _draft.maxPrice == 49,
                                )),
                          ),
                          _quickPickChip(
                            'Under ₹99',
                            _draft.maxPrice == 99,
                            () => setState(() => _draft = _draft.copyWith(
                                  maxPrice: _draft.maxPrice == 99 ? null : 99,
                                  clearMaxPrice: _draft.maxPrice == 99,
                                )),
                          ),
                          _quickPickChip(
                            'Under ₹500',
                            _draft.maxPrice == 500,
                            () => setState(() => _draft = _draft.copyWith(
                                  maxPrice: _draft.maxPrice == 500 ? null : 500,
                                  clearMaxPrice: _draft.maxPrice == 500,
                                )),
                          ),
                          _quickPickChip(
                            'Under 30 min',
                            _draft.maxDurationMinutes == 30,
                            () => setState(() => _draft = _draft.copyWith(
                                  maxDurationMinutes:
                                      _draft.maxDurationMinutes == 30 ? null : 30,
                                  clearMaxDuration:
                                      _draft.maxDurationMinutes == 30,
                                )),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: HomeDesignTokens.border),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20.w, 12.h, 16.w, 12.h),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () =>
                        setState(() => _draft = ServiceFilterState.empty),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Clear all',
                          style: GoogleFonts.inter(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                            color: HomeDesignTokens.textPrimary,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        if (_draft.activeCount > 0) ...[
                          SizedBox(height: 2.h),
                          Text(
                            '${_draft.activeCount} ${_draft.activeCount == 1 ? 'filter' : 'filters'} applied',
                            style: GoogleFonts.inter(
                              fontSize: 11.sp,
                              color: HomeDesignTokens.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Spacer(),
                  Flexible(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(_draft),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF262A30),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: EdgeInsets.symmetric(
                            horizontal: 20.w, vertical: 13.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Show $matchingCount ${matchingCount == 1 ? 'service' : 'services'}',
                          style: GoogleFonts.inter(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildRightPane() {
    switch (_activePane) {
      case _ServiceFilterPane.sortBy:
        const options = [
          ('popular', 'Popularity'),
          ('price_low', 'Price: low to high'),
          ('price_high', 'Price: high to low'),
          ('duration_short', 'Duration: shortest first'),
          ('biggest_discount', 'Biggest discount'),
          ('recommended', 'Rating: high to low'),
        ];
        return [
          _sectionHeader('SORT BY'),
          for (var i = 0; i < options.length; i++) ...[
            _radioRow(
              label: options[i].$2,
              selected: _draft.sortBy == options[i].$1,
              onTap: () =>
                  setState(() => _draft = _draft.copyWith(sortBy: options[i].$1)),
            ),
            if (i < options.length - 1)
              const Divider(height: 1, color: HomeDesignTokens.border),
          ],
        ];

      case _ServiceFilterPane.category:
        return [
          _sectionHeader('CATEGORY'),
          _radioRow(
            label: 'All categories',
            selected: _draft.category == null,
            onTap: () => setState(
                () => _draft = _draft.copyWith(clearCategory: true)),
          ),
          for (final cat in widget.categories)
            _radioRow(
              label: cat,
              selected: _draft.category == cat,
              onTap: () =>
                  setState(() => _draft = _draft.copyWith(category: cat)),
            ),
        ];

      case _ServiceFilterPane.price:
        const prices = [
          (null, 'Any price'),
          (49.0, 'Under ₹49'),
          (99.0, 'Under ₹99'),
          (300.0, 'Under ₹300'),
          (500.0, 'Under ₹500'),
          (1000.0, 'Under ₹1,000'),
          (2000.0, 'Under ₹2,000'),
        ];
        return [
          _sectionHeader('MAX PRICE'),
          for (final (val, label) in prices)
            _radioRow(
              label: label,
              selected: _draft.maxPrice == val,
              onTap: () => setState(() => _draft = _draft.copyWith(
                    maxPrice: val,
                    clearMaxPrice: val == null,
                  )),
            ),
        ];

      case _ServiceFilterPane.duration:
        const durations = [
          (null, 'Any duration'),
          (30, 'Under 30 min'),
          (45, 'Under 45 min'),
          (60, 'Under 60 min'),
        ];
        return [
          _sectionHeader('DURATION'),
          for (final (val, label) in durations)
            _radioRow(
              label: label,
              selected: _draft.maxDurationMinutes == val,
              onTap: () => setState(() => _draft = _draft.copyWith(
                    maxDurationMinutes: val,
                    clearMaxDuration: val == null,
                  )),
            ),
        ];

      case _ServiceFilterPane.offers:
        return [
          _sectionHeader('OFFERS'),
          _radioRow(
            label: 'All services',
            selected: !_draft.withOffersOnly,
            onTap: () => setState(
                () => _draft = _draft.copyWith(withOffersOnly: false)),
          ),
          _radioRow(
            label: 'Top offers / Flash deals only',
            selected: _draft.withOffersOnly,
            onTap: () =>
                setState(() => _draft = _draft.copyWith(withOffersOnly: true)),
          ),
        ];

      case _ServiceFilterPane.popularity:
        return [
          _sectionHeader('POPULARITY'),
          _radioRow(
            label: 'All services',
            selected: !_draft.popularOnly,
            onTap: () =>
                setState(() => _draft = _draft.copyWith(popularOnly: false)),
          ),
          _radioRow(
            label: 'Highly booked only',
            selected: _draft.popularOnly,
            onTap: () =>
                setState(() => _draft = _draft.copyWith(popularOnly: true)),
          ),
        ];
    }
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Text(
        title,
        style: GoogleFonts.inter(
          fontSize: 11.sp,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.7,
          color: HomeDesignTokens.textHint,
        ),
      ),
    );
  }

  Widget _radioRow({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 11.h),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 13.sp,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected
                      ? HomeDesignTokens.textPrimary
                      : HomeDesignTokens.textSecondary,
                ),
              ),
            ),
            SizedBox(width: 10.w),
            Container(
              width: 19.w,
              height: 19.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected
                    ? HomeDesignTokens.textPrimary
                    : Colors.transparent,
                border: Border.all(
                  color: selected
                      ? HomeDesignTokens.textPrimary
                      : HomeDesignTokens.border,
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Container(
                      width: 6.w,
                      height: 6.w,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickPickChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: active ? HomeDesignTokens.accentBlueBg : HomeDesignTokens.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? HomeDesignTokens.accentBlueBorder
                : HomeDesignTokens.border,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12.sp,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active
                ? HomeDesignTokens.accentBlue
                : HomeDesignTokens.textPrimary,
          ),
        ),
      ),
    );
  }
}
