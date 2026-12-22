import 'dart:ui';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/features/widgets/custom_button.dart';
import 'package:tressy/features/widgets/custom_text_field.dart';
import 'package:tressy/features/profile/presentation/widgets/account_ui_components.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';
import 'package:tressy/shared/widgets/primary_button.dart';

class InviteAndEarn extends StatefulWidget {
  final String? initialInviteCode;

  const InviteAndEarn({super.key, this.initialInviteCode});

  @override
  State<InviteAndEarn> createState() => _InviteAndEarnState();
}

class _InviteAndEarnState extends State<InviteAndEarn> {
  late TextEditingController referralCodeController;
  final GlobalKey<FormState> referralFormKey = GlobalKey<FormState>();
  String shareCode = '';
  bool _loadingCode = false;
  bool _claiming = false;

  @override
  void initState() {
    super.initState();
    referralCodeController = TextEditingController();
    shareCode = widget.initialInviteCode?.trim() ?? '';
    if (shareCode.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _resolveInviteCode());
    }
  }

  Future<void> _resolveInviteCode() async {
    if (!mounted) return;
    try {
      final profileState = context.read<ProfileBloc?>()?.state;
      final fromProfile = switch (profileState) {
        ProfileLoaded(:final profile) => profile.invitedCode.trim(),
        ProfileUpdating(:final profile) => profile.invitedCode.trim(),
        ProfileUpdateSuccess(:final profile) => profile.invitedCode.trim(),
        ProfileUpdateFailure(:final profile) => profile.invitedCode.trim(),
        _ => '',
      };
      if (fromProfile.isNotEmpty) {
        setState(() => shareCode = fromProfile);
        return;
      }
    } catch (_) {}

    if (!sl.isRegistered<DioClient>()) return;
    setState(() => _loadingCode = true);
    try {
      final resp = await sl<DioClient>().post(ApiRoutes.getInvitedCode);
      final body = resp.data;
      String code = '';
      if (body is Map) {
        final inner = body['data'];
        if (inner is Map && inner['invited_code'] != null) {
          code = inner['invited_code'].toString().trim();
        } else if (body['invited_code'] != null) {
          code = body['invited_code'].toString().trim();
        }
      }
      if (mounted && code.isNotEmpty) {
        setState(() => shareCode = code);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingCode = false);
    }
  }

  Future<void> _claimReferralCode() async {
    if (_claiming) return;
    if (!(referralFormKey.currentState?.validate() ?? false)) return;
    final code = referralCodeController.text.trim();
    if (shareCode.isNotEmpty &&
        code.toLowerCase() == shareCode.toLowerCase()) {
      CustomToast.showError(context, 'You cannot use your own referral code.');
      return;
    }
    if (!sl.isRegistered<DioClient>()) return;
    setState(() => _claiming = true);
    try {
      final resp = await sl<DioClient>().post(
        ApiRoutes.verifyInviteCode,
        data: {'invite_code': code},
      );
      if (!mounted) return;
      final body = resp.data;
      final ok = resp.statusCode == 200 &&
          (body is! Map || body['success'] == true || body['status'] == 200);
      if (ok) {
        final msg = (body is Map && body['data'] is String)
            ? body['data'] as String
            : 'Referral code applied successfully!';
        CustomToast.showSuccess(context, msg);
        referralCodeController.clear();
        try {
          context.read<ProfileBloc?>()?.add(const GetProfileEvent());
        } catch (_) {}
      } else {
        final msg = (body is Map ? body['message']?.toString() : null) ??
            'Invalid referral code.';
        CustomToast.showError(context, msg);
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      final msg = (data is Map ? data['message']?.toString() : null) ??
          'Could not verify referral code. Please check and try again.';
      CustomToast.showError(context, msg);
    } catch (_) {
      if (mounted) {
        CustomToast.showError(
            context, 'Could not verify referral code. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  String _shareInviteMessage() {
    if (shareCode.isNotEmpty) {
      return 'Book salon services effortlessly on GloUp! Use my referral code $shareCode to unlock rewards when you join: https://gloup.in';
    }
    return 'Book salon services effortlessly on GloUp! Download now: https://gloup.in';
  }

  @override
  void dispose() {
    referralCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.theme.brightness == Brightness.dark;
    final titleColor =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final mutedColor =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;

    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : AccountTokens.pageBg,
      body: Column(
        children: [
          const AccountTopBar(title: 'Invite & Earn'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              children: [
                // Hero: one amount, one font.
                Container(
                  key: const Key('invite_hero'),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AccountTokens.darkCard,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Invite friends, earn ₹100',
                              style: GoogleFonts.inter(
                                fontSize: 20,
                                height: 1.25,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'You and your friend both get salon rewards when they book their first visit.',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                height: 1.4,
                                color: const Color(0xFFB8BDC4),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 56,
                        height: 56,
                        decoration: const BoxDecoration(
                          color: AccountTokens.darkAccentCircle,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.card_giftcard_rounded,
                            color: Colors.white, size: 28),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                const AccountSectionOverline('Your code'),
                AccountGroupedCard(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: _loadingCode
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : Text(
                                    shareCode.isEmpty ? '—' : shareCode,
                                    key: const Key('invite_code'),
                                    style: GoogleFonts.inter(
                                      fontSize: 20,
                                      letterSpacing: 1.2,
                                      fontWeight: FontWeight.w800,
                                      color: titleColor,
                                    ),
                                  ),
                          ),
                          TextButton.icon(
                            key: const Key('invite_copy'),
                            onPressed: shareCode.isEmpty
                                ? null
                                : () async {
                                    await Clipboard.setData(
                                        ClipboardData(text: shareCode));
                                    if (!context.mounted) return;
                                    CustomToast.showSuccess(
                                        context, 'Code copied');
                                  },
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('Copy'),
                            style: TextButton.styleFrom(
                              foregroundColor: AccountTokens.linkBlue,
                              textStyle: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const AccountSectionOverline('Got a friend’s code?'),
                AccountGroupedCard(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Form(
                        key: referralFormKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Enter it below to claim your reward.',
                              style: TextStyle(fontSize: 13, color: mutedColor),
                            ),
                            const SizedBox(height: 12),
                            CustomTextField(
                              controller: referralCodeController,
                              hintText: 'e.g. SALON123',
                              inputType: TextInputType.text,
                              inputAction: TextInputAction.done,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Please enter referral code';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CustomOutlineButton(
                              title: _claiming ? 'Applying...' : 'Apply & Claim',
                              onTap: () {
                                if (!_claiming) _claimReferralCode();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            color: isDark ? AppColors.surfaceDark : Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: SafeArea(
              top: false,
              child: PrimaryButton(
                text: 'Invite Friends',
                isLoading: false,
                onPressed: () {
                  SharePlus.instance.share(
                    ShareParams(text: _shareInviteMessage()),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DottedBorderContainer extends StatelessWidget {
  final Widget child;
  final double dashLength;
  final double dashSpace;
  final Color borderColor;
  final BorderRadius borderRadius;

  const DottedBorderContainer({
    super.key,
    required this.child,
    this.dashLength = 4,
    this.dashSpace = 2,
    this.borderColor = AppColors.textDisabled,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: DottedBorderPainter(
        dashLength: dashLength,
        dashSpace: dashSpace,
        borderColor: borderColor,
        borderRadius: borderRadius,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: child,
      ),
    );
  }
}

class DottedBorderPainter extends CustomPainter {
  final double dashLength;
  final double dashSpace;
  final Color borderColor;
  final BorderRadius borderRadius;

  DottedBorderPainter({
    required this.dashLength,
    required this.dashSpace,
    required this.borderColor,
    required this.borderRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = borderColor
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    final outerRect = Offset.zero & size;
    final rrect = borderRadius.toRRect(outerRect);
    final path = Path()..addRRect(rrect);

    final dashPath = _createDashedPath(path, dashLength, dashSpace);
    canvas.drawPath(dashPath, paint);
  }

  Path _createDashedPath(Path source, double dashLength, double dashSpace) {
    final Path dashedPath = Path();
    double distance = 0.0;

    for (final PathMetric metric in source.computeMetrics()) {
      while (distance < metric.length) {
        final double end = distance + dashLength;
        dashedPath.addPath(
          metric.extractPath(distance, end.clamp(0.0, metric.length)),
          Offset.zero,
        );
        distance += dashLength + dashSpace;
      }
    }
    return dashedPath;
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}
