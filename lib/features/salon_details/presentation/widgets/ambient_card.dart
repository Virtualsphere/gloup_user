import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/core/utils/image_url_resolver.dart';

class AmbientCard extends StatelessWidget {
  final String icon;
  final String label;

  const AmbientCard({
    super.key,
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.theme.brightness == Brightness.dark;
    
    final trimmedIcon = icon.trim();
    final isRemoteOrAsset = trimmedIcon.startsWith('http') ||
        trimmedIcon.startsWith('/') ||
        trimmedIcon.contains('.');
    final String fullIconUrl = trimmedIcon.startsWith('http')
        ? trimmedIcon
        : (isRemoteOrAsset
            ? ImageUrlResolver.resolveCdnAsset(
                path: trimmedIcon,
                imageBaseUrl: ApiRoutes.imageBaseUrl,
              )
            : '');

    final bool isSvg = trimmedIcon.toLowerCase().endsWith('.svg');
    final iconColor =
        isDarkMode ? AppColors.textPrimaryDark : HomeDesignTokens.textPrimary;

    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: isDarkMode ? null : HomeDesignTokens.cardShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: !isRemoteOrAsset || fullIconUrl.isEmpty
                ? Icon(
                    _iconForAmenity('$trimmedIcon $label'),
                    size: 16,
                    color: iconColor,
                  )
                : isSvg
                    ? SvgPicture.network(
                        fullIconUrl,
                        colorFilter: ColorFilter.mode(
                          iconColor,
                          BlendMode.srcIn,
                        ),
                        placeholderBuilder: (BuildContext context) => Icon(
                          _iconForAmenity('$trimmedIcon $label'),
                          size: 16,
                          color: iconColor,
                        ),
                      )
                    : CachedNetworkImage(
                        imageUrl: fullIconUrl,
                        color: iconColor,
                        placeholder: (context, url) => Icon(
                          _iconForAmenity('$trimmedIcon $label'),
                          size: 16,
                          color: iconColor,
                        ),
                        errorWidget: (context, url, error) => Icon(
                          _iconForAmenity('$trimmedIcon $label'),
                          size: 16,
                          color: iconColor,
                        ),
                      ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: iconColor,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 16 / 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static IconData _iconForAmenity(String hint) {
    final s = hint.toLowerCase();
    if (s.contains('wifi') || s.contains('wi-fi')) return Icons.wifi_rounded;
    if (s.contains('air') || s.contains('ac') || s.contains('condition')) {
      return Icons.ac_unit_rounded;
    }
    if (s.contains('park')) return Icons.local_parking_outlined;
    if (s.contains('sanit') || s.contains('shield') || s.contains('tool')) {
      return Icons.verified_user_outlined;
    }
    if (s.contains('lounge') || s.contains('sofa') || s.contains('wait')) {
      return Icons.weekend_outlined;
    }
    if (s.contains('card') || s.contains('upi')) {
      return Icons.credit_card_outlined;
    }
    if (s.contains('beverage') ||
        s.contains('bevarage') ||
        s.contains('coffee') ||
        s.contains('tea')) {
      return Icons.local_cafe_outlined;
    }
    if (s.contains('water')) return Icons.water_drop_outlined;
    if (s.contains('music')) return Icons.music_note_rounded;
    if (s.contains('washrom') || s.contains('washroom') || s.contains('toilet')) {
      return Icons.wc_rounded;
    }
    if (s.contains('wallet')) return Icons.account_balance_wallet_outlined;
    if (s.contains('payment')) return Icons.payments_outlined;
    if (s.contains('wheelchair')) return Icons.accessible_rounded;
    if (s.contains('tv') || s.contains('television')) return Icons.tv_rounded;
    if (s.contains('home')) return Icons.home_outlined;
    return Icons.check_circle_outline_rounded;
  }
}
