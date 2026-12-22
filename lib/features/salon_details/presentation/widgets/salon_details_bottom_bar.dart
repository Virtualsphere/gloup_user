import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/services/app_analytics_service.dart';
import 'package:tressy/core/utils/booking_location_validator.dart';
import 'package:tressy/core/utils/validators.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/booking_details_bottom_sheet.dart';
import 'package:tressy/features/profile/domain/entities/profile_entity.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/bloc/salon_detail_bloc.dart';
import 'package:tressy/features/salon_details/presentation/bloc/salon_detail_state.dart';
import 'package:tressy/features/salon_details/presentation/cubit/salon_details_page_cubit.dart';

class SalonDetailsBottomBar extends StatelessWidget {
  final bool isDarkMode;
  final Animation<Offset> bottomNavAnimation;
  final Map<int, ServiceEntity> selectedServices;
  final double totalPrice;
  final int serviceCount;
  final int highestOfferPercentage;
  final int? totalDurationMinutes;
  final double? totalSavings;
  final String? salonId;

  const SalonDetailsBottomBar({
    super.key,
    required this.isDarkMode,
    required this.bottomNavAnimation,
    required this.selectedServices,
    required this.totalPrice,
    required this.serviceCount,
    required this.highestOfferPercentage,
    this.totalDurationMinutes,
    this.totalSavings,
    required this.salonId,
  });

  static final NumberFormat _inrFormat = NumberFormat('#,##,##0', 'en_IN');

  static String _formatInr(num amount) => _inrFormat.format(amount.round());

  @override
  Widget build(BuildContext context) {
    return _buildBottomNavBar(context, isDarkMode);
  }

  ProfileEntity? _profileFromState(ProfileState state) {
    if (state is ProfileLoaded) return state.profile;
    if (state is ProfileUpdating) return state.profile;
    if (state is ProfileUpdateSuccess) return state.profile;
    if (state is ProfileUpdateFailure) return state.profile;
    return null;
  }

