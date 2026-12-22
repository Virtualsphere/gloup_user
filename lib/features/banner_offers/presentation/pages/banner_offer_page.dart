import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/features/banner_offers/domain/entities/banner_offer_entity.dart';
import 'package:tressy/features/banner_offers/presentation/bloc/banner_offer_bloc.dart';
import 'package:tressy/features/banner_offers/presentation/bloc/banner_offer_event.dart';
import 'package:tressy/features/banner_offers/presentation/bloc/banner_offer_state.dart';
import 'package:tressy/features/banner_offers/presentation/widgets/banner_offer_hero.dart';
import 'package:tressy/features/banner_offers/presentation/widgets/offer_salon_row_card.dart';
import 'package:tressy/features/banner_offers/presentation/widgets/signature_salon_card.dart';
import 'package:tressy/features/home/domain/entities/filter_state.dart';
import 'package:tressy/features/home/presentation/widgets/filters_sheet.dart';

/// Backend-driven campaign & offer salons screen opened when tapping any Home
/// hero banner (Figma `node-id=2268-245`).
class BannerOfferPage extends StatefulWidget {
  const BannerOfferPage({
    super.key,
    this.bannerId,
    this.latitude,
    this.longitude,
    this.bloc,
  });

  final String? bannerId;
  final double? latitude;
  final double? longitude;
  final BannerOfferBloc? bloc;

  @override
  State<BannerOfferPage> createState() => _BannerOfferPageState();
}

class _BannerOfferPageState extends State<BannerOfferPage> {
  late final BannerOfferBloc _bloc;
  late final bool _ownsBloc;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _allOffersKey = GlobalKey();

  static const Map<String, String> _sortLabels = <String, String>{
    'biggest_discount': 'Biggest discount',
    'nearest': 'Nearest first',
    'rating': 'Top rated',
    'price_asc': 'Price: low to high',
  };

  @override
  void initState() {
    super.initState();
    _ownsBloc = widget.bloc == null;
    _bloc = widget.bloc ?? sl<BannerOfferBloc>();
    _scrollController.addListener(_onScroll);

    double lat = widget.latitude ?? 22.7196;
    double lng = widget.longitude ?? 75.8577;
    if (widget.latitude == null || widget.longitude == null) {
      try {
        final loc = context.read<LocationProvider>();
        if (loc.latitude != 0 && loc.longitude != 0) {
          lat = loc.latitude;
          lng = loc.longitude;
        }
      } catch (_) {}
    }

    _bloc.add(
      LoadBannerOffersEvent(
        bannerId: widget.bannerId,
        latitude: lat,
        longitude: lng,
      ),
    );
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.maxScrollExtent -
            _scrollController.position.pixels <=
        220) {
      _bloc.add(const LoadMoreBannerOffersEvent());
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    if (_ownsBloc) {
      _bloc.close();
    }
    super.dispose();
  }

  void _openSalon(BannerOfferSalonEntity salon) {
    GoRouter.of(context).push(
      RouteNames.salonDetails,
      extra: {
        'salonId': salon.id,
        'salonName': salon.salonName,
      },
    );
  }

