import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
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
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/widgets/offer_banner.dart';

class SalonDetailsBottomBar extends StatelessWidget {
  final bool isDarkMode;
  final Animation<Offset> bottomNavAnimation;
  final Map<int, ServiceEntity> selectedServices;
  final double totalPrice;
  final int serviceCount;
  final int highestOfferPercentage;
  final String? salonId;

  const SalonDetailsBottomBar({
    super.key,
    required this.isDarkMode,
    required this.bottomNavAnimation,
    required this.selectedServices,
    required this.totalPrice,
    required this.serviceCount,
    required this.highestOfferPercentage,
    required this.salonId,
  });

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

    return BlocBuilder<SalonDetailBloc, SalonDetailState>(
      builder: (context, state) {
        return SlideTransition(
          position: bottomNavAnimation,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OfferBanner(discountPercentage: highestOfferPercentage),
              Container(
                padding: EdgeInsets.only(
                  left: AppSizes.paddingM,
                  right: AppSizes.paddingM,
                  top: 10,
                  bottom: 10 + MediaQuery.of(context).padding.bottom,
                ),
                decoration: BoxDecoration(
                  color: isDarkMode ? AppColors.surfaceDark : Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: isDarkMode
                          ? AppColors.borderDark
                          : const Color(0xFFE5E7EB),
                    ),
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2937),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$serviceCount ${serviceCount == 1 ? 'service' : 'services'} added',
                              style: context.textTheme.bodySmall?.copyWith(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '₹${totalPrice.toStringAsFixed(0)}',
                              style: context.textTheme.bodyLarge?.copyWith(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () async {
                          AppAnalyticsService.instance.trackTap('book_now', screen: 'salon_details');

                          // Check whether device location is enabled before allowing a booking.
                          final position =
                              await BookingLocationValidator.ensureLocationEnabled(
                                  context);
                          if (position == null || !context.mounted) return;

                          // Collect the booker's contact details up front,
                          final profile = _profileFromState(
                              context.read<ProfileBloc>().state);
                              
                          String? customerName = profile?.fullName.trim();
                          String? customerPhone = Validators.normalizeIndianMobile(
                            (profile?.phone ?? 0) > 0
                                ? profile!.phone.toString()
                                : null,
                          );
                          String? customerEmail = profile?.email.trim();
                          String? customerGender =
                              Validators.normalizeGender(profile?.gender);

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

                            final cleanPhone =
                                Validators.normalizeIndianMobile(contact.phone);
                            if (cleanPhone == null) return;

                            customerName = contact.name.trim();
                            customerPhone = cleanPhone;
                            customerEmail = contact.email.trim().toLowerCase();
                            customerGender =
                                Validators.normalizeGender(contact.gender);
                            if (customerGender == null) return;

                            // Persist gender (and contact) on profile.
                            if (profile != null) {
                              final names = customerName.split(' ');
                              final firstName = names.first;
                              final lastName = names.length > 1
                                  ? names.sublist(1).join(' ')
                                  : '';

                              final updatedProfile = profile.copyWith(
                                firstname: firstName,
                                lastname: lastName,
                                phone: int.tryParse(cleanPhone) ??
                                    profile.phone,
                                email: customerEmail,
                                gender: customerGender,
                              );
                              context
                                  .read<ProfileBloc>()
                                  .add(UpdateProfileEvent(updatedProfile));
                            }
                          }

                          final salonData = {
                            'customerName': customerName,
                            'customerPhone': customerPhone,
                            'customerEmail': customerEmail,
                            'customerGender': customerGender,
                            'salonId': salonId,
                            'salonName': state.salonDetail?.name,
                            'salonImage':
                                state.salonDetail?.images.isNotEmpty == true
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
                                      'originalPrice':
                                          (service.originalPrice != null &&
                                                  service.originalPrice! >
                                                      service.price)
                                              ? service.originalPrice
                                              : null,
                                      'duration': service.duration,
                                      'serviceFor': service.serviceFor,
                                      'discountPercentage':
                                          service.discountPercentage,
                                      'isPopular': service.isPopular,
                                    })
                                .toList(),
                            'allServices': state.salonDetail?.services
                                .map((service) => {
                                      'id': service.id,
                                      'name': service.name,
                                      'price': service.price,
                                      'originalPrice':
                                          (service.originalPrice != null &&
                                                  service.originalPrice! >
                                                      service.price)
                                              ? service.originalPrice
                                              : null,
                                      'duration': service.duration,
                                      'serviceFor': service.serviceFor,
                                      'discountPercentage':
                                          service.discountPercentage,
                                      'isPopular': service.isPopular,
                                    })
                                .toList()
                          };

                          context.pushNamed(
                            RouteNames.slotBooking,
                            extra: salonData,
                          );
                        },
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Select slot',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ],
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
    );
  }
}
