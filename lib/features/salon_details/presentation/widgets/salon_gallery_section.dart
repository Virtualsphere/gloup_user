import 'package:cached_network_image/cached_network_image.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/salon_detail_design_tokens.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';

class SalonGallerySection extends StatelessWidget {
  final double carouselHeight;
  final bool isDarkMode;
  final bool isFullyExpanded;
  final SalonDetailEntity salonDetail;
  final int currentImageIndex;
  final ValueChanged<int> onImageChanged;

  const SalonGallerySection({
    super.key,
    required this.carouselHeight,
    required this.isDarkMode,
    required this.isFullyExpanded,
    required this.salonDetail,
    required this.currentImageIndex,
    required this.onImageChanged,
  });

  @override
  Widget build(BuildContext context) {
    return _buildCarousel();
  }

  Widget _buildCarousel() {
    final images = salonDetail.images;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: -SalonDetailDesignTokens.infoSheetTopRadius,
          child: CarouselSlider(
            options: CarouselOptions(
              height: double.infinity,
              viewportFraction: 1.0,
              enableInfiniteScroll: images.length > 1,
              autoPlay: images.length > 1,
              autoPlayInterval: const Duration(seconds: 3),
              autoPlayAnimationDuration: const Duration(milliseconds: 800),
              onPageChanged: (index, reason) => onImageChanged(index),
            ),
            items: images.map((imageUrl) {
              return Builder(
                builder: (BuildContext context) {
                  return SizedBox(
                    width: double.infinity,
                    child: Stack(
                      children: [
                        Positioned(
                          top: 0,
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            memCacheWidth: 800,
                            memCacheHeight: 800,
                            errorWidget: (context, url, error) {
                              final isDark = Theme.of(context).brightness ==
                                  Brightness.dark;
                              final placeholderColor = isDark
                                  ? AppColors.primaryDarkTheme
                                  : AppColors.primary;
                              return Container(
                                color:
                                    placeholderColor.withValues(alpha: 0.1),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.content_cut,
                                      color: placeholderColor
                                          .withValues(alpha: 0.3),
                                      size: 48,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Image not available',
                                      style:
                                          context.textTheme.bodySmall?.copyWith(
                                        color: placeholderColor
                                            .withValues(alpha: 0.4),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            }).toList(),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: -SalonDetailDesignTokens.infoSheetTopRadius,
          child: IgnorePointer(
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: SalonDetailDesignTokens.carouselGradient,
              ),
            ),
          ),
        ),
        if (isFullyExpanded && images.isNotEmpty)
          Positioned(
            bottom: 28,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: images.take(6).toList().asMap().entries.map((entry) {
                    final isActive = currentImageIndex == entry.key;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: isActive ? 22 : 7,
                      height: 7,
                      margin: const EdgeInsets.only(right: 5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        color: isActive
                            ? SalonDetailDesignTokens.dotActive
                            : SalonDetailDesignTokens.dotTrack,
                      ),
                    );
                  }).toList(),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.photo_library_outlined,
                        size: 13,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${currentImageIndex + 1} / ${images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
