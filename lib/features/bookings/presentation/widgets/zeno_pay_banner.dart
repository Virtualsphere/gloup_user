import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// "Zeno Pay on GloUp. Double the cashback." promo shown above the upcoming
/// bookings (Figma 22: 358 x 330, radius 22). Drawn in code so it needs no
/// uploaded artwork; every size below is the Figma size scaled by width / 358.
class ZenoPayBanner extends StatelessWidget {
  final VoidCallback onKnowMore;

  const ZenoPayBanner({super.key, required this.onKnowMore});

  static const _navy = Color(0xFF0E0F13);
  static const _blue = Color(0xFF5A83EE);
  static const double _designWidth = 358;
  static const double _designHeight = 330;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final s = constraints.maxWidth / _designWidth;
          return Container(
            key: const Key('zeno_pay_banner'),
            height: _designHeight * s,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22 * s),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_navy, _navy, _blue],
                stops: [0, 0.42, 1],
              ),
            ),
            child: Stack(
              children: [
                // Big "2×": solid, so it reads clearly (it was a faint 14% white).
                Positioned(
                  left: 14 * s,
                  top: 62 * s,
                  child: Text(
                    '2×',
                    key: const Key('zeno_2x'),
                    style: GoogleFonts.inter(
                      fontSize: 190 * s,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFFF1F2F5),
                    ),
                  ),
                ),
                // Tilted phone with a QR code and the "Scan & pay" pill.
                Positioned(
                  left: 118 * s,
                  top: 36 * s,
                  child: Transform.rotate(
                    angle: 8 * math.pi / 180,
                    child: Container(
                      width: 122 * s,
                      height: 220 * s,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A2C34),
                        borderRadius: BorderRadius.circular(26 * s),
                        border: Border.all(
                          color: const Color(0xFF1B1D23),
                          width: 4 * s,
                        ),
                      ),
                      child: Column(
                        children: [
                          SizedBox(height: 14 * s),
                          Container(
                            width: 50 * s,
                            height: 6 * s,
                            decoration: BoxDecoration(
                              color: const Color(0xFF3A3D47),
                              borderRadius: BorderRadius.circular(3 * s),
                            ),
                          ),
                          SizedBox(height: 22 * s),
                          Container(
                            width: 84 * s,
                            height: 84 * s,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12 * s),
                            ),
                            child: Icon(Icons.qr_code_2_rounded,
                                size: 70 * s, color: Colors.black),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 128 * s,
                  top: 232 * s,
                  child: Transform.rotate(
                    angle: -8 * math.pi / 180,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 14 * s, vertical: 5 * s),
                      decoration: BoxDecoration(
                        color: const Color(0xFF5B8CFF),
                        borderRadius: BorderRadius.circular(14 * s),
                      ),
                      child: Text(
                        'Scan & pay',
                        style: GoogleFonts.inter(
                          fontSize: 12 * s,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 18 * s,
                  child: Text(
                    'ZENO PAY ON GLOUP. DOUBLE THE CASHBACK.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 12.5 * s,
                      letterSpacing: 1.0 * s,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                // Ad label (was missing).
                Positioned(
                  right: 16 * s,
                  top: 48 * s,
                  child: Text(
                    'Ad',
                    key: const Key('zeno_ad_label'),
                    style: GoogleFonts.inter(
                      fontSize: 12 * s,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF8A8F9A),
                    ),
                  ),
                ),
                Positioned(
                  left: 16 * s,
                  right: 16 * s,
                  bottom: 14 * s,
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
                                fontSize: 13.5 * s,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 2 * s),
                            Text(
                              '2× cashback up to ₹100 · T&C apply',
                              style: GoogleFonts.inter(
                                fontSize: 11 * s,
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
                          padding: EdgeInsets.symmetric(
                              horizontal: 16 * s, vertical: 10 * s),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22 * s),
                          ),
                          child: Text(
                            'Know more',
                            style: GoogleFonts.inter(
                              fontSize: 13 * s,
                              fontWeight: FontWeight.w800,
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
        },
      ),
    );
  }
}