  Widget _buildBottomNavBar(BuildContext context, bool isDarkMode) {
    if (serviceCount == 0) {
      return const SizedBox.shrink();
    }

    final resolvedDuration = totalDurationMinutes ??
        SalonDetailsPageCubit.calculateTotalDurationMinutes(
            selectedServices.values);
    final resolvedSavings = totalSavings ??
        SalonDetailsPageCubit.calculateTotalSavings(selectedServices.values);
    final roundedSavings = resolvedSavings.round();

    final summaryText = resolvedDuration > 0
        ? '$serviceCount ${serviceCount == 1 ? 'service' : 'services'} · $resolvedDuration min'
        : '$serviceCount ${serviceCount == 1 ? 'service' : 'services'} added';

    return BlocBuilder<SalonDetailBloc, SalonDetailState>(
      builder: (context, state) {
        Future<void> onSelectSlot() => _handleSelectSlot(context, state);

        return SlideTransition(
          position: bottomNavAnimation,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              12 + MediaQuery.of(context).padding.bottom,
            ),
            decoration: BoxDecoration(
              color:
                  isDarkMode ? AppColors.surfaceDark : HomeDesignTokens.surface,
              border: Border(
                top: BorderSide(
                  color: isDarkMode
                      ? AppColors.borderDark
                      : HomeDesignTokens.border,
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (roundedSavings > 0) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.local_offer_outlined,
                        size: 15,
                        color: isDarkMode
                            ? AppColors.textSecondaryDark
                            : HomeDesignTokens.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: GoogleFonts.inter(
                              color: isDarkMode
                                  ? AppColors.textSecondaryDark
                                  : HomeDesignTokens.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              height: 18 / 13,
                            ),
                            children: [
                              const TextSpan(text: 'You save '),
                              TextSpan(
                                text: '₹${_formatInr(roundedSavings)}',
                                style: GoogleFonts.inter(
                                  color: const Color(0xFF2A7D56),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  height: 18 / 13,
                                ),
                              ),
                              const TextSpan(text: ' on this booking'),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                GestureDetector(
                  onTap: onSelectSlot,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: HomeDesignTokens.textPrimary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                summaryText,
                                style: GoogleFonts.inter(
                                  color: const Color(0xFFB8BDC4),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  height: 16 / 12,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '₹${_formatInr(totalPrice)}',
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  height: 22 / 18,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Select slot',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleSelectSlot(
    BuildContext context,
    SalonDetailState state,
  ) async {
    AppAnalyticsService.instance.trackTap('book_now', screen: 'salon_details');

    // Check whether device location is enabled before allowing a booking.
    final position =
        await BookingLocationValidator.ensureLocationEnabled(context);
    if (position == null || !context.mounted) return;

    // Collect the booker's contact details up front,
    final profile = _profileFromState(context.read<ProfileBloc>().state);

    String? customerName = profile?.fullName.trim();
    String? customerPhone = Validators.normalizeIndianMobile(
      (profile?.phone ?? 0) > 0 ? profile!.phone.toString() : null,
    );
    String? customerEmail = profile?.email.trim();
    String? customerGender = Validators.normalizeGender(profile?.gender);

    final needsContact = customerName == null ||
        customerName.isEmpty ||
        customerPhone == null ||
        !Validators.isValidIndianMobile(customerPhone) ||
        customerEmail == null ||
        customerEmail.isEmpty ||
        customerGender == null;

    if (needsContact) {
      final contact = await showBookingDetailsBottomSheet(
        context,
        initialName: customerName,
        initialPhone: customerPhone,
        initialEmail: customerEmail,
        initialGender: customerGender,
        submitButtonText: 'Continue',
      );
      if (contact == null || !context.mounted) return;

      final cleanPhone = Validators.normalizeIndianMobile(contact.phone);
      if (cleanPhone == null) return;

      customerName = contact.name.trim();
      customerPhone = cleanPhone;
      customerEmail = contact.email.trim().toLowerCase();
      customerGender = Validators.normalizeGender(contact.gender);
      if (customerGender == null) return;

      // Persist gender (and contact) on profile.
      if (profile != null) {
        final names = customerName.split(' ');
        final firstName = names.first;
        final lastName =
            names.length > 1 ? names.sublist(1).join(' ') : '';

        final updatedProfile = profile.copyWith(
          firstname: firstName,
          lastname: lastName,
          phone: int.tryParse(cleanPhone) ?? profile.phone,
          email: customerEmail,
          gender: customerGender,
        );
        context.read<ProfileBloc>().add(UpdateProfileEvent(updatedProfile));
      }
    }

    final salonData = {
      'customerName': customerName,
      'customerPhone': customerPhone,
      'customerEmail': customerEmail,
      'customerGender': customerGender,
      'salonId': salonId,
      'salonName': state.salonDetail?.name,
      'salonImage': state.salonDetail?.images.isNotEmpty == true
          ? state.salonDetail!.images.first
          : null,
      'rating': state.salonDetail?.rating,
      'reviewCount': state.salonDetail?.reviewCount,
      'isPremium': state.salonDetail?.isPremium,
      'gender': state.salonDetail?.gender,
      'address': state.salonDetail?.address,
      'salonPhone': state.salonDetail?.phone,
      'salonLatitude': state.salonDetail?.location.latitude,
      'salonLongitude': state.salonDetail?.location.longitude,
      'openingTime': state.salonDetail?.openingTime,
      'closingTime': state.salonDetail?.closingTime,
      'teamMembers': state.salonDetail?.teamMembers
          .map((member) => {
                'id': member.id,
                'name': member.name,
                'role': member.role,
                'imageUrl': member.imageUrl,
              })
          .toList(),
      'selectedServices': selectedServices.values
          .map((service) => {
                'id': service.id,
                'name': service.name,
                'price': service.price,
                'originalPrice': (service.originalPrice != null &&
                        service.originalPrice! > service.price)
                    ? service.originalPrice
                    : null,
                'duration': service.duration,
                'serviceFor': service.serviceFor,
                'discountPercentage': service.discountPercentage,
                'isPopular': service.isPopular,
              })
          .toList(),
      'allServices': state.salonDetail?.services
          .map((service) => {
                'id': service.id,
                'name': service.name,
                'price': service.price,
                'originalPrice': (service.originalPrice != null &&
                        service.originalPrice! > service.price)
                    ? service.originalPrice
                    : null,
                'duration': service.duration,
                'serviceFor': service.serviceFor,
                'discountPercentage': service.discountPercentage,
                'isPopular': service.isPopular,
              })
          .toList(),
    };

    context.pushNamed(
      RouteNames.slotBooking,
      extra: salonData,
    );
  }
}
