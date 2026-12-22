import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/shared/extensions/string_extensions.dart';
import 'package:tressy/features/booking_confirmation/domain/utils/booking_price_calculator.dart';

/// Bottom sheet allowing the user to add or remove additional services from the salon
/// directly within Review & Confirm without losing their chosen slot.
Future<List<Map<String, dynamic>>?> showAddMoreServicesSheet(
  BuildContext context, {
  required List<Map<String, dynamic>> allServices,
  required List<Map<String, dynamic>> baseSelectedServices,
  required List<Map<String, dynamic>> addedServices,
}) {
  return showModalBottomSheet<List<Map<String, dynamic>>>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) => _AddMoreServicesContent(
      allServices: allServices,
      baseSelectedServices: baseSelectedServices,
      addedServices: addedServices,
    ),
  );
}

class _AddMoreServicesContent extends StatefulWidget {
  final List<Map<String, dynamic>> allServices;
  final List<Map<String, dynamic>> baseSelectedServices;
  final List<Map<String, dynamic>> addedServices;

  const _AddMoreServicesContent({
    required this.allServices,
    required this.baseSelectedServices,
    required this.addedServices,
  });

  @override
  State<_AddMoreServicesContent> createState() => _AddMoreServicesContentState();
}

class _AddMoreServicesContentState extends State<_AddMoreServicesContent> {
  static final NumberFormat _inrFormat = NumberFormat('#,##,##0', 'en_IN');

  late List<Map<String, dynamic>> _currentAdded;

  @override
  void initState() {
    super.initState();
    _currentAdded = widget.addedServices.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  dynamic _serviceKey(Map<String, dynamic> service) => service['id'] ?? service['name'];

  bool _isBaseSelected(Map<String, dynamic> service) {
    final key = _serviceKey(service);
    return widget.baseSelectedServices.any((s) => _serviceKey(s) == key);
  }

  bool _isAdded(Map<String, dynamic> service) {
    final key = _serviceKey(service);
    return _currentAdded.any((s) => _serviceKey(s) == key);
  }

  void _toggleAdded(Map<String, dynamic> service) {
    final key = _serviceKey(service);
    setState(() {
      if (_isAdded(service)) {
        _currentAdded.removeWhere((s) => _serviceKey(s) == key);
      } else {
        final price = BookingPriceCalculator.sellingPriceOf(service);
        final listPrice = BookingPriceCalculator.listPriceOf(service);
        _currentAdded.add({
          'id': service['id'],
          'name': service['name'],
          'price': price,
          'originalPrice': listPrice > price ? listPrice : null,
          'duration': service['duration'],
          'discountPercentage': service['discountPercentage'],
          'isPopular': service['isPopular'] ?? false,
          'serviceFor': service['serviceFor'],
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final primaryText = isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final mutedText = isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
    final borderColor = isDarkMode ? AppColors.borderDark : const Color(0xFFE5E9F0);

    final optionalServices = widget.allServices.where((s) => !_isBaseSelected(s)).toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                decoration: BoxDecoration(
                  color: isDarkMode ? AppColors.borderDark : const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add more services',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context, _currentAdded),
                    icon: Icon(Icons.close, color: primaryText, size: 22),
                  ),
                ],
              ),
            ),
            if (optionalServices.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'All salon services are already in your booking.',
                    style: TextStyle(fontSize: 14, color: mutedText),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  itemCount: optionalServices.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final service = optionalServices[index];
                    final name = service['name'] as String? ?? 'Service';
                    final duration = (service['duration'] as String?) ?? '';
                    final price = BookingPriceCalculator.sellingPriceOf(service);
                    final listPrice = BookingPriceCalculator.listPriceOf(service);
                    final hasDiscount = listPrice > price;
                    final isSelected = _isAdded(service);

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isDarkMode ? const Color(0xFF172536) : const Color(0xFFEAF2FC))
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected ? const Color(0xFF93C5FD) : borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: primaryText,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Text(
                                      '₹${_inrFormat.format(price.round())}',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: primaryText,
                                      ),
                                    ),
                                    if (hasDiscount) ...[
                                      const SizedBox(width: 6),
                                      Text(
                                        '₹${_inrFormat.format(listPrice.round())}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: mutedText,
                                          decoration: TextDecoration.lineThrough,
                                        ),
                                      ),
                                    ],
                                    if (duration.isNotEmpty) ...[
                                      Text(
                                        ' · ${duration.formattedDuration}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: mutedText,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          TextButton(
                            onPressed: () => _toggleAdded(service),
                            style: TextButton.styleFrom(
                              backgroundColor: isSelected
                                  ? const Color(0xFF262A30)
                                  : Colors.white,
                              foregroundColor: isSelected
                                  ? Colors.white
                                  : const Color(0xFF2E6FA6),
                              side: isSelected
                                  ? BorderSide.none
                                  : const BorderSide(color: Color(0xFF93C5FD)),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              isSelected ? 'Added' : '+ Add',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, _currentAdded),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF262A30),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
