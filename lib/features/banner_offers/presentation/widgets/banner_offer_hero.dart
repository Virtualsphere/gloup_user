import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/banner_offers/domain/entities/banner_offer_entity.dart';
import 'package:tressy/shared/widgets/hd_cached_network_image.dart';

/// Dark navy hero header + tilted 3-photo collage + live countdown + overlapping
/// white 3-column perk strip matching Figma `node-id=2268-245`.
class BannerOfferHero extends StatefulWidget {
  const BannerOfferHero({
    super.key,
    required this.campaign,
    required this.onBack,
    required this.onShare,
  });

  final BannerCampaignEntity campaign;
  final VoidCallback onBack;
  final VoidCallback onShare;

  @override
  State<BannerOfferHero> createState() => _BannerOfferHeroState();
}

class _BannerOfferHeroState extends State<BannerOfferHero> {
  Timer? _countdownTimer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = _computeRemaining();
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (!mounted) return;
        setState(() => _remaining = _computeRemaining());
      },
    );
  }

  @override
  void didUpdateWidget(covariant BannerOfferHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.campaign.endsAt != widget.campaign.endsAt) {
      _remaining = _computeRemaining();
    }
  }

  Duration _computeRemaining() {
    final diff = widget.campaign.endsAt.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.campaign;
    final int days = _remaining.inDays;
    final int hours = _remaining.inHours.remainder(24);
    final int minutes = _remaining.inMinutes.remainder(60);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0E1726),
                Color(0xFF172436),
                Color(0xFF233247),
              ],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -10.h,
                right: -60.w,
                child: Container(
                  // Figma: a soft blue-white glow behind the photos, much
                  // stronger than the faint one this used to be.
                  width: 340.w,
                  height: 340.w,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Color(0xA67DB8FF),
                        Color(0x5593C5FD),
                        Color(0x00172436),
                      ],
                      stops: [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 18.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _CircleActionBtn(
                            key: const Key('banner_back_btn'),
                            icon: Icons.arrow_back_ios_new_rounded,
                            onTap: widget.onBack,
                          ),
                          _CircleActionBtn(
                            key: const Key('banner_share_btn'),
                            icon: Icons.share_outlined,
                            onTap: widget.onShare,
                          ),
                        ],
                      ),
                      SizedBox(height: 14.h),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.eyebrow,
                                  style: GoogleFonts.inter(
                                    fontSize: 10.5.sp,
                                    letterSpacing: 1.1,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF93C5FD),
                                  ),
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  c.headlinePrefix,
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5.sp,
                                    color: const Color(0xFFCBD5E1),
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                SizedBox(height: 4.h),
                                _HeroPriceText(label: c.heroPriceLabel),
                                SizedBox(height: 8.h),
                                Text(
                                  c.subtitle,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5.sp,
                                    height: 1.4,
                                    color: const Color(0xFFCBD5E1),
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: 14.w),
                          _PhotoCollage(images: c.collageImages),
                        ],
                      ),
                      SizedBox(height: 18.h),
                      Row(
                        children: [
                          Text(
                            'Offer\nends in',
                            style: GoogleFonts.inter(
                              fontSize: 10.5.sp,
                              height: 1.25,
                              color: const Color(0xFF94A3B8),
                            ),
                          ),
                          SizedBox(width: 14.w),
                          _CountdownBox(
                            value: days.toString().padLeft(2, '0'),
                            unit: 'DAYS',
                          ),
                          _CountdownColon(),
                          _CountdownBox(
                            value: hours.toString().padLeft(2, '0'),
                            unit: 'HRS',
                          ),
                          _CountdownColon(),
                          _CountdownBox(
                            value: minutes.toString().padLeft(2, '0'),
                            unit: 'MIN',
                          ),
                          if (c.tillLabel.isNotEmpty)
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Padding(
                                  padding: EdgeInsets.only(left: 6.w),
                                  child: Text(
                                    c.tillLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 10.5.sp,
                                      color: const Color(0xFF94A3B8),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            const Spacer(),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (c.perks.isNotEmpty)
          Stack(
            children: [
              Positioned.fill(
                child: Column(
                  children: [
                    Container(
                      height: 36.h,
                      color: const Color(0xFF1B293C),
                    ),
                    Expanded(
                      child: Container(color: HomeDesignTokens.pageBackground),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: Container(
                  key: const Key('banner_perk_strip'),
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 14.h,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.r),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 16,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (int i = 0; i < c.perks.length; i++) ...[
                          if (i > 0)
                            Container(
                              width: 1,
                              margin: EdgeInsets.symmetric(horizontal: 6.w),
                              color: HomeDesignTokens.border,
                            ),
                          Expanded(child: _PerkTile(perk: c.perks[i])),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _CircleActionBtn extends StatelessWidget {
  const _CircleActionBtn({
    super.key,
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 36.w,
          height: 36.w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.2),
            ),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 17.w, color: Colors.white),
        ),
      ),
    );
  }
}

class _HeroPriceText extends StatelessWidget {
  const _HeroPriceText({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final trimmed = label.trim();
    if (trimmed.startsWith('₹') && trimmed.length > 1) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 6.h),
            child: Text(
              '₹',
              style: GoogleFonts.inter(
                fontSize: 26.sp,
                height: 1,
                fontWeight: FontWeight.w500,
                color: const Color(0xFFE2E8F0),
              ),
            ),
          ),
          SizedBox(width: 2.w),
          Text(
            trimmed.substring(1),
            style: GoogleFonts.inter(
              fontSize: 58.sp,
              height: 0.96,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      );
    }

    return Text(
      trimmed,
      style: GoogleFonts.inter(
        fontSize: 44.sp,
        height: 1.0,
        fontWeight: FontWeight.w800,
        color: Colors.white,
      ),
    );
  }
}

class _PhotoCollage extends StatelessWidget {
  const _PhotoCollage({required this.images});

  final List<String> images;

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) return const SizedBox.shrink();
    final String img1 = images[0];
    final String img2 = images.length > 1 ? images[1] : img1;
    final String img3 = images.length > 2 ? images[2] : img1;

    return SizedBox(
      width: 196.w,
      height: 230.h,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 0,
            left: 0,
            child: Transform.rotate(
              angle: -0.12,
              child: _CollageFrame(url: img1, size: 112.w),
            ),
          ),
          Positioned(
            top: 12.h,
            right: 0,
            child: Transform.rotate(
              angle: 0.11,
              child: _CollageFrame(url: img2, size: 112.w),
            ),
          ),
          Positioned(
            bottom: 0,
            child: _CollageFrame(url: img3, size: 128.w),
          ),
        ],
      ),
    );
  }
}

