import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/shared/extensions/string_extensions.dart';
import 'package:tressy/core/utils/category_image_resolver.dart';
import 'package:tressy/shared/widgets/category_image.dart';

/// 116-2 / 117-2 GloUp Flash deal card for Salon Details.
class GloUpFlashCard extends StatefulWidget {
  final SalonDetailEntity salonDetail;
  final ServiceEntity flashService;
  final DateTime flashEndTime;
  /// Real flash-slot counts. The backend has no flash inventory yet, so these
  /// stay null and the progress row is not shown (it used to be a fake 7/10).
  final int? bookedSlots;
  final int? totalSlots;
  final bool isAdded;
  final ValueChanged<ServiceEntity> onBookFlash;

  const GloUpFlashCard({
    super.key,
    required this.salonDetail,
    required this.flashService,
    required this.flashEndTime,
    this.bookedSlots,
    this.totalSlots,
    required this.isAdded,
    required this.onBookFlash,
  });

  @override
  State<GloUpFlashCard> createState() => _GloUpFlashCardState();
}

class _GloUpFlashCardState extends State<GloUpFlashCard> {
  Timer? _timer;
  late Duration _remaining;
  bool _notifyRequested = false;

  @override
  void initState() {
    super.initState();
    _updateRemaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _updateRemaining();
    });
  }

  void _updateRemaining() {
    final diff = widget.flashEndTime.difference(DateTime.now());
    setState(() {
      _remaining = diff.isNegative ? Duration.zero : diff;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatEndTime(DateTime dt) {
    final hour12 = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final min = dt.minute.toString().padLeft(2, '0');
    final suffix = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final isExpired = _remaining <= Duration.zero;
    if (isExpired) {
      return _buildExpiredCard(context);
    }

    final service = widget.flashService;
    final hasOriginal =
        service.originalPrice != null && service.originalPrice! > service.price;
    final discountPct = hasOriginal
        ? (((service.originalPrice! - service.price) / service.originalPrice!) *
                100)
            .round()
        : 0;
    final image = widget.salonDetail.images.isNotEmpty
        ? widget.salonDetail.images.first
        : '';
    final booked = widget.bookedSlots;
    final total = widget.totalSlots;
    final hasSlotCount = booked != null && total != null && total > 0;
    final progress = hasSlotCount ? (booked / total).clamp(0.0, 1.0) : 0.0;

    final h = _remaining.inHours.toString().padLeft(2, '0');
    final m = (_remaining.inMinutes % 60).toString().padLeft(2, '0');
    final s = (_remaining.inSeconds % 60).toString().padLeft(2, '0');

    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 0),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: HomeDesignTokens.textPrimary,
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.bolt_rounded,
                            size: 13.w, color: HomeDesignTokens.accentBlueBorder),
                        SizedBox(width: 4.w),
                        Flexible(
                          child: Text(
                            'GLOUP FLASH',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12.sp,
                              height: 16 / 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: HomeDesignTokens.accentBlueBorder,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      'Today till ${_formatEndTime(widget.flashEndTime)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11.sp,
                        height: 14 / 11,
                        color: HomeDesignTokens.textHint,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Ends in',
                    style: GoogleFonts.inter(
                      fontSize: 11.sp,
                      height: 14 / 11,
                      color: HomeDesignTokens.textHint,
                    ),
                  ),
                  SizedBox(width: 4.w),
                  _countdownTile(h),
                  _countdownColon(),
                  _countdownTile(m),
                  _countdownColon(),
                  _countdownTile(s),
                ],
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Row(
            children: [
              if (image.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14.r),
                  // Same picture as this service in the list below.
                  child: CategoryImage(
                    categoryName: CategoryImageResolver.localAssetForCategory(
                                service.name) !=
                            null
                        ? service.name
                        : (service.category.isNotEmpty
                            ? service.category
                            : service.name),
                    imageUrl: (service.categoryImage ?? '').isNotEmpty
                        ? service.categoryImage!
                        : image,
                    width: 76.w,
                    height: 76.w,
                    fit: BoxFit.cover,
                  ),
                ),
                SizedBox(width: 12.w),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 15.sp,
                        height: 21 / 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      // Figma: "45 min · Aroma oil" — time, then what it is.
                      [
                        service.duration.formattedDuration,
                        if (service.category.trim().isNotEmpty)
                          service.category.trim(),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.sp,
                        height: 16 / 12,
                        color: HomeDesignTokens.textHint,
                      ),
                    ),
                    SizedBox(height: 3.h),
                    Row(
                      children: [
                        Text(
                          BookingFormatters.rupees(service.price),
                          style: GoogleFonts.inter(
                            fontSize: 15.sp,
                            height: 21 / 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        if (hasOriginal) ...[
                          SizedBox(width: 6.w),
                          Text(
                            BookingFormatters.rupees(service.originalPrice!),
                            style: GoogleFonts.inter(
                              fontSize: 12.sp,
                              height: 16 / 12,
                              color: const Color(0xFF8C929B),
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ],
                        if (discountPct > 0) ...[
                          SizedBox(width: 6.w),
                          Text(
                            '$discountPct% OFF',
                            style: GoogleFonts.inter(
                              fontSize: 11.sp,
                              height: 14 / 11,
                              fontWeight: FontWeight.w700,
                              color: HomeDesignTokens.accentBlueBorder,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasSlotCount) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2.r),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 4.h,
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            HomeDesignTokens.accentBlueBorder,
                          ),
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        '$booked of $total flash slots booked',
                        style: GoogleFonts.inter(
                          fontSize: 11.sp,
                          height: 14 / 11,
                          color: HomeDesignTokens.textHint,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: 12.w),
              SizedBox(
                height: 40.h,
                child: ElevatedButton(
                  onPressed: () => widget.onBookFlash(service),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.isAdded
                        ? Colors.white.withValues(alpha: 0.16)
                        : HomeDesignTokens.accentBlueBorder,
                    foregroundColor: widget.isAdded
                        ? Colors.white
                        : HomeDesignTokens.textPrimary,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: Text(
                    widget.isAdded
                        ? 'Added ✓'
                        : 'Book at ${BookingFormatters.rupees(service.price)}',
                    style: GoogleFonts.inter(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _countdownTile(String val) {
    return Container(
      constraints: BoxConstraints(minWidth: 26.w, minHeight: 26.h),
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Text(
        val,
        style: GoogleFonts.inter(
          fontSize: 13.sp,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _countdownColon() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 2.w),
      child: Text(
        ':',
        style: GoogleFonts.inter(
          fontSize: 16.sp,
          fontWeight: FontWeight.w600,
          color: HomeDesignTokens.textHint,
        ),
      ),
    );
  }

  Widget _buildExpiredCard(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: HomeDesignTokens.pageBackground,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: HomeDesignTokens.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.bolt_rounded,
                        size: 13.w, color: HomeDesignTokens.textHint),
                    SizedBox(width: 4.w),
                    Text(
                      'GLOUP FLASH',
                      style: GoogleFonts.inter(
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: HomeDesignTokens.textHint,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                Text(
                  "Today's flash deal has ended",
                  style: GoogleFonts.inter(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w700,
                    color: HomeDesignTokens.textPrimary,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  'Next flash drops tomorrow at 12:00 PM',
                  style: GoogleFonts.inter(
                    fontSize: 12.sp,
                    color: HomeDesignTokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 10.w),
          GestureDetector(
            onTap: () {
              setState(() => _notifyRequested = true);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('We\'ll notify you when the next flash drops.'),
                ),
              );
            },
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: _notifyRequested
                    ? HomeDesignTokens.textPrimary
                    : HomeDesignTokens.accentBlueBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                _notifyRequested ? 'Notified ✓' : 'Notify me',
                style: GoogleFonts.inter(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  color: _notifyRequested
                      ? Colors.white
                      : HomeDesignTokens.accentBlue,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Amber "Price updated" badge shown on expired-flash items (117-2).
class PriceUpdatedBadge extends StatelessWidget {
  const PriceUpdatedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Text(
        'Price updated',
        style: GoogleFonts.inter(
          fontSize: 10.sp,
          fontWeight: FontWeight.w700,
          color: const Color(0xFFB45309),
        ),
      ),
    );
  }
}

/// Dark toast shown when a flash deal expires while in cart (117-2).
class FlashPriceUpdatedToast extends StatelessWidget {
  final String endTimeText;
  final String serviceName;
  final double updatedPrice;
  final VoidCallback onRemove;

  const FlashPriceUpdatedToast({
    super.key,
    required this.endTimeText,
    required this.serviceName,
    required this.updatedPrice,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: HomeDesignTokens.textPrimary,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Flash price ended at $endTimeText',
                  style: GoogleFonts.inter(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  '$serviceName is now ${BookingFormatters.rupees(updatedPrice)}. Your total has been updated.',
                  style: GoogleFonts.inter(
                    fontSize: 11.sp,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 10.w),
          GestureDetector(
            onTap: onRemove,
            child: Text(
              'Remove',
              style: GoogleFonts.inter(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF60A5FA),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
