import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/shared/extensions/string_extensions.dart';
import 'package:tressy/shared/widgets/salon_network_image.dart';

/// 116-2 / 117-2 GloUp Flash deal card for Salon Details.
class GloUpFlashCard extends StatefulWidget {
  final SalonDetailEntity salonDetail;
  final ServiceEntity flashService;
  final DateTime flashEndTime;
  final int bookedSlots;
  final int totalSlots;
  final bool isAdded;
  final ValueChanged<ServiceEntity> onBookFlash;

  const GloUpFlashCard({
    super.key,
    required this.salonDetail,
    required this.flashService,
    required this.flashEndTime,
    this.bookedSlots = 7,
    this.totalSlots = 10,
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

  String _formatCountdown(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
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
    final progress =
        (widget.bookedSlots / widget.totalSlots).clamp(0.0, 1.0);

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: HomeDesignTokens.textPrimary,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 15.w, color: const Color(0xFFFACC15)),
              SizedBox(width: 4.w),
              Text(
                'GLOUP FLASH',
                style: GoogleFonts.inter(
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: const Color(0xFFFACC15),
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                'Today till ${_formatEndTime(widget.flashEndTime)}',
                style: GoogleFonts.inter(
                  fontSize: 11.sp,
                  color: Colors.white70,
                ),
              ),
              const Spacer(),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Ends in ${_formatCountdown(_remaining)}',
                  style: GoogleFonts.inter(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              if (image.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10.r),
                  child: SalonNetworkImage(
                    imageUrl: image,
                    width: 56.w,
                    height: 56.w,
                    showErrorLabel: false,
                    logTag: 'FlashService',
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
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      service.duration.formattedDuration,
                      style: GoogleFonts.inter(
                        fontSize: 12.sp,
                        color: Colors.white70,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Row(
                      children: [
                        Text(
                          '₹${service.price.toInt()}',
                          style: GoogleFonts.inter(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        if (hasOriginal) ...[
                          SizedBox(width: 6.w),
                          Text(
                            '₹${service.originalPrice!.toInt()}',
                            style: GoogleFonts.inter(
                              fontSize: 12.sp,
                              color: Colors.white54,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ],
                        if (discountPct > 0) ...[
                          SizedBox(width: 6.w),
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 6.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: HomeDesignTokens.offerGreen
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                            child: Text(
                              '$discountPct% OFF',
                              style: GoogleFonts.inter(
                                fontSize: 10.sp,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF86EFAC),
                              ),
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
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5.h,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFFFACC15),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 10.w),
              Text(
                '${widget.bookedSlots} of ${widget.totalSlots} flash slots booked',
                style: GoogleFonts.inter(
                  fontSize: 11.sp,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          SizedBox(
            width: double.infinity,
            height: 40.h,
            child: ElevatedButton(
              onPressed: () => widget.onBookFlash(service),
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.isAdded
                    ? Colors.white.withValues(alpha: 0.15)
                    : HomeDesignTokens.accentBlueBg,
                foregroundColor:
                    widget.isAdded ? Colors.white : HomeDesignTokens.accentBlue,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
              child: Text(
                widget.isAdded
                    ? 'Added to booking ✓'
                    : 'Book at ₹${service.price.toInt()}',
                style: GoogleFonts.inter(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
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
                  '$serviceName is now ₹${updatedPrice.toInt()}. Your total has been updated.',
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
