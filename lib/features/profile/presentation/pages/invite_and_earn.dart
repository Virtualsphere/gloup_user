import 'dart:ui';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_icons.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/features/widgets/custom_button.dart';
import 'package:tressy/features/widgets/custom_text_field.dart';
import 'package:tressy/features/widgets/profile_appbar.dart';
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
    final isDarkMode = context.theme.brightness == Brightness.dark;
    return Scaffold(
            appBar: ProfileAppBar(
                title: "Invite & Earn",
                centerTitle: false,
                onBack: () {
                  Navigator.of(context).pop();
                }),
            body: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.all(15),
                      children: [
                        SvgPicture.asset(AppIcons.inviteAndEarn),
                        SizedBox(
                          height: 10.0,
                        ),
                        RichText(
                          textAlign: TextAlign.center,
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text:
                                    'Invite your friends and both of you get exclusive salon discounts up to ',
                                style: GoogleFonts.bodoniModa(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: isDarkMode
                                      ? AppColors.white
                                      : AppColors.primary,
                                ),
                              ),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    SvgPicture.asset(
                                      AppIcons.rupeeNormal,
                                      height: 16,
                                      width: 16,
                                      colorFilter: ColorFilter.mode(
                                        isDarkMode
                                            ? AppColors.white
                                            : AppColors.primary,
                                        BlendMode.srcIn,
                                      ),
                                    ),
                                    Text(
                                      '199!',
                                      style: context.textTheme.labelLarge
                                          ?.copyWith(
                                        color: isDarkMode
                                            ? AppColors.white
                                            : AppColors.primary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextSpan(
                                text:
                                    ' Because good hair days are better together.',
                                style: GoogleFonts.bodoniModa(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: isDarkMode
                                      ? AppColors.white
                                      : AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 20),
                        Text(
                          'Share your code',
                          style: context.textTheme.labelLarge?.copyWith(
                            color: isDarkMode
                                ? AppColors.white
                                : AppColors.primary,
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        SizedBox(height: 15),
                        Container(
                          height: 56,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: DottedBorderContainer(
                            borderColor:
                                isDarkMode ? AppColors.white : AppColors.black,
                            child: Padding(
                              padding: EdgeInsets.only(left: 15, right: 5),
                              child: Row(
                                children: [
                                  Text(
                                    shareCode.isNotEmpty
                                        ? shareCode
                                        : (_loadingCode
                                            ? 'Loading...'
                                            : 'Code unavailable'),
                                    style:
                                        context.textTheme.labelLarge?.copyWith(
                                      color: isDarkMode
                                          ? AppColors.white
                                          : AppColors.primary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  Spacer(),
                                  IconButton(
                                    onPressed: shareCode.isEmpty
                                        ? null
                                        : () async {
                                            await Clipboard.setData(
                                              ClipboardData(text: shareCode),
                                            );
                                            if (context.mounted) {
                                              CustomToast.showSuccess(
                                                context,
                                                'Referral code copied',
                                              );
                                            }
                                          },
                                    icon: SvgPicture.asset(
                                      AppIcons.copy,
                                      colorFilter: ColorFilter.mode(
                                        isDarkMode
                                            ? AppColors.white
                                            : AppColors.black,
                                        BlendMode.srcIn,
                                      ),
                                    ),
                                  )
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 30),
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color:
                                isDarkMode ? AppColors.black : AppColors.white,
                          ),
                          padding: EdgeInsets.all(10),
                          child: Form(
                            key: referralFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Enter your friend’s referral code below',
                                  style: context.textTheme.labelLarge?.copyWith(
                                    color: isDarkMode
                                        ? AppColors.white
                                        : AppColors.primary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                SizedBox(height: 20),
                                CustomTextField(
                                  controller: referralCodeController,
                                  hintText: 'e.g. SALON123',
                                  inputType: TextInputType.text,
                                  inputAction: TextInputAction.done,
                                  validator: (value) {
                                    if (value!.isEmpty) {
                                      return 'Please enter referral code';
                                    }
                                    return null;
                                  },
                                ),
                                SizedBox(height: 20),
                                CustomOutlineButton(
                                  title: _claiming ? 'Applying...' : 'Apply & Claim',
                                  onTap: () {
                                    if (!_claiming) _claimReferralCode();
                                  },
                                )
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 15, vertical: 10),
                    child: PrimaryButton(
                      text: 'Invite Friends',
                      isLoading: false,
                      onPressed: () {
                        SharePlus.instance.share(
                          ShareParams(text: _shareInviteMessage()),
                        );
                      },
                    ),
                  )
                ],
              ),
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
