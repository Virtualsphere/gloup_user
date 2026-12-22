import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_bloc.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_event.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_state.dart';
import 'package:tressy/features/profile/presentation/widgets/account_ui_components.dart';
import 'package:tressy/shared/widgets/add_person_bottom_sheet.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';
import 'package:tressy/shared/widgets/edit_person_bottom_sheet.dart';

/// Manage saved salon booking guests (`Saved guests` row on `14 Profile`).
class SavedGuestsPage extends StatelessWidget {
  const SavedGuestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<GuestBloc>()..add(const LoadGuestsEvent()),
      child: const _SavedGuestsView(),
    );
  }
}

class _SavedGuestsView extends StatelessWidget {
  const _SavedGuestsView();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.backgroundDark : AccountTokens.pageBg;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final textMuted =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        // 3-button / gesture nav bar: keep content above it.
        top: false,
        child: Column(
          children: [
            AccountTopBar(
              title: 'Saved guests',
              trailing: TextButton.icon(
                onPressed: () {
                  final guestBloc = context.read<GuestBloc>();
                  showAddPersonBottomSheet(context).then((_) {
                    if (context.mounted) {
                      guestBloc.add(const LoadGuestsEvent());
                    }
                  });
                },
                icon: const Icon(
                  Icons.add_rounded,
                  size: 18,
                  color: AccountTokens.linkBlue,
                ),
                label: const Text(
                  'Add',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AccountTokens.linkBlue,
                  ),
                ),
              ),
            ),
            Expanded(
              child: BlocBuilder<GuestBloc, GuestState>(
                builder: (context, state) {
                  if (state.isLoading && state.guests.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (state.guests.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.surfaceDark
                                    : AccountTokens.iceBg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.group_outlined,
                                size: 28,
                                color: AccountTokens.linkBlue,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'No saved guests yet',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Save family or friends to book salon slots faster.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, color: textMuted),
                            ),
                            const SizedBox(height: 18),
                            ElevatedButton(
                              onPressed: () {
                                final guestBloc = context.read<GuestBloc>();
                                showAddPersonBottomSheet(context).then((_) {
                                  if (context.mounted) {
                                    guestBloc.add(const LoadGuestsEvent());
                                  }
                                });
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AccountTokens.darkCard,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 12,
                                ),
                              ),
                              child: const Text('Add a guest'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      AccountGroupedCard(
                        dividerIndent: 60,
                        children: state.guests.map((guest) {
                          final meta = [
                            if (guest.gender.isNotEmpty) guest.gender,
                            if (guest.age > 0) '${guest.age} yrs',
                            if (guest.phone.isNotEmpty) guest.phone,
                          ].join(' · ');

                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppColors.backgroundDark
                                        : AccountTokens.iceBg,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    guest.name.trim().isNotEmpty
                                        ? guest.name.trim()[0].toUpperCase()
                                        : 'G',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AccountTokens.linkBlue,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        guest.name,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: textPrimary,
                                        ),
                                      ),
                                      if (meta.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          meta,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: textMuted,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (guest.guestId != null)
                                  IconButton(
                                    onPressed: () {
                                      showEditPersonBottomSheet(
                                        context,
                                        initialName: guest.name,
                                        initialAge: guest.age,
                                        initialGender: guest.gender,
                                        initialPhone: guest.phone,
                                        onSave: (result) {
                                          context.read<GuestBloc>().add(
                                                UpdateGuestEvent(
                                                  guestId: guest.guestId!,
                                                  name: result.fullName,
                                                  gender: result.gender,
                                                  age: result.age,
                                                  phone: result.phone,
                                                ),
                                              );
                                          CustomToast.showInfo(
                                            context,
                                            'Updating ${result.fullName}...',
                                          );
                                        },
                                      );
                                    },
                                    icon: Icon(
                                      Icons.edit_outlined,
                                      size: 19,
                                      color: textMuted,
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