  void _scrollToAllOffers() {
    final targetContext = _allOffersKey.currentContext;
    if (targetContext == null) return;
    Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _openSortPicker(BannerOfferState state) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 16.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sort offers by',
                  style: GoogleFonts.inter(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w700,
                    color: HomeDesignTokens.textPrimary,
                  ),
                ),
                SizedBox(height: 12.h),
                for (final entry in _sortLabels.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      entry.value,
                      style: GoogleFonts.inter(
                        fontSize: 14.sp,
                        fontWeight: state.sort == entry.key
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: HomeDesignTokens.textPrimary,
                      ),
                    ),
                    trailing: state.sort == entry.key
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: HomeDesignTokens.textPrimary,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetCtx).pop(entry.key),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (picked != null && picked != state.sort && mounted) {
      _bloc.add(ChangeBannerOfferFilterEvent(sort: picked));
    }
  }

  Future<void> _openFiltersSheet(BannerOfferState state) async {
    final applied = await FiltersSheet.show(
      context,
      initial: state.filters,
      countFor: (draft) async {
        try {
          final res = await _bloc.remoteDataSource.getBannerOffers(
            bannerId: state.bannerId,
            latitude: state.latitude,
            longitude: state.longitude,
            limit: 1,
            sort: state.sort,
            dealFilter: state.dealFilter,
            gender: draft.gender?.name,
            minRating: draft.minRating,
            maxPrice: draft.maxPrice,
            maxDistance: draft.maxDistanceKm,
          );
          return res.totalRecords;
        } catch (_) {
          return null;
        }
      },
    );
    if (applied != null && mounted) {
      _bloc.add(ChangeBannerOfferFilterEvent(filters: applied));
    }
  }

  void _shareCampaign(BannerCampaignEntity campaign) {
    final text = campaign.shareText.isNotEmpty
        ? campaign.shareText
        : '${campaign.title} — ${campaign.subtitle}';
    SharePlus.instance.share(ShareParams(text: text));
  }

  void _showTermsModal(BannerCampaignEntity campaign) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.all(20.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${campaign.title} · Terms & Conditions',
                style: GoogleFonts.inter(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
              SizedBox(height: 10.h),
              Text(
                campaign.terms.isNotEmpty
                    ? campaign.terms
                    : 'Offer subject to partner salon availability. Prices include applicable taxes.',
                style: GoogleFonts.inter(
                  fontSize: 13.5.sp,
                  height: 1.5,
                  color: HomeDesignTokens.textSecondary,
                ),
              ),
              SizedBox(height: 18.h),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: HomeDesignTokens.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: const Text('Got it'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: BlocProvider<BannerOfferBloc>.value(
        value: _bloc,
        child: Scaffold(
          backgroundColor: HomeDesignTokens.pageBackground,
          body: Stack(
            children: [
              BlocBuilder<BannerOfferBloc, BannerOfferState>(
                builder: (context, state) {
                  if (state.status == BannerOfferStatus.loading &&
                      state.campaign == null) {
                    return SafeArea(child: _buildLoadingView());
                  }
                  if (state.status == BannerOfferStatus.failure &&
                      state.campaign == null) {
                    return SafeArea(child: _buildErrorView(state));
                  }

                  final campaign = state.campaign;
                  if (campaign == null) {
                    return SafeArea(child: _buildErrorView(state));
                  }

                  return RefreshIndicator(
                    onRefresh: () async {
                      _bloc.add(const RefreshBannerOffersEvent());
                    },
                    child: CustomScrollView(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: BannerOfferHero(
                            campaign: campaign,
                            onBack: () => Navigator.of(context).maybePop(),
                            onShare: () => _shareCampaign(campaign),
                          ),
                        ),
                  if (state.signatureSalons.isNotEmpty) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16.w, 24.h, 16.w, 12.h),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    campaign.signatureSectionEyebrow,
                                    style: GoogleFonts.inter(
                                      fontSize: 10.5.sp,
                                      letterSpacing: 1.0,
                                      fontWeight: FontWeight.w700,
                                      color: HomeDesignTokens.accentBlue,
                                    ),
                                  ),
                                  SizedBox(height: 2.h),
                                  Text(
                                    campaign.signatureSectionTitle,
                                    style: GoogleFonts.inter(
                                      fontSize: 18.sp,
                                      fontWeight: FontWeight.w700,
                                      color: HomeDesignTokens.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: _scrollToAllOffers,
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
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 294.h,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(horizontal: 16.w),
                          itemCount: state.signatureSalons.length,
                          separatorBuilder: (_, __) => SizedBox(width: 12.w),
                          itemBuilder: (context, index) {
                            final salon = state.signatureSalons[index];
                            return SignatureSalonCard(
                              salon: salon,
                              onTap: () => _openSalon(salon),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                  SliverToBoxAdapter(
                    child: Padding(
                      key: _allOffersKey,
                      padding: EdgeInsets.fromLTRB(16.w, 24.h, 16.w, 12.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            campaign.allOffersEyebrow,
                            style: GoogleFonts.inter(
                              fontSize: 10.5.sp,
                              letterSpacing: 1.0,
                              fontWeight: FontWeight.w700,
                              color: HomeDesignTokens.accentBlue,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            '${state.totalRecords} ${campaign.allOffersSuffix}',
                            style: GoogleFonts.inter(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w700,
                              color: HomeDesignTokens.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 36.h,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.symmetric(horizontal: 16.w),
                        children: [
                          _OfferFilterChip(
                            label: 'Filters',
                            icon: Icons.tune_rounded,
                            badgeCount: state.filters.activeCount > 0
                                ? state.filters.activeCount
                                : null,
                            selected: state.filters.activeCount > 0,
                            onTap: () => _openFiltersSheet(state),
                          ),
                          SizedBox(width: 8.w),
                          _OfferFilterChip(
                            label: _sortLabels[state.sort] ?? 'Biggest discount',
                            trailingIcon: Icons.keyboard_arrow_down_rounded,
                            selected: state.sort != 'biggest_discount',
                            onTap: () => _openSortPicker(state),
                          ),
                          SizedBox(width: 8.w),
                          _OfferFilterChip(
                            label: '₹9 deals',
                            selected: state.dealFilter == 'deals_9',
                            onTap: () => _bloc.add(
                              ChangeBannerOfferFilterEvent(
                                dealFilter: state.dealFilter == 'deals_9'
                                    ? 'all'
                                    : 'deals_9',
                              ),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          _OfferFilterChip(
                            label: 'Under ₹199',
                            selected: state.dealFilter == 'under_199',
                            onTap: () => _bloc.add(
                              ChangeBannerOfferFilterEvent(
                                dealFilter: state.dealFilter == 'under_199'
                                    ? 'all'
                                    : 'under_199',
                              ),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          _OfferFilterChip(
                            label: 'Under ₹499',
                            selected: state.dealFilter == 'under_499',
                            onTap: () => _bloc.add(
                              ChangeBannerOfferFilterEvent(
                                dealFilter: state.dealFilter == 'under_499'
                                    ? 'all'
                                    : 'under_499',
                              ),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          _OfferFilterChip(
                            label: 'Rating 4.0+',
                            selected: state.dealFilter == 'rating_4',
                            onTap: () => _bloc.add(
                              ChangeBannerOfferFilterEvent(
                                dealFilter: state.dealFilter == 'rating_4'
                                    ? 'all'
                                    : 'rating_4',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (state.isFiltering)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
                        child: const LinearProgressIndicator(
                          minHeight: 2,
                          color: HomeDesignTokens.textPrimary,
                        ),
                      ),
                    ),
                  if (state.offerSalons.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 24.w,
                          vertical: 36.h,
                        ),
                        child: Column(
                          children: [
                            Text(
                              'No salons match this offer filter',
                              style: GoogleFonts.inter(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w600,
                                color: HomeDesignTokens.textPrimary,
                              ),
                            ),
                            SizedBox(height: 8.h),
                            TextButton(
                              onPressed: () => _bloc.add(
                                const ChangeBannerOfferFilterEvent(
                                  dealFilter: 'all',
                                  filters: FilterState.empty,
                                ),
                              ),
                              child: const Text('Clear filters'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 0),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final salon = state.offerSalons[index];
                            return Padding(
                              padding: EdgeInsets.only(bottom: 12.h),
                              child: OfferSalonRowCard(
                                salon: salon,
                                onTap: () => _openSalon(salon),
                              ),
                            );
                          },
                          childCount: state.offerSalons.length,
                        ),
                      ),
                    ),
                  if (state.isLoadingMore)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        child: const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 28.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Divider(
                            height: 1,
                            color: HomeDesignTokens.border,
                          ),
                          SizedBox(height: 12.h),
                          GestureDetector(
                            onTap: () => _showTermsModal(campaign),
                            child: Text.rich(
                              TextSpan(
                                style: GoogleFonts.inter(
                                  fontSize: 11.sp,
                                  height: 1.45,
                                  color: HomeDesignTokens.textSecondary,
                                ),
                                children: [
                                  TextSpan(
                                    text: campaign.terms.isNotEmpty
                                        ? '${campaign.terms} '
                                        : 'Offer valid at participating partner salons. ',
                                  ),
                                  TextSpan(
                                    text: 'Terms',
                                    style: GoogleFonts.inter(
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w700,
                                      color: HomeDesignTokens.textPrimary,
                                    ),
                                  ),
                                ],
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
                },
              ),
              if (topInset > 0)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: topInset,
                  child: const ColoredBox(color: Color(0xFF0E1726)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingView() {
    return Column(
      children: [
        Container(
          height: 290.h,
          color: const Color(0xFF172436),
          padding: EdgeInsets.fromLTRB(16.w, 48.h, 16.w, 24.h),
          alignment: Alignment.topLeft,
          child: IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
            ),
          ),
        ),
        const Expanded(
          child: Center(
            child: CircularProgressIndicator(
              color: HomeDesignTokens.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView(BannerOfferState state) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.local_offer_outlined,
                size: 42,
                color: HomeDesignTokens.textSecondary,
              ),
              SizedBox(height: 12.h),
              Text(
                state.errorMessage ?? 'Could not load banner offers',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 14.sp,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
              SizedBox(height: 16.h),
              FilledButton(
                onPressed: () =>
                    _bloc.add(const RefreshBannerOffersEvent()),
                style: FilledButton.styleFrom(
                  backgroundColor: HomeDesignTokens.textPrimary,
                ),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfferFilterChip extends StatelessWidget {
  const _OfferFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.trailingIcon,
    this.badgeCount,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final IconData? trailingIcon;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    final Color fg = selected ? Colors.white : HomeDesignTokens.textPrimary;
    return Material(
      color: selected ? HomeDesignTokens.textPrimary : Colors.white,
      borderRadius: BorderRadius.circular(10.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10.r),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(
              color: selected
                  ? HomeDesignTokens.textPrimary
                  : HomeDesignTokens.border,
            ),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15.w, color: fg),
                SizedBox(width: 5.w),
              ],
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
              if (badgeCount != null) ...[
                SizedBox(width: 5.w),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
                  decoration: BoxDecoration(
                    color: HomeDesignTokens.accentBlue,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: GoogleFonts.inter(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
              if (trailingIcon != null) ...[
                SizedBox(width: 3.w),
                Icon(trailingIcon, size: 16.w, color: fg),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
