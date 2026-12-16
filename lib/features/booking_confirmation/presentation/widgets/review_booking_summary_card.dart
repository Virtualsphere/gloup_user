import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';

/// Booking summary card matching Figma node 11-2:
/// salon thumbnail + name + location/rating subtitle, hairline divider,
/// calendar icon box + formatted date/time + duration/stylist + "Change" action.
class ReviewBookingSummaryCard extends StatelessWidget {
  final String salonName;
  final String? salonImage;
  final String? address;
  final double rating;
  final String? selectedDate;
  final String? selectedTime;
  final String? selectedTimeSlot;
  final List<Map<String, dynamic>> services;
  final String? stylistName;
  final VoidCallback onChangePressed;

  const ReviewBookingSummaryCard({
    super.key,
    required this.salonName,
    this.salonImage,
    this.address,
    required this.rating,
    this.selectedDate,
    this.selectedTime,
    this.selectedTimeSlot,
    required this.services,
    this.stylistName,
    required this.onChangePressed,
  });

  static int totalDurationMinutes(List<Map<String, dynamic>> services) {
    var total = 0;
    for (final service in services) {
      final raw = (service['duration'] ?? '').toString().toLowerCase().trim();
      if (raw.isEmpty) continue;
      final hrMatch = RegExp(r'(\d+)\s*(h|hr|hrs|hour|hours)').firstMatch(raw);
      final minMatch = RegExp(r'(\d+)\s*(m|min|mins|minute|minutes)').firstMatch(raw);
      if (hrMatch != null || minMatch != null) {
        total += (int.tryParse(hrMatch?.group(1) ?? '0') ?? 0) * 60;
        total += int.tryParse(minMatch?.group(1) ?? '0') ?? 0;
      } else {
        total += int.tryParse(RegExp(r'\d+').firstMatch(raw)?.group(0) ?? '0') ?? 0;
      }
    }
    return total;
  }

  String _formattedDateTime() {
    String dateLabel = selectedDate ?? '';
    if (selectedDate != null && selectedDate!.isNotEmpty) {
      final parsed = DateTime.tryParse(selectedDate!);
      if (parsed != null) {
        dateLabel = DateFormat('EEE, d MMM').format(parsed);
      }
    }

    String timeLabel = selectedTime?.trim() ?? '';
    if (timeLabel.isEmpty && selectedTimeSlot != null && selectedTimeSlot!.isNotEmpty) {
      timeLabel = selectedTimeSlot!.split('-').first.trim();
    } else if (RegExp(r'^\d{1,2}:\d{2}(?::\d{2})?$').hasMatch(timeLabel)) {
      final parts = timeLabel.split(':');
      final hour = int.tryParse(parts[0]) ?? 0;
      final minute = int.tryParse(parts[1]) ?? 0;
      final dt = DateTime(2000, 1, 1, hour, minute);
      timeLabel = DateFormat('h:mm a').format(dt);
    }

    if (dateLabel.isNotEmpty && timeLabel.isNotEmpty) {
      return '$dateLabel · $timeLabel';
    }
    if (dateLabel.isNotEmpty) return dateLabel;
    if (timeLabel.isNotEmpty) return timeLabel;
    return 'Slot selected';
  }

  /// First address segment that names a place (area / street), skipping door and
  /// building numbers such as "Building No : 13" or "12/4".
  @visibleForTesting
  static String? areaSegment(List<String> segments) {
    final unit = RegExp(
      r'^(building|bldg|flat|door|plot|shop|floor|unit|no\b|#)|^[\d/\-]+$|\bno\s*[:.]?\s*\d',
      caseSensitive: false,
    );
    for (final segment in segments) {
      if (!unit.hasMatch(segment)) return segment;
    }
    return segments.isEmpty ? null : segments.first;
  }