class _CollageFrame extends StatelessWidget {
  const _CollageFrame({
    required this.url,
    required this.size,
  });

  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11.5.r),
        child: HdCachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => ColoredBox(
            color: const Color(0xFF334155),
            child: Icon(Icons.spa_outlined, color: Colors.white54, size: 22.w),
          ),
        ),
      ),
    );
  }
}

class _CountdownBox extends StatelessWidget {
  const _CountdownBox({
    required this.value,
    required this.unit,
  });

  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 37.w,
      height: 39.w,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 13.5.sp,
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          Text(
            unit,
            style: GoogleFonts.inter(
              fontSize: 8.sp,
              height: 1.1,
              letterSpacing: 0.3,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountdownColon extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 10.w),
      child: Text(
        ':',
        style: GoogleFonts.inter(
          fontSize: 13.sp,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF94A3B8),
        ),
      ),
    );
  }
}

class _PerkTile extends StatelessWidget {
  const _PerkTile({required this.perk});

  final CampaignPerkEntity perk;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          perk.title,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 17.sp,
            fontWeight: FontWeight.w800,
            color: perk.isAccent
                ? HomeDesignTokens.accentBlue
                : HomeDesignTokens.textPrimary,
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          perk.subtitle,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 11.sp,
            height: 1.28,
            color: HomeDesignTokens.textSecondary,
          ),
        ),
      ],
    );
  }
}
