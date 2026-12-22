import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/services/review_service.dart';
import 'package:tressy/core/utils/image_url_resolver.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';

class RateVisitServiceLine {
  final int serviceId;
  final String name;
  final String duration;
  final double amount;
  final String serviceFor;

  const RateVisitServiceLine({
    required this.serviceId,
    required this.name,
    required this.duration,
    required this.amount,
    this.serviceFor = 'unisex',
  });
}

class RateVisitArgs {
  final int storeId;
  final int appointmentId;
  final String salonName;
  final String? imagePath;
  final String bookingDate;
  final String slotFrom;
  final List<RateVisitServiceLine> services;
  final int initialRating;

  const RateVisitArgs({
    required this.storeId,
    required this.appointmentId,
    required this.salonName,
    this.imagePath,
    required this.bookingDate,
    this.slotFrom = '',
    this.services = const [],
    this.initialRating = 0,
  });

  factory RateVisitArgs.fromPendingReview(
    PendingReview pending, {
    int initialRating = 0,
  }) {
    return RateVisitArgs(
      storeId: pending.storeId,
      appointmentId: pending.appointmentId,
      salonName: pending.storeName,
      imagePath: pending.primaryImagePath,
      bookingDate: pending.bookingDate ?? '',
      slotFrom: pending.slotFrom ?? '',
      services: pending.items
          .map(
            (e) => RateVisitServiceLine(
              serviceId: e.serviceId,
              name: e.serviceName,
              duration: e.serviceDuration,
              amount: e.amount,
              serviceFor: e.serviceFor,
            ),
          )
          .toList(),
      initialRating: initialRating,
    );
  }

  factory RateVisitArgs.fromAppointment(
    AppointmentEntity appointment, {
    int initialRating = 0,
  }) {
    return RateVisitArgs(
      storeId: appointment.storeId,
      appointmentId: appointment.id,
      salonName: appointment.salonName,
      imagePath:
          appointment.images.isNotEmpty ? appointment.images.first : null,
      bookingDate: appointment.bookingDate,
      slotFrom: appointment.slotFrom,
      services: appointment.items
          .map(
            (e) => RateVisitServiceLine(
              serviceId: e.serviceId,
              name: e.serviceName,
              duration: e.serviceDuration,
              amount: e.amount,
            ),
          )
          .toList(),
      initialRating: initialRating,
    );
  }
}

typedef SubmitVisitReviewCallback = Future<bool> Function({
  required int storeId,
  required double rating,
  required String description,
  required List<String> tags,
  required Map<int, int> serviceRatings,
});

/// Full-screen post-visit rating & feedback flow
/// (Figma section `09 · After the service` — `16 Rate your visit`).
///
/// Pops with the submitted star rating (`int` 1..5) on success, or `null` when
/// skipped / dismissed.
class RateVisitPage extends StatefulWidget {
  final RateVisitArgs args;
  final SubmitVisitReviewCallback? onSubmit;

  const RateVisitPage({
    super.key,
    required this.args,
    this.onSubmit,
  });

  @override
  State<RateVisitPage> createState() => _RateVisitPageState();
}

class _RateVisitPageState extends State<RateVisitPage> {
  static const List<String> _highlightTags = [
    'Hygiene',
    'On-time service',
    'Skilled staff',
    'Friendly staff',
    'Ambience',
    'Value for money',
    'Quality products',
    'Clean tools',
  ];

  late int _overallRating;
  final Set<String> _selectedTags = {};
  final Map<int, int> _serviceRatings = {};
  final TextEditingController _feedbackController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _overallRating = widget.args.initialRating.clamp(0, 5);
    _feedbackController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  String _ratingCaption() {
    switch (_overallRating) {
      case 1:
        return 'Poor · sorry to hear that';
      case 2:
        return 'Fair · tell us what could be better';
      case 3:
        return 'Okay · tell us what went well';
      case 4:
        return 'Good · tell us what went well';
      case 5:
        return 'Excellent · glad you loved your visit';
      default:
        return 'Tap a star to rate your visit';
    }
  }