  String _salonMetaSubtitle() {
    final parts = <String>[];
    final cleanAddress = address?.trim() ?? '';
    if (cleanAddress.isNotEmpty && cleanAddress != 'N/A') {
      final segments = cleanAddress.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      parts.add(areaSegment(segments) ?? cleanAddress);
    }
    if (rating > 0) {
      parts.add('${rating.toStringAsFixed(1)} ★');
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDarkMode ? AppColors.borderDark : const Color(0xFFEAEEF4);
    final titleColor = isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
    final mutedColor = isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
    final iconBoxBg = isDarkMode ? AppColors.backgroundDark : const Color(0xFFF1F5F9);

    final totalMins = totalDurationMinutes(services);
    final stylistDisplay = (stylistName != null && stylistName!.trim().isNotEmpty)
        ? stylistName!.trim()
        : 'any available';
    final subParts = <String>[
      if (totalMins > 0) '$totalMins min',
      'Stylist: $stylistDisplay',
    ];
    final salonMeta = _salonMetaSubtitle();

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
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: salonImage != null && salonImage!.isNotEmpty
                    ? Image.network(
                        salonImage!,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _SalonFallbackThumb(bg: iconBoxBg, color: mutedColor),
                      )
                    : _SalonFallbackThumb(bg: iconBoxBg, color: mutedColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      salonName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    if (salonMeta.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        salonMeta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: mutedColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, thickness: 1, color: borderColor),
          ),
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBoxBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.calendar_today_outlined,
                  size: 18,
                  color: isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF475569),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formattedDateTime(),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: mutedColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onChangePressed,
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Text(
                    'Change',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1D63B8),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SalonFallbackThumb extends StatelessWidget {
  final Color bg;
  final Color color;

  const _SalonFallbackThumb({required this.bg, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(Icons.storefront_outlined, size: 22, color: color),
    );
  }
}

/// Option returned from [showStylistAndSlotSheet]:
/// `changeSlot == true` pops back to slot booking; otherwise applies selected stylist.
class StylistChangeResult {
  final bool changeSlot;
  final int? stylistId;
  final String? stylistName;

  const StylistChangeResult({
    this.changeSlot = false,
    this.stylistId,
    this.stylistName,
  });
}

Future<StylistChangeResult?> showStylistAndSlotSheet(
  BuildContext context, {
  required List<Map<String, dynamic>> teamMembers,
  required int? selectedStylistId,
}) {
  final isDarkMode = Theme.of(context).brightness == Brightness.dark;
  final sheetBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
  final primaryText = isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF111827);
  final mutedText = isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
  final borderColor = isDarkMode ? AppColors.borderDark : const Color(0xFFE5E9F0);

  return showModalBottomSheet<StylistChangeResult>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) => Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: isDarkMode ? AppColors.borderDark : const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'Booking preferences',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(
                  context,
                  const StylistChangeResult(changeSlot: true),
                ),
                icon: const Icon(Icons.schedule_rounded, size: 18),
                label: const Text('Change date or time slot'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1D63B8),
                  side: const BorderSide(color: Color(0xFF93C5FD)),
                  minimumSize: const Size(double.infinity, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (teamMembers.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'CHOOSE STYLIST',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: mutedText,
                  ),
                ),
                const SizedBox(height: 10),
                _StylistTile(
                  name: 'Any available stylist',
                  role: 'Fastest confirmation',
                  isSelected: selectedStylistId == null,
                  primaryText: primaryText,
                  mutedText: mutedText,
                  borderColor: borderColor,
                  onTap: () => Navigator.pop(
                    context,
                    const StylistChangeResult(stylistId: null, stylistName: null),
                  ),
                ),
                ...teamMembers.map((member) {
                  final id = int.tryParse(member['id']?.toString() ?? '');
                  final name = (member['name'] as String?) ?? 'Stylist';
                  final role = (member['role'] as String?) ?? '';
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _StylistTile(
                      name: name,
                      role: role,
                      isSelected: id != null && id == selectedStylistId,
                      primaryText: primaryText,
                      mutedText: mutedText,
                      borderColor: borderColor,
                      onTap: () => Navigator.pop(
                        context,
                        StylistChangeResult(stylistId: id, stylistName: name),
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

class _StylistTile extends StatelessWidget {
  final String name;
  final String role;
  final bool isSelected;
  final Color primaryText;
  final Color mutedText;
  final Color borderColor;
  final VoidCallback onTap;

  const _StylistTile({
    required this.name,
    required this.role,
    required this.isSelected,
    required this.primaryText,
    required this.mutedText,
    required this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEAF2FC) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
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
                      color: isSelected ? const Color(0xFF1D63B8) : primaryText,
                    ),
                  ),
                  if (role.isNotEmpty)
                    Text(
                      role,
                      style: TextStyle(fontSize: 12, color: mutedText),
                    ),
                ],
              ),
            ),
            Icon(
              isSelected ? Icons.check_circle_rounded : Icons.radio_button_off_rounded,
              size: 20,
              color: isSelected ? const Color(0xFF1D63B8) : mutedText,
            ),
          ],
        ),
      ),
    );
  }
}
