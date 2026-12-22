import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/category/domain/entities/category_entity.dart';
import 'package:tressy/features/home/domain/entities/filter_state.dart';

enum FilterPane { sort, gender, rating, distance, price, offers, services, openNow }

/// A selectable service category in the Services pane.
typedef FilterServiceOption = ({String id, String label});

/// Filters and sorting bottom sheet (Figma 6-2):
/// 640px sheet with 24px top radius, 60px header, 128px left rail (`#F6F7F8`),
/// 18px-padded right pane with 50px option rows + 34px QUICK PICKS chips,
/// and an 86px footer with 120px Clear all + expanded Show CTA (`52px`, `14r`).
class FiltersSheet extends StatefulWidget {
  final FilterState initial;

  /// Number of salons matching a draft filter; null while unknown or on error.
  final Future<int?> Function(FilterState draft) countFor;

  /// Service categories offered in the Services pane; the pane is hidden when empty.
  final List<FilterServiceOption> serviceOptions;

  @visibleForTesting
  final Duration debounce;

  const FiltersSheet({
    super.key,
    required this.initial,
    required this.countFor,
    this.serviceOptions = const [],
    this.debounce = const Duration(milliseconds: 350),
  });

  static const sortOptions = <SalonSort, String>{
    // Relevance is already ordered nearest-first, so the page says "Nearest";
    // it is shown as this option instead of a separate "Relevance" one.
    SalonSort.distance: 'Distance: nearest first',
    SalonSort.rating: 'Rating: high to low',
    SalonSort.priceLowToHigh: 'Price: low to high',
    SalonSort.priceHighToLow: 'Price: high to low',
    SalonSort.earliestSlot: 'Earliest available slot',
  };

  /// Services pane options from the top-categories list (the real "All" tile is skipped).
  static List<FilterServiceOption> optionsFromCategories(
    List<CategoryEntity> categories,
  ) =>
      [
        for (final c in categories)
          if (c.id.isNotEmpty && c.id != 'all') (id: c.id, label: c.label),
      ];

  static const ratingOptions = <double>[3.0, 3.5, 4.0, 4.5];
  static const distanceOptions = <double>[1, 2, 5, 10];

  /// (label, min, max) in rupees; null bound = open ended.
  static const priceOptions = <(String, int?, int?)>[
    ('Under ₹300', null, 300),
    ('₹300 – ₹600', 300, 600),
    ('₹600 – ₹1000', 600, 1000),
    ('Above ₹1000', 1000, null),
  ];

  static const paneLabels = <FilterPane, String>{
    FilterPane.sort: 'Sort by',
    FilterPane.gender: 'Gender',
    FilterPane.rating: 'Rating',
    FilterPane.distance: 'Distance',
    FilterPane.price: 'Price',
    FilterPane.offers: 'Offers',
    FilterPane.services: 'Services',
    FilterPane.openNow: 'Open now',
  };

  /// Whether a pane has a non-default selection (drives the rail dot).
  /// Sort is not a filter, so it never shows a dot.
  static bool paneHasSelection(FilterPane pane, FilterState f) {
    switch (pane) {
      case FilterPane.sort:
        return false;
      case FilterPane.gender:
        return f.gender != null;
      case FilterPane.rating:
        return f.minRating != null;
      case FilterPane.distance:
        return f.maxDistanceKm != null;
      case FilterPane.price:
        return f.minPrice != null || f.maxPrice != null;
      case FilterPane.offers:
        return f.hasOffers;
      case FilterPane.services:
        return f.serviceIds.isNotEmpty;
      case FilterPane.openNow:
        return f.openNow;
    }
  }