  String _visitSummarySubtitle() {
    final parts = <String>[];
    if (widget.args.bookingDate.trim().isNotEmpty) {
      parts.add(BookingFormatters.weekdayDate(widget.args.bookingDate));
    }
    if (widget.args.slotFrom.trim().isNotEmpty) {
      parts.add(BookingFormatters.formatTime(widget.args.slotFrom));
    }
    final count = widget.args.services.length;
    if (count > 0) {
      parts.add('$count ${count == 1 ? 'service' : 'services'}');
    }
    return parts.isEmpty ? 'Completed visit' : parts.join(' · ');
  }

  String _formatDuration(String raw) {
    final clean = raw.trim().toLowerCase();
    if (clean.isEmpty) return '30 min';
    if (clean.contains(':')) {
      final parts = clean.split(':');
      final hours = int.tryParse(parts[0]) ?? 0;
      final mins = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
      final totalMins = (hours * 60) + mins;
      if (totalMins > 0) return '$totalMins min';
    }
    if (clean.contains('min')) return clean;
    final parsed = int.tryParse(clean);
    if (parsed != null && parsed > 0) return '$parsed min';
    return raw;
  }

  Future<void> _submit() async {
    if (_isSubmitting || _overallRating < 1) return;
    setState(() => _isSubmitting = true);

    try {
      final description = _feedbackController.text.trim();
      final tagsList = _highlightTags
          .where((tag) => _selectedTags.contains(tag))
          .toList();

      final callback = widget.onSubmit;
      final bool success;
      if (callback != null) {
        success = await callback(
          storeId: widget.args.storeId,
          rating: _overallRating.toDouble(),
          description: description,
          tags: tagsList,
          serviceRatings: Map<int, int>.from(_serviceRatings),
        );
      } else {
        success = await ReviewService.submitReview(
          storeId: widget.args.storeId,
          rating: _overallRating.toDouble(),
          description: description,
          tags: tagsList,
          serviceRatings: Map<int, int>.from(_serviceRatings),
        );
      }

      if (!mounted) return;
      if (success) {
        Navigator.of(context).pop(_overallRating);
      } else {
        CustomToast.showError(
          context,
          'Could not submit feedback. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.backgroundDark : Colors.white;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : HomeDesignTokens.textSecondary;
    final textHint = isDark ? AppColors.textHintDark : HomeDesignTokens.textHint;
    final borderColor =
        isDark ? AppColors.borderDark : HomeDesignTokens.border;
    final summaryCardBg =
        isDark ? AppColors.surfaceDark : HomeDesignTokens.pageBackground;
    final accentBlue =
        isDark ? const Color(0xFF7CB7F0) : HomeDesignTokens.accentBlue;
    final selectedTagBg =
        isDark ? const Color(0xFF1E2D3D) : HomeDesignTokens.accentBlueBg;
    final ctaBg =
        isDark ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;
    final ctaFg =
        isDark ? HomeDesignTokens.textPrimary : Colors.white;

    final imageUrl = ImageUrlResolver.resolveStoreImage(
      path: widget.args.imagePath,
      storeId: widget.args.storeId.toString(),
      imageBaseUrl: ApiRoutes.imageBaseUrl,
    );

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top bar: Rate your visit + Skip
            Padding(
              padding: EdgeInsets.fromLTRB(AppSizes.pageGutter, 12, AppSizes.pageGutter, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Rate your visit',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(null),
                    style: TextButton.styleFrom(
                      foregroundColor: textSecondary,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Skip',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Scrollable form body
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(AppSizes.pageGutter, 4, AppSizes.pageGutter, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Visit Summary Card
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: summaryCardBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 44,
                              height: 44,
                              color: isDark
                                  ? AppColors.backgroundDark
                                  : Colors.white,
                              child: imageUrl.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: imageUrl,
                                      fit: BoxFit.cover,
                                      errorWidget: (_, __, ___) =>
                                          _SalonIconPlaceholder(textHint),
                                      placeholder: (_, __) =>
                                          _SalonIconPlaceholder(textHint),
                                    )
                                  : _SalonIconPlaceholder(textHint),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.args.salonName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _visitSummarySubtitle(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // 2. Overall Experience Star Rating
                    Center(
                      child: Column(
                        children: [
                          Text(
                            'How was your overall experience?',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(5, (index) {
                              final starValue = index + 1;
                              final filled = starValue <= _overallRating;
                              return GestureDetector(
                                onTap: () => setState(
                                    () => _overallRating = starValue),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4),
                                  child: Icon(
                                    Icons.star_rounded,
                                    size: 38,
                                    color: filled
                                        ? textPrimary
                                        : (isDark
                                            ? Colors.white24
                                            : const Color(0xFFD1D5DB)),
                                  ),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _ratingCaption(),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w400,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // 3. What stood out? Tag chips
                    Text(
                      'What stood out?',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 10,
                      children: _highlightTags.map((tag) {
                        final selected = _selectedTags.contains(tag);
                        return InkWell(
                          onTap: () {
                            setState(() {
                              if (selected) {
                                _selectedTags.remove(tag);
                              } else {
                                _selectedTags.add(tag);
                              }
                            });
                          },
                          borderRadius: BorderRadius.circular(999),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: selected ? selectedTagBg : bgColor,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: selected ? textPrimary : borderColor,
                                width: selected ? 1.2 : 1,
                              ),
                            ),
                            child: Text(
                              tag,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: selected ? textPrimary : textSecondary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    // 4. Rate each service
                    if (widget.args.services.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text(
                        'Rate each service',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.surfaceDark : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor, width: 1),
                        ),
                        child: Column(
                          children: List.generate(
                            widget.args.services.length,
                            (index) {
                              final svc = widget.args.services[index];
                              final currentRating =
                                  _serviceRatings[svc.serviceId] ?? 0;
                              final isMale =
                                  svc.serviceFor.toLowerCase() == 'male';
                              return Column(
                                children: [
                                  if (index > 0)
                                    Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: borderColor,
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 14),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 2),
                                                child: Icon(
                                                  isMale
                                                      ? Icons.male_rounded
                                                      : Icons.female_rounded,
                                                  size: 15,
                                                  color: accentBlue,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      svc.name,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 13.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: textPrimary,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      '${_formatDuration(svc.duration)} · ${BookingFormatters.rupees(svc.amount)}',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: textSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: List.generate(5, (sIdx) {
                                            final sVal = sIdx + 1;
                                            final filled =
                                                sVal <= currentRating;
                                            return GestureDetector(
                                              onTap: () {
                                                setState(() {
                                                  _serviceRatings[
                                                      svc.serviceId] = sVal;
                                                });
                                              },
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 1.5),
                                                child: Icon(
                                                  Icons.star_rounded,
                                                  size: 20,
                                                  color: filled
                                                      ? textPrimary
                                                      : (isDark
                                                          ? Colors.white24
                                                          : const Color(
                                                              0xFFD1D5DB)),
                                                ),
                                              ),
                                            );
                                          }),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),

                    // 5. Anything else to share? Optional
                    Row(
                      children: [
                        Text(
                          'Anything else to share?',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Optional',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceDark : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor, width: 1),
                      ),
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                      child: Column(
                        children: [
                          TextField(
                            controller: _feedbackController,
                            maxLength: 500,
                            minLines: 4,
                            maxLines: 6,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: textPrimary,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              border: InputBorder.none,
                              counterText: '',
                              hintText:
                                  'Tell us about the staff, service or anything we can improve',
                              hintStyle: TextStyle(
                                fontSize: 13,
                                color: textHint,
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomRight,
                            child: Text(
                              '${_feedbackController.text.length} / 500',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: textHint,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your review is shared with the salon and may appear on GloUp.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Pinned Submit Feedback CTA
            Container(
              padding: EdgeInsets.fromLTRB(AppSizes.pageGutter, 12, AppSizes.pageGutter, 16),
              decoration: BoxDecoration(
                color: bgColor,
                border: Border(top: BorderSide(color: borderColor, width: 0.6)),
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  width: double.infinity,
                  height: AppSizes.buttonHeightMain,
                  child: ElevatedButton(
                    onPressed:
                        (_overallRating < 1 || _isSubmitting) ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ctaBg,
                      foregroundColor: ctaFg,
                      disabledBackgroundColor:
                          ctaBg.withValues(alpha: 0.35),
                      disabledForegroundColor: ctaFg.withValues(alpha: 0.7),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isSubmitting
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(ctaFg),
                            ),
                          )
                        : const Text(
                            'Submit feedback',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SalonIconPlaceholder extends StatelessWidget {
  final Color color;
  const _SalonIconPlaceholder(this.color);

  @override
  Widget build(BuildContext context) {
    return Icon(Icons.storefront_rounded, size: 22, color: color);
  }
}
