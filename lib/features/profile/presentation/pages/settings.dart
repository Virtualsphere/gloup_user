import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/features/auth/presentation/pages/login_page.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_bloc.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_event.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_state.dart';
import 'package:tressy/features/profile/domain/entities/profile_entity.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/features/profile/presentation/widgets/account_ui_components.dart';
import 'package:tressy/features/widgets/custom_dialogues.dart';
import 'package:tressy/shared/widgets/reason_prompt_sheet.dart';

class Settings extends StatelessWidget {
  final ProfileEntity profile;

  const Settings({
    super.key,
    required this.profile,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<GuestBloc>()..add(const LoadGuestsEvent()),
      child: SettingsView(profile: profile),
    );
  }
}

class SettingsView extends StatefulWidget {
  final ProfileEntity profile;

  const SettingsView({super.key, required this.profile});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.theme.brightness == Brightness.dark;
    return BlocListener<ProfileBloc, ProfileState>(
      listener: (context, state) {
        /// SHOW LOADER
        if (state is ProfileDeleting) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (_) => const Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        /// DELETE SUCCESS
        if (state is ProfileDeleted) {
          Navigator.pop(context); // close loader

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message)),
          );

          final router = GoRouter.maybeOf(context);
          if (router != null) {
            router.go(RouteNames.login);
          } else {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                builder: (_) => const LoginPage(),
              ),
              (route) => false,
            );
          }
        }

        /// ERROR
        if (state is ProfileFailure) {
          Navigator.pop(context); // close loader

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
        }
      },
      child: Scaffold(
        backgroundColor:
            isDarkMode ? AppColors.backgroundDark : AccountTokens.pageBg,
        body: SafeArea(
          // 3-button / gesture nav bar: keep content above it.
          top: false,
          child: Column(
            children: [
              const AccountTopBar(title: 'Settings'),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    _SettingsProfileCard(profile: widget.profile),
                    const SizedBox(height: 22),
                    const AccountSectionOverline('Account'),
                    AccountGroupedCard(
                      dividerIndent: 58,
                      children: [
                        _SettingsRow(
                          key: const Key('settings_edit_profile'),
                          icon: Icons.person_outline_rounded,
                          label: 'Edit profile',
                          onTap: () =>
                              context.pushNamed(RouteNames.personalProfile),
                        ),
                        // Saved guests live on their own page (they used to be
                        // listed here too).
                        BlocBuilder<GuestBloc, GuestState>(
                          builder: (context, state) => _SettingsRow(
                            key: const Key('settings_saved_guests'),
                            icon: Icons.group_outlined,
                            label: 'Saved guests',
                            trailingText: state.guests.isEmpty
                                ? null
                                : '${state.guests.length}',
                            onTap: () =>
                                context.pushNamed(RouteNames.savedGuests),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const AccountSectionOverline('Danger zone'),
                    AccountGroupedCard(
                      dividerIndent: 58,
                      children: [
                        _SettingsRow(
                          key: const Key('settings_delete_account'),
                          icon: Icons.delete_outline_rounded,
                          label: 'Delete account',
                          destructive: true,
                          onTap: _confirmDelete,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        'Deleting your account removes your bookings, saved guests and wallet balance.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: isDarkMode
                              ? AppColors.textSecondaryDark
                              : AccountTokens.mutedText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    const deleteReasons = [
      ReasonOption(code: 'not_using', label: 'Not using the app anymore'),
      ReasonOption(code: 'too_expensive', label: 'Services are too expensive'),
      ReasonOption(
          code: 'too_many_notifications', label: 'Too many notifications'),
      ReasonOption(code: 'app_issues', label: 'Encountered app issues or bugs'),
      ReasonOption(code: 'privacy', label: 'Privacy concerns'),
      ReasonOption(code: 'other', label: 'Other reason'),
    ];

    final outcome = await ReasonPromptSheet.showWithResult(
      context,
      title: 'Delete Account',
      subtitle: 'Please let us know why you are leaving (optional)',
      reasons: deleteReasons,
      skipButtonText: 'Skip',
    );

    if (outcome == null || !mounted) return;
    final reason = outcome.reason;

    CustomDialogues.showCancelDialogue(
      context,
      title: 'Delete Account',
      confirmText: 'Delete account',
      submitOnTap: () async {
        Navigator.of(context).pop();
        context.read<ProfileBloc>().add(DeleteProfileEvent(reason: reason));
      },
    );
  }
}

class _SettingsProfileCard extends StatelessWidget {
  final ProfileEntity profile;

  const _SettingsProfileCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final mutedColor =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;
    final details = [
      if (profile.phone > 0) '+91 ${profile.phone}',
      if (profile.gender.trim().isNotEmpty) profile.gender.trim(),
      if (profile.age > 0) '${profile.age} yrs',
    ].join(' · ');

    return AccountGroupedCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              AccountAvatar(
                name: profile.fullName,
                imageUrl: profile.fullProfilePicUrl,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.fullName.trim().isEmpty
                          ? 'Your account'
                          : profile.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        details,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: mutedColor),
                      ),
                    ],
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

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? trailingText;
  final bool destructive;
  final VoidCallback onTap;

  const _SettingsRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailingText,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconTile = destructive
        ? (isDark ? const Color(0xFF3A1D1D) : const Color(0xFFFDECEC))
        : (isDark ? AppColors.backgroundDark : AccountTokens.iconTileGray);
    final fg = destructive
        ? AccountTokens.requiredRed
        : (isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard);
    final chevron =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedOverline;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: iconTile,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 17, color: fg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
            if (trailingText != null) ...[
              Text(
                trailingText!,
                style: TextStyle(fontSize: 13, color: chevron),
              ),
              const SizedBox(width: 6),
            ],
            if (!destructive)
              Icon(Icons.chevron_right_rounded, size: 20, color: chevron),
          ],
        ),
      ),
    );
  }
}
