import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/features/home/domain/entities/home_entity.dart';
import 'package:tressy/shared/widgets/hd_cached_network_image.dart';

/// Hero banner carousel (Figma 3-2): rounded cards with a peek of the next
/// card and dot indicators. Banners are image-only until the API sends text.
class HomeHeroBanner extends StatefulWidget {
  final List<CarouselBannerEntity> banners;
  final bool isLoading;
  final ValueChanged<CarouselBannerEntity>? onBannerTap;
  final Duration autoPlayInterval;

  const HomeHeroBanner({
    super.key,
    required this.banners,
    this.isLoading = false,
    this.onBannerTap,
    this.autoPlayInterval = const Duration(seconds: 4),
  });

  @override
  State<HomeHeroBanner> createState() => _HomeHeroBannerState();
}

class _HomeHeroBannerState extends State<HomeHeroBanner> {
  // Figma: 330 wide cards, 12 gap, 16 left inset. The PageView sits inside a
  // 16 left padding (374 wide), so one page is card + gap = 342.
  static const double _cardWidth = 330;
  static const double _gap = 12;
  static const double _pageFraction =
      (_cardWidth + _gap) / (HomeDesignTokens.designWidth - 16);

  final PageController _controller =
      PageController(viewportFraction: _pageFraction);
  Timer? _timer;
  Offset? _tapStart;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _startAutoPlay();
  }

  @override
  void didUpdateWidget(HomeHeroBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.banners.length != widget.banners.length) {
      _index = 0;
      if (_controller.hasClients) _controller.jumpToPage(0);
      _startAutoPlay();
    }
  }

  void _startAutoPlay() {
    _timer?.cancel();
    if (widget.banners.length < 2) return;
    _timer = Timer.periodic(widget.autoPlayInterval, (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_index + 1) % widget.banners.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final height = 184.h;
    final gutter = HomeDesignTokens.screenGutter.w;

    if (widget.isLoading && widget.banners.isEmpty) {
      return Padding(
        padding: EdgeInsets.fromLTRB(gutter, 16.h, gutter, 0),
        child: Container(
          key: const Key('hero_banner_skeleton'),
          height: height,
          decoration: BoxDecoration(
            color: isDark ? AppColors.borderDark : HomeDesignTokens.border,
            borderRadius:
                BorderRadius.circular(HomeDesignTokens.bannerRadius.r),
          ),
        ),
      );
    }

    // No banners: collapse instead of leaving an empty slot.
    if (widget.banners.isEmpty) return const SizedBox.shrink();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: 16.h),
        SizedBox(
          height: height,
          child: Padding(
            padding: EdgeInsets.only(left: gutter),
            child: PageView.builder(
              controller: _controller,
              padEnds: false,
              clipBehavior: Clip.none,
              itemCount: widget.banners.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                final banner = widget.banners[i];
                return Padding(
                  padding: EdgeInsets.only(right: _gap.w),
                  // A Listener, not onTap: touching a page that is still
                  // sliding makes the PageView take the gesture, so onTap was
                  // dropped in about a quarter of the taps.
                  child: Listener(
                    key: Key('hero_banner_$i'),
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) => _tapStart = e.position,
                    onPointerUp: (e) {
                      final start = _tapStart;
                      _tapStart = null;
                      if (start == null || widget.onBannerTap == null) return;
                      if ((e.position - start).distance <= 12) {
                        widget.onBannerTap!(banner);
                      }
                    },
                    onPointerCancel: (_) => _tapStart = null,
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceDark : Colors.white,
                        borderRadius: BorderRadius.circular(
                            HomeDesignTokens.bannerRadius.r),
                        border: Border.all(
                          color: isDark
                              ? AppColors.borderDark
                              : HomeDesignTokens.border,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                            HomeDesignTokens.bannerRadius.r),
                        child: HdCachedNetworkImage(
                          imageUrl: banner.imageUrl,
                          fit: BoxFit.contain,
                          width: double.infinity,
                          height: double.infinity,
                          errorWidget: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        // Dots row: 15 high, 10 top padding, 5 gap; active 18x5, others 5x5.
        SizedBox(
          height: 15.h,
          child: widget.banners.length > 1
              ? Padding(
                  padding: EdgeInsets.only(top: 10.h),
                  child: Row(
                    key: const Key('hero_banner_dots'),
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < widget.banners.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: i == _index ? 18.w : 5.w,
                          height: 5.h,
                          margin: EdgeInsets.symmetric(horizontal: 2.5.w),
                          decoration: BoxDecoration(
                            color: i == _index
                                ? (isDark
                                    ? AppColors.textPrimaryDark
                                    : HomeDesignTokens.textPrimary)
                                : (isDark
                                    ? AppColors.borderDark
                                    : HomeDesignTokens.dotInactive),
                            borderRadius: BorderRadius.circular(3.r),
                          ),
                        ),
                    ],
                  ),
                )
              : null,
        ),
      ],
    );
  }
}
