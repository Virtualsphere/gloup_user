import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:tressy/features/app_launch/presentation/widgets/circular_chair_indicator.dart';
import 'package:tressy/features/app_launch/presentation/widgets/launch_action_button.dart';

class AppLaunchFailureView extends StatelessWidget {
  final VoidCallback onTryAgain;
  final VoidCallback onOpenNetworkSettings;
  final String? errorMessage;
  final String? errorCode;

  /// No internet (rather than a server error): Figma 36 copy and a
  /// "Reconnecting…" status while the app waits for the connection.
  final bool isOffline;

  /// Opens My bookings from the copy saved on the phone; null hides it.
  final VoidCallback? onViewBookings;

  const AppLaunchFailureView({
    super.key,
    required this.onTryAgain,
    required this.onOpenNetworkSettings,
    this.errorMessage,
    this.errorCode,
    this.isOffline = false,
    this.onViewBookings,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: Column(
            children: [
              if (isOffline) ...[
                SizedBox(height: 12.h),
                Container(
                  key: const Key('launch_reconnecting'),
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF4E5),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    "You're offline · Reconnecting…",
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
              const Spacer(flex: 3),

              // Grey static chair circle
              const CircularChairIndicator(
                mode: ChairIndicatorMode.greyFailure,
              ),
              SizedBox(height: 28.h),

              // Title
              Text(
                isOffline ? 'No internet connection' : 'We couldn\'t load GloUp',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1A1D20),
                ),
              ),
              SizedBox(height: 8.h),

              // Subtitle
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Text(
                  isOffline
                      ? 'Check your Wi-Fi or mobile data.'
                          '${onViewBookings != null ? ' Your bookings and service PIN are still available offline.' : ''}'
                      : errorMessage ??
                          'Check your mobile data or Wi-Fi and try again. Nothing you booked is lost.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    color: const Color(0xFF4B5563),
                    height: 1.4,
                  ),
                ),
              ),
              SizedBox(height: 14.h),

              // Error Code
              Text(
                errorCode ?? 'Error GL-503 · server didn\'t respond',
                style: TextStyle(
                  fontSize: 11.5.sp,
                  color: const Color(0xFF9CA3AF),
                  fontWeight: FontWeight.w400,
                ),
              ),

              const Spacer(flex: 4),

              // Action Buttons
              LaunchActionButton(
                title: 'Try again',
                isPrimary: true,
                onPressed: onTryAgain,
              ),
              SizedBox(height: 12.h),
              LaunchActionButton(
                title: onViewBookings != null
                    ? 'View my bookings'
                    : 'Open network settings',
                isPrimary: false,
                onPressed: onViewBookings ?? onOpenNetworkSettings,
              ),
              SizedBox(height: 16.h),
            ],
          ),
        ),
      ),
    );
  }
}

