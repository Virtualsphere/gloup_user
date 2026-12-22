import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/features/booking_confirmation/domain/entities/guest_entity.dart';

/// Card allowing the user to pick "Myself", an existing guest chip, or "+ Add guest".
class BookingForCard extends StatelessWidget {
  final String selectedBookingFor;
  final int? selectedGuestIndex;
  final List<GuestEntity> guests;
  final bool isLoadingGuests;
  final VoidCallback onSelectMyself;
  final ValueChanged<int> onSelectGuest;
  final void Function(int index, GuestEntity guest)? onEditGuest;
  final VoidCallback onAddGuest;

  const BookingForCard({
    super.key,
    required this.selectedBookingFor,
    required this.selectedGuestIndex,
    required this.guests,
    required this.isLoadingGuests,
    required this.onSelectMyself,
    required this.onSelectGuest,
    this.onEditGuest,
    required this.onAddGuest,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDarkMode ? AppColors.borderDark : const Color(0xFFEAEEF4);
    final headerColor = isDarkMode ? AppColors.textSecondaryDark : const Color(0xFF6B7280);

    return Container(
      width: double.infinity,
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
          Text(
            'WHO IS THIS BOOKING FOR?',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: headerColor,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SelectionChip(
                label: 'Myself',
                leadingIcon: Icons.person_outline_rounded,
                isSelected: selectedBookingFor == 'myself',
                isDarkMode: isDarkMode,
                onTap: onSelectMyself,
              ),
              ...List.generate(guests.length, (index) {
                final guest = guests[index];
                final isSelected = selectedBookingFor == 'someone_else' &&
                    selectedGuestIndex == index;
                return _SelectionChip(
                  label: guest.name,
                  isSelected: isSelected,
                  isDarkMode: isDarkMode,
                  onTap: () => onSelectGuest(index),
                  onEdit: isSelected && onEditGuest != null
                      ? () => onEditGuest!(index, guest)
                      : null,
                );
              }),
              _SelectionChip(
                label: '+ Add guest',
                isSelected: false,
                isDarkMode: isDarkMode,
                onTap: onAddGuest,
              ),
              if (isLoadingGuests && guests.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SelectionChip extends StatelessWidget {
  final String label;
  final IconData? leadingIcon;
  final bool isSelected;
  final bool isDarkMode;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  const _SelectionChip({
    required this.label,
    this.leadingIcon,
    required this.isSelected,
    required this.isDarkMode,
    required this.onTap,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isSelected
        ? (isDarkMode ? const Color(0xFF172536) : const Color(0xFFEAF2FC))
        : (isDarkMode ? AppColors.backgroundDark : Colors.white);
    final borderColor = isSelected
        ? const Color(0xFF93C5FD)
        : (isDarkMode ? AppColors.borderDark : const Color(0xFFD1D5DB));
    final fgColor = isSelected
        ? const Color(0xFF2E6FA6)
        : (isDarkMode ? AppColors.textPrimaryDark : const Color(0xFF374151));

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leadingIcon != null) ...[
              Icon(leadingIcon, size: 15, color: fgColor),
              const SizedBox(width: 5),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: fgColor,
                ),
              ),
            ),
            if (onEdit != null) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: onEdit,
                behavior: HitTestBehavior.opaque,
                child: Icon(Icons.edit_outlined, size: 14, color: fgColor),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
