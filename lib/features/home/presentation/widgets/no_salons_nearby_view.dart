import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/services/feedback_service.dart';
import 'package:tressy/features/location/data/nearby_localities_service.dart';
import 'package:tressy/features/location/domain/location_algorithms.dart';

typedef AreasWithSalonsFetcher = Future<List<NearbyLocalityItem>> Function(
  double latitude,
  double longitude,
);

/// Figma 34 "Empty — no salons nearby": instead of a dead end, nearby areas
/// that do have salons, Change location, and Notify me when you launch.
class NoSalonsNearbyView extends StatefulWidget {
  const NoSalonsNearbyView({
    super.key,
    required this.area,
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.onPickArea,
    required this.onChangeLocation,
    this.fetchAreas,
  });

  final String area;
  final String city;
  final double latitude;
  final double longitude;
  final ValueChanged<NearbyLocalityItem> onPickArea;
  final VoidCallback onChangeLocation;

  /// For tests; defaults to the nearby-localities API.
  final AreasWithSalonsFetcher? fetchAreas;

  @override
  State<NoSalonsNearbyView> createState() => _NoSalonsNearbyViewState();
}

class _NoSalonsNearbyViewState extends State<NoSalonsNearbyView> {
  List<NearbyLocalityItem> _areas = const [];
  bool _notified = false;

  String get _place {
    final a = widget.area.trim();
    if (a.isNotEmpty && a != 'Current location') return a;
    final c = widget.city.trim();
    return c.isNotEmpty ? c : 'your area';
  }

  @override
  void initState() {
    super.initState();
    _loadAreas();
  }

  @override
  void didUpdateWidget(NoSalonsNearbyView old) {
    super.didUpdateWidget(old);
    if (old.latitude != widget.latitude || old.longitude != widget.longitude) {
      _notified = false;
      _loadAreas();
    }
  }

  Future<void> _loadAreas() async {
    final fetch = widget.fetchAreas ??
        (lat, lng) => NearbyLocalitiesService.fetchFromContainer(
              latitude: lat,
              longitude: lng,
              radiusKm: 25,
              limit: 8,
            );
    final all = await fetch(widget.latitude, widget.longitude);
    if (!mounted) return;
    setState(() {
      _areas = all
          .where((a) => (a.salonCount ?? 0) > 0)
          .where((a) => a.area.toLowerCase() != _place.toLowerCase())
          .take(6)
          .toList();
    });
  }

  Future<void> _notifyMe() async {
    setState(() => _notified = true);
    // Kept with the other user feedback so the team sees where demand is.
    await FeedbackService.sendFeedback(
      type: 'other',
      reason: 'notify_launch',
      note: '$_place, ${widget.city} '
          '(${widget.latitude.toStringAsFixed(4)}, '
          '${widget.longitude.toStringAsFixed(4)})',
    );
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text("We'll let you know when GloUp reaches $_place")),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final border = isDark ? AppColors.borderDark : HomeDesignTokens.border;
    final mapFill = isDark ? AppColors.surfaceDark : const Color(0xFFE9EDF2);

    return Padding(
      key: const Key('no_salons_nearby'),
      padding: EdgeInsets.fromLTRB(16.w, 24.h, 16.w, 8.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 150.w,
              height: 150.w,
              decoration: BoxDecoration(color: mapFill, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Container(
                width: 80.w,
                height: 80.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: textSecondary.withValues(alpha: 0.5)),
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 10.w,
                  height: 10.w,
                  decoration: BoxDecoration(
                    color: textPrimary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: 20.h),
          Center(
            child: Text(
              'No salons here yet',
              style: GoogleFonts.inter(
                fontSize: 20.sp,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            "We're not in $_place yet, but we're growing fast. Try an area "
            'nearby or get notified when we launch.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 14.sp,
              height: 1.45,
              color: textSecondary,
            ),
          ),
          if (_areas.isNotEmpty) ...[
            SizedBox(height: 22.h),
            Text(
              'Areas near you with salons',
              style: GoogleFonts.inter(
                fontSize: 13.sp,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            SizedBox(height: 10.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                for (final a in _areas)
                  ActionChip(
                    key: Key('area_with_salons_${a.area}'),
                    label: Text('${a.area} · ${a.salonCount}'),
                    labelStyle: GoogleFonts.inter(
                      fontSize: 13.sp,
                      color: textPrimary,
                    ),
                    backgroundColor: Colors.transparent,
                    side: BorderSide(color: border),
                    shape: const StadiumBorder(),
                    onPressed: () => widget.onPickArea(a),
                  ),
              ],
            ),
          ],
          SizedBox(height: 24.h),
          SizedBox(
            width: double.infinity,
            height: 50.h,
            child: ElevatedButton(
              key: const Key('no_salons_change_location'),
              onPressed: widget.onChangeLocation,
              style: ElevatedButton.styleFrom(
                backgroundColor: HomeDesignTokens.textPrimary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              child: Text(
                'Change location',
                style: GoogleFonts.inter(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          SizedBox(height: 10.h),
          SizedBox(
            width: double.infinity,
            height: 50.h,
            child: OutlinedButton(
              key: const Key('no_salons_notify_me'),
              onPressed: _notified ? null : _notifyMe,
              style: OutlinedButton.styleFrom(
                foregroundColor: textPrimary,
                side: BorderSide(color: border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              child: Text(
                _notified
                    ? "You're on the list"
                    : 'Notify me when you launch',
                style: GoogleFonts.inter(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