  static Future<FilterState?> show(
    BuildContext context, {
    required FilterState initial,
    required Future<int?> Function(FilterState draft) countFor,
    List<FilterServiceOption> serviceOptions = const [],
  }) {
    return showModalBottomSheet<FilterState>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: HomeDesignTokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(HomeDesignTokens.sheetTopRadius.r),
        ),
      ),
      builder: (_) => FiltersSheet(
        initial: initial,
        countFor: countFor,
        serviceOptions: serviceOptions,
      ),
    );
  }

  @override
  State<FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<FiltersSheet> {
  static const _railBg = Color(0xFFF6F7F8);
  static const _unselectedRadioBorder = Color(0xFFC4C9D0);

  late FilterState _draft = widget.initial;
  FilterPane _pane = FilterPane.sort;
  int? _count;
  bool _counting = true;
  Timer? _timer;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _refreshCount(immediate: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _update(FilterState next) {
    if (next == _draft) return;
    setState(() {
      _draft = next;
      _counting = true;
    });
    _refreshCount();
  }

  void _refreshCount({bool immediate = false}) {
    _timer?.cancel();
    final seq = ++_seq;
    Future<void> run() async {
      int? count;
      try {
        count = await widget.countFor(_draft);
      } catch (_) {
        count = null;
      }
      // A newer edit superseded this request.
      if (!mounted || seq != _seq) return;
      setState(() {
        _count = count;
        _counting = false;
      });
    }

    if (immediate) {
      run();
    } else {
      _timer = Timer(widget.debounce, run);
    }
  }

  String get _showLabel {
    if (_counting && _count == null) return 'Show salons';
    final n = _count;
    if (n == null) return 'Show salons';
    return n == 1 ? 'Show 1 salon' : 'Show $n salons';
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final height = math.min(640.h, screenHeight * 0.92);

    return SafeArea(
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            _header(context),
            const Divider(
                height: 1, thickness: 1, color: HomeDesignTokens.border),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _rail(),
                  const VerticalDivider(
                      width: 1, thickness: 1, color: HomeDesignTokens.border),
                  Expanded(child: _paneBody()),
                ],
              ),
            ),
            const Divider(
                height: 1, thickness: 1, color: HomeDesignTokens.border),
            _footer(context),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      height: 60.h,
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      alignment: Alignment.center,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              'Filters and sorting',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 18.sp,
                height: 24 / 18,
                letterSpacing: -0.2,
                fontWeight: FontWeight.w700,
                color: HomeDesignTokens.textPrimary,
              ),
            ),
          ),
          IconButton(
            key: const Key('filters_close'),
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(width: 28.w, height: 28.w),
            icon: Icon(
              Icons.close_rounded,
              size: 22.w,
              color: HomeDesignTokens.textPrimary,
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  /// Panes shown in the rail (Services only when the caller supplied options).
  List<FilterPane> get _panes => [
        for (final p in FilterPane.values)
          if (p != FilterPane.services || widget.serviceOptions.isNotEmpty) p,
      ];

  Widget _rail() {
    return Container(
      width: 128.w,
      color: _railBg,
      child: ListView(
        children: [
          for (final pane in _panes)
            InkWell(
              key: Key('rail_${pane.name}'),
              onTap: () => setState(() => _pane = pane),
              child: Container(
                height: 56.h,
                decoration: BoxDecoration(
                  color: pane == _pane
                      ? HomeDesignTokens.surface
                      : Colors.transparent,
                  border: Border(
                    left: BorderSide(
                      color: pane == _pane
                          ? HomeDesignTokens.textPrimary
                          : Colors.transparent,
                      width: 3.w,
                    ),
                  ),
                ),
                padding: EdgeInsets.only(
                  left: pane == _pane ? 16.w : 19.w,
                  right: 8.w,
                ),
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        FiltersSheet.paneLabels[pane]!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 14.sp,
                          height: 20 / 14,
                          fontWeight:
                              pane == _pane ? FontWeight.w700 : FontWeight.w400,
                          color: pane == _pane
                              ? HomeDesignTokens.textPrimary
                              : HomeDesignTokens.textSecondary,
                        ),
                      ),
                    ),
                    if (FiltersSheet.paneHasSelection(pane, _draft)) ...[
                      SizedBox(width: 6.w),
                      Container(
                        key: Key('dot_${pane.name}'),
                        width: 6.w,
                        height: 6.w,
                        decoration: const BoxDecoration(
                          color: HomeDesignTokens.accentBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _paneBody() {
    final List<Widget> options;
    switch (_pane) {
      case FilterPane.sort:
        options = [
          for (final e in FiltersSheet.sortOptions.entries)
            _Option(
              key: Key('sort_${e.key.name}'),
              label: e.value,
              selected: (_draft.sort == SalonSort.relevance
                      ? SalonSort.distance
                      : _draft.sort) ==
                  e.key,
              radioBorderColor: _unselectedRadioBorder,
              onTap: () => _update(_draft.copyWith(sort: e.key)),
            ),
        ];
      case FilterPane.gender:
        options = [
          _Option(
            key: const Key('gender_any'),
            label: 'Any',
            selected: _draft.gender == null,
            radioBorderColor: _unselectedRadioBorder,
            onTap: () => _update(_draft.copyWith(clearGender: true)),
          ),
          for (final g in GenderFilter.values)
            _Option(
              key: Key('gender_${g.name}'),
              label: g.name[0].toUpperCase() + g.name.substring(1),
              selected: _draft.gender == g,
              radioBorderColor: _unselectedRadioBorder,
              onTap: () => _update(_draft.copyWith(gender: g)),
            ),
        ];
      case FilterPane.rating:
        options = [
          _Option(
            key: const Key('rating_any'),
            label: 'Any',
            selected: _draft.minRating == null,
            radioBorderColor: _unselectedRadioBorder,
            onTap: () => _update(_draft.copyWith(clearMinRating: true)),
          ),
          for (final r in FiltersSheet.ratingOptions)
            _Option(
              key: Key('rating_$r'),
              label: '${r.toStringAsFixed(1)}+',
              selected: _draft.minRating == r,
              radioBorderColor: _unselectedRadioBorder,
              onTap: () => _update(_draft.copyWith(minRating: r)),
            ),
        ];
      case FilterPane.distance:
        options = [
          _Option(
            key: const Key('distance_any'),
            label: 'Any distance',
            selected: _draft.maxDistanceKm == null,
            radioBorderColor: _unselectedRadioBorder,
            onTap: () => _update(_draft.copyWith(clearMaxDistance: true)),
          ),
          for (final d in FiltersSheet.distanceOptions)
            _Option(
              key: Key('distance_${d.toInt()}'),
              label: 'Within ${d.toInt()} km',
              selected: _draft.maxDistanceKm == d,
              radioBorderColor: _unselectedRadioBorder,
              onTap: () => _update(_draft.copyWith(maxDistanceKm: d)),
            ),
        ];
      case FilterPane.price:
        options = [
          _Option(
            key: const Key('price_any'),
            label: 'Any price',
            selected: _draft.minPrice == null && _draft.maxPrice == null,
            radioBorderColor: _unselectedRadioBorder,
            onTap: () => _update(_draft.copyWith(clearPrice: true)),
          ),
          for (var i = 0; i < FiltersSheet.priceOptions.length; i++)
            _Option(
              key: Key('price_$i'),
              label: FiltersSheet.priceOptions[i].$1,
              selected: _draft.minPrice == FiltersSheet.priceOptions[i].$2 &&
                  _draft.maxPrice == FiltersSheet.priceOptions[i].$3,
              radioBorderColor: _unselectedRadioBorder,
              onTap: () => _update(_draft.withPriceRange(
                FiltersSheet.priceOptions[i].$2,
                FiltersSheet.priceOptions[i].$3,
              )),
            ),
        ];
      case FilterPane.offers:
        options = [
          SwitchListTile(
            key: const Key('offers_switch'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Only salons with offers',
              style: GoogleFonts.inter(
                fontSize: 14.sp,
                height: 20 / 14,
                fontWeight: FontWeight.w500,
                color: HomeDesignTokens.textPrimary,
              ),
            ),
            value: _draft.hasOffers,
            activeTrackColor: HomeDesignTokens.textPrimary,
            onChanged: (v) => _update(_draft.copyWith(hasOffers: v)),
          ),
        ];
      case FilterPane.services:
        options = [
          for (final o in widget.serviceOptions)
            CheckboxListTile(
              key: Key('service_${o.id}'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.trailing,
              activeColor: HomeDesignTokens.textPrimary,
              title: Text(
                o.label,
                style: GoogleFonts.inter(
                  fontSize: 14.sp,
                  height: 20 / 14,
                  fontWeight: FontWeight.w500,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
              value: _draft.serviceIds.contains(o.id),
              onChanged: (v) {
                final next = {..._draft.serviceIds};
                v == true ? next.add(o.id) : next.remove(o.id);
                _update(_draft.copyWith(serviceIds: next));
              },
            ),
        ];
      case FilterPane.openNow:
        options = [
          SwitchListTile(
            key: const Key('open_now_switch'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Only salons open right now',
              style: GoogleFonts.inter(
                fontSize: 14.sp,
                height: 20 / 14,
                fontWeight: FontWeight.w500,
                color: HomeDesignTokens.textPrimary,
              ),
            ),
            value: _draft.openNow,
            activeTrackColor: HomeDesignTokens.textPrimary,
            onChanged: (v) => _update(_draft.copyWith(openNow: v)),
          ),
        ];
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(18.w, 18.h, 18.w, 18.h),
      children: [
        Text(
          FiltersSheet.paneLabels[_pane]!.toUpperCase(),
          style: GoogleFonts.inter(
            fontSize: 11.sp,
            height: 13 / 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: HomeDesignTokens.textHint,
          ),
        ),
        SizedBox(height: 4.h),
        for (var i = 0; i < options.length; i++) ...[
          options[i],
          if (i < options.length - 1) SizedBox(height: 4.h),
        ],
        _quickPicksSection(),
      ],
    );
  }

  Widget _quickPicksSection() {
    final topRated = _draft.minRating == 4.0;
    final unisex = _draft.gender == GenderFilter.unisex;
    final under300 = _draft.minPrice == null && _draft.maxPrice == 300;

    return Padding(
      padding: EdgeInsets.only(top: 14.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'QUICK PICKS',
            style: GoogleFonts.inter(
              fontSize: 11.sp,
              height: 13 / 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: HomeDesignTokens.textHint,
            ),
          ),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              _QuickChip(
                key: const Key('quick_rating'),
                label: 'Rating 4.0+',
                selected: topRated,
                onTap: () => _update(topRated
                    ? _draft.copyWith(clearMinRating: true)
                    : _draft.copyWith(minRating: 4.0)),
              ),
              _QuickChip(
                key: const Key('quick_unisex'),
                label: 'Unisex',
                selected: unisex,
                onTap: () => _update(unisex
                    ? _draft.copyWith(clearGender: true)
                    : _draft.copyWith(gender: GenderFilter.unisex)),
              ),
              _QuickChip(
                key: const Key('quick_open_now'),
                label: 'Open now',
                selected: _draft.openNow,
                onTap: () => _update(_draft.copyWith(openNow: !_draft.openNow)),
              ),
              _QuickChip(
                key: const Key('quick_under_300'),
                label: 'Under ₹300',
                selected: under300,
                onTap: () =>
                    _update(_draft.withPriceRange(null, under300 ? null : 300)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context) {
    return Container(
      height: 86.h,
      padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
      alignment: Alignment.center,
      child: Row(
        children: [
          SizedBox(
            width: 120.w,
            height: 52.h,
            child: OutlinedButton(
              key: const Key('filters_clear'),
              onPressed: _draft.isEmpty ? null : () => _update(FilterState.empty),
              style: OutlinedButton.styleFrom(
                backgroundColor: HomeDesignTokens.surface,
                foregroundColor: HomeDesignTokens.textPrimary,
                side: const BorderSide(color: HomeDesignTokens.border),
                padding: EdgeInsets.symmetric(horizontal: 10.w),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Clear all',
                  style: GoogleFonts.inter(
                    fontSize: 16.sp,
                    height: 19 / 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: SizedBox(
              height: 52.h,
              child: ElevatedButton(
                key: const Key('filters_apply'),
                onPressed: (_count == 0 && !_counting)
                    ? null
                    : () => Navigator.of(context).pop(_draft),
                style: ElevatedButton.styleFrom(
                  backgroundColor: HomeDesignTokens.textPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _showLabel,
                    key: const Key('filters_show_label'),
                    style: GoogleFonts.inter(
                      fontSize: 16.sp,
                      height: 19 / 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  final String label;
  final bool selected;
  final Color radioBorderColor;
  final VoidCallback onTap;

  const _Option({
    super.key,
    required this.label,
    required this.selected,
    required this.radioBorderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8.r),
      child: SizedBox(
        height: 50.h,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 14.sp,
                  height: 20 / 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
            ),
            SizedBox(width: 10.w),
            Container(
              width: 20.w,
              height: 20.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: HomeDesignTokens.surface,
                border: Border.all(
                  color: selected
                      ? HomeDesignTokens.textPrimary
                      : radioBorderColor,
                  width: selected ? 6.w : 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _QuickChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg =
        selected ? HomeDesignTokens.accentBlue : HomeDesignTokens.textPrimary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 34.h,
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        decoration: BoxDecoration(
          color: selected
              ? HomeDesignTokens.accentBlueBg
              : HomeDesignTokens.surface,
          borderRadius: BorderRadius.circular(HomeDesignTokens.chipRadius.r),
          border: Border.all(
            color: selected
                ? HomeDesignTokens.accentBlueBorder
                : HomeDesignTokens.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 13.sp,
                  height: 16 / 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
