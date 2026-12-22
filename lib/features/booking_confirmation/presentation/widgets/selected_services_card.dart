import 'package:material_ui/material_ui.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/review_booking_summary_card.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/features/booking_confirmation/domain/utils/booking_price_calculator.dart';

class SelectedServicesCard extends StatelessWidget {
  final List<Map<String, dynamic>> services;
  final VoidCallback? onAddMore;

  const SelectedServicesCard({
    super.key,
    required this.services,
    this.onAddMore,
  });

  static final NumberFormat _inrFormat = NumberFormat('#,##,##0', 'en_IN');

  static String _formatRupees(num value) => '₹${_inrFormat.format(value.round())}';

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDarkMode ? AppColors.borderDark : const Color(0xFFEAEEF4);
    final headerColor = isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
    final titleColor = isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final strikeColor = isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF9CA3AF);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: isDarkMode
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0A0F172A),
                  blurRadius: 12,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'SERVICES (${services.length})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: headerColor,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onAddMore ?? () => Navigator.of(context).pop(),
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                  child: Text(
                    '+ Add more',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2E6FA6),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (services.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...List.generate(services.length, (index) {
              final service = services[index];
              final name = service['name'] as String? ?? 'Service';
              final price = BookingPriceCalculator.sellingPriceOf(service);
              final originalPrice = BookingPriceCalculator.listPriceOf(service);
              final hasDiscount = originalPrice > price;
              final serviceFor =
                  (service['serviceFor'] as String? ?? '').toLowerCase().trim();
              final isFemale = serviceFor.contains('female') ||
                  serviceFor.contains('women') ||
                  serviceFor == 'f';
              final isMale = !isFemale &&
                  (serviceFor.contains('male') ||
                      serviceFor == 'men' ||
                      serviceFor == 'm');
              final minutes =
                  ReviewBookingSummaryCard.totalDurationMinutes([service]);
              final iconData = isFemale
                  ? Icons.female_rounded
                  : (isMale
                      ? Icons.male_rounded
                      : Icons.people_outline_rounded);

              return Padding(
                padding: EdgeInsets.only(bottom: index == services.length - 1 ? 0 : 12),
                child: Row(
                  children: [
                    Icon(
                      iconData,
                      size: 16,
                      color: const Color(0xFF3B82F6),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: titleColor,
                            ),
                          ),
                          if (minutes > 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              '$minutes min',
                              style: TextStyle(
                                fontSize: 12,
                                color: strikeColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (hasDiscount) ...[
                      Text(
                        _formatRupees(originalPrice),
                        style: TextStyle(
                          fontSize: 13,
                          color: strikeColor,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      _formatRupees(price),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
