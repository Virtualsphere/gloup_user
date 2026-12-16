import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// "Zeno Pay on GloUp. Double the cashback." promo shown above the upcoming
/// bookings (Figma 22). Drawn in code so it needs no uploaded artwork.
class ZenoPayBanner extends StatelessWidget {
  final VoidCallback onKnowMore;

  const ZenoPayBanner({super.key, required this.onKnowMore});

  static const _navy = Color(0xFF0E1726);
  static const _blue = Color(0xFF2F6BFF);

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('zeno_pay_banner'),
      height: 170,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_navy, Color(0xFF1B2F63), _blue],
          stops: [0, 0.55, 1],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -6,
            top: -14,
            child: Text(
              '2x',
              style: GoogleFonts.inter(
                fontSize: 120,
                height: 1,
                fontWeight: FontWeight.w800,
                color: Colors.white.withValues(alpha: 0.14),
              ),
            ),
          ),
          Positioned(
            right: 34,
            top: 18,
            child: Container(
              width: 74,
              height: 110,
              decoration: BoxDecoration(
                color: _navy,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white24, width: 2),
              ),
              child: const Icon(Icons.qr_code_2_rounded,
                  size: 52, color: Colors.white),
            ),
          ),
          Positioned(
            left: 16,
            top: 14,
            child: Text(
              'ZENO PAY ON GLOUP. DOUBLE THE CASHBACK.',
              style: GoogleFonts.inter(
                fontSize: 9.5,
                letterSpacing: 0.8,
                fontWeight: FontWeight.w700,
                color: Colors.white70,
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Pay at the salon with Zeno Pay',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '2x cashback up to ₹100 · T&C apply',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  key: const Key('zeno_know_more'),
                  onTap: onKnowMore,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      'Know more',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _navy,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
