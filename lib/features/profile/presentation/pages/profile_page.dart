import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shimmer/shimmer.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/services/review_service.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/coupons_bottom_sheet.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_bloc.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_event.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_state.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/features/coupons/domain/usecases/get_active_coupons_usecase.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_event.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/features/profile/domain/entities/profile_entity.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/features/profile/presentation/widgets/account_ui_components.dart';
import 'package:tressy/features/widgets/custom_dialogues.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';
import 'package:tressy/shared/widgets/login_required_widget.dart';

/// Figma section `10 · Account, wallet & support` — `14 Profile` (node `13-2`).
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return LoginRequiredWidget(
      title: 'Login to View Profile',
      message:
          'Please login to see your profile details, wallet balance, and personalized features.',
      showBrowseAsGuest: false,
      onLoginSuccess: () {
        context.read<ProfileBloc>().add(const GetProfileEvent());
      },
      child: const _ProfilePageContent(),
    );
  }
}

class _ProfilePageContent extends StatefulWidget {
  const _ProfilePageContent();

  @override
  State<_ProfilePageContent> createState() => _ProfilePageContentState();
}

class _ProfilePageContentState extends State<_ProfilePageContent> {
  int _pendingReviewCount = 0;
  static const bool _languageSelectionEnabled = false;
  String _selectedLanguage = 'English';
  String _appVersion = 'v2.4.0';

  @override
  void initState() {
    super.initState();
    _selectedLanguage = LocalStorageService.getPreferredLanguage();
    _loadAppVersion();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (LocalStorageService.isLoggedIn) {
        final bloc = context.read<ProfileBloc>();
        if (bloc.state is ProfileInitial) {
          bloc.add(const RefreshProfileEvent());
        }
        _loadPendingReviews();
        // The Favorites tile shows a count: load it here instead of waiting
        // for the Favorites page to be opened.
        try {
          final favorites = context.read<FavoritesBloc>();
          if (favorites.state.listStatus == FavoritesListStatus.initial) {
            final location = context.read<LocationProvider>();
            favorites.add(LoadFavoritesEvent(
              latitude: location.latitude,
              longitude: location.longitude,
            ));
          }
        } catch (_) {}
        if (sl.isRegistered<AppointmentsBloc>()) {
          final apptsBloc = sl<AppointmentsBloc>();
          final apptsState = apptsBloc.state;
          if (!apptsState.isLoading &&
              apptsState.upcoming.isEmpty &&
              apptsState.completed.isEmpty &&
              apptsState.cancelled.isEmpty) {
            apptsBloc.add(const LoadAppointmentsEvent());
          }
        }
      }
    });
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted && info.version.isNotEmpty) {
        setState(() => _appVersion = 'v${info.version}');
      }
    } catch (_) {}
  }

  Future<void> _loadPendingReviews() async {
    final pending = await ReviewService.fetchPendingReviews();
    if (!mounted) return;
    setState(() => _pendingReviewCount = pending.length);
  }

  ProfileEntity? _extractProfile(ProfileState state) {
    if (state is ProfileLoaded) return state.profile;
    if (state is ProfileUpdating) return state.profile;
    if (state is ProfileUpdateSuccess) return state.profile;
    if (state is ProfileUpdateFailure) return state.profile;
    return null;
  }

  String _shortDisplayName(ProfileEntity? profile) {
    if (profile == null) return 'Guest User';
    final first = profile.firstname.trim();
    final last = profile.lastname.trim();
    if (first.isEmpty && last.isEmpty) return 'Guest User';
    if (last.isEmpty) return first;
    return '$first ${last[0].toUpperCase()}.';
  }

  String _maskedPhone(int phone) {
    final digits = phone.toString();
    if (phone <= 0 || digits.length < 4) return 'Add mobile number';
    if (digits.length == 10) {
      return '+91 ${digits.substring(0, 2)}xxxxxx${digits.substring(8)}';
    }
    return '+91 $digits';
  }

  String _formatWalletCompact(String raw) {
    final val = double.tryParse(raw.trim()) ?? 0;
    return BookingFormatters.rupeesExact(val);
  }

  Future<void> _openCouponsSheet() async {
    if (!sl.isRegistered<GetActiveCouponsUseCase>()) {
      CustomToast.showInfo(context, 'Offers unavailable right now.');
      return;
    }
    final useCase = sl<GetActiveCouponsUseCase>();
    final city = context.read<LocationProvider>().city;
    final result = await useCase(city: city);
    if (!mounted) return;
    final list = result.fold<List<CouponData>>(
      (_) => const [],
      (coupons) => coupons
          .map(
            (c) => CouponData(
              id: c.id,
              discountAmount: c.discountAmount,
              couponCode: c.code,
              discountType: c.discountType,
              description: c.description,
              expiryDate: c.expiryDate,
            ),
          )
          .toList(),
    );
    if (list.isEmpty) {
      CustomToast.showInfo(context, 'No active coupons available right now.');
      return;
    }
    final picked = await showCouponsBottomSheet(
      context,
      coupons: list,
      selectedCouponCode: null,
      serviceAmount: 999,
      heading: 'AVAILABLE OFFERS',
    );
    if (!mounted || picked == null) return;
    CustomToast.showSuccess(
      context,
      'Coupon $picked copied! Apply it at checkout.',
    );
  }

  Future<void> _openLanguageSheet() async {
    const languages = ['English', 'Hindi', 'Tamil', 'Telugu', 'Kannada'];
    final chosen = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Material(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white24
                            : const Color(0xFFD5DAE1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Choose app language',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AccountTokens.darkCard,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...languages.map((lang) {
                    final selected = lang == _selectedLanguage;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        lang,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AccountTokens.darkCard,
                        ),
                      ),
                      trailing: selected
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: AccountTokens.linkBlue,
                            )
                          : null,
                      onTap: () => Navigator.of(ctx).pop(lang),
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (chosen == null || !mounted) return;
    await LocalStorageService.setPreferredLanguage(chosen);
    if (!mounted) return;
    setState(() => _selectedLanguage = chosen);
  }

  Future<void> _openPoliciesSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Material(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white24
                            : const Color(0xFFD5DAE1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Policies & terms',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AccountTokens.darkCard,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _PolicyLinkTile(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privacy policy',
                    onTap: () {
                      Navigator.pop(ctx);
                      context.pushNamed(RouteNames.privacyPolicy);
                    },
                  ),
                  _PolicyLinkTile(
                    icon: Icons.description_outlined,
                    title: 'Terms & conditions',
                    onTap: () {
                      Navigator.pop(ctx);
                      context.pushNamed(RouteNames.termsConditions);
                    },
                  ),
                  _PolicyLinkTile(
                    icon: Icons.event_busy_outlined,
                    title: 'Cancellation & refund policy',
                    onTap: () {
                      Navigator.pop(ctx);
                      context.pushNamed(RouteNames.cancellation);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openGoldSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            24 + MediaQuery.paddingOf(ctx).bottom,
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
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : const Color(0xFFD5DAE1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AccountTokens.skyButton,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        color: AccountTokens.darkCard,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'GloUp Gold',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AccountTokens.darkCard,
                            ),
                          ),
                          Text(
                            'Launching soon in your city',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AccountTokens.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  '• Extra 10% instant discount at 500+ partner salons\n'
                  '• ₹0 platform convenience fee on every booking\n'
                  '• Priority peak-hour weekend slots',
                  style: TextStyle(fontSize: 13.5, height: 1.5),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      CustomToast.showSuccess(
                        context,
                        'You will be notified when GloUp Gold launches!',
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AccountTokens.darkCard,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Notify me'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.backgroundDark : AccountTokens.pageBg;
    final headerBg = isDark ? AppColors.surfaceDark : Colors.white;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final textMuted =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;
    final border = isDark ? AppColors.borderDark : AccountTokens.cardBorder;

    return BlocConsumer<ProfileBloc, ProfileState>(
      listener: (context, state) {
        if (state is ProfileLoggedOut) {
          context.go(RouteNames.login);
        } else if (state is ProfileFailure) {
          CustomToast.showError(context, state.message);
        }
      },
      builder: (context, state) {
        if (state is ProfileLoading) {
          return Scaffold(
            backgroundColor: pageBg,
            body: _ProfilePageShimmer(isDarkMode: isDark),
          );
        }

        final isLoggingOut = state is ProfileLoggingOut;
        final profile = _extractProfile(state);
        final displayName = _shortDisplayName(profile);
        final maskedPhone = _maskedPhone(profile?.phone ?? 0);
        final walletText = _formatWalletCompact(profile?.wallet ?? '0');

        return Stack(
          children: [
            Scaffold(
              backgroundColor: pageBg,
              body: RefreshIndicator(
                onRefresh: () async {
                  context.read<ProfileBloc>().add(const RefreshProfileEvent());
                  await _loadPendingReviews();
                },
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 28),
                  children: [
                    // ── Top White Header Block ──────────────────────────
                    Container(
                      decoration: BoxDecoration(
                        color: headerBg,
                        border: Border(
                          bottom: BorderSide(color: border, width: 1),
                        ),
                      ),
                      child: SafeArea(
                        bottom: false,
                        child: Column(
                          children: [
                            // Top action row: Back + Help
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 6, 12, 4),
                              child: Row(
                                children: [
                                  IconButton(
                                    onPressed: () {
                                      if (Navigator.of(context).canPop()) {
                                        Navigator.of(context).pop();
                                      } else {
                                        context.go(RouteNames.home);
                                      }
                                    },
                                    icon: Icon(
                                      Icons.chevron_left_rounded,
                                      size: 26,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const Spacer(),
                                  InkWell(
                                    onTap: () =>
                                        context.pushNamed(RouteNames.support),
                                    borderRadius: BorderRadius.circular(18),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 6,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.help_outline_rounded,
                                            size: 17,
                                            color: HomeDesignTokens.accentBlue,
                                          ),
                                          const SizedBox(width: 4),
                                          const Text(
                                            'Help',
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: HomeDesignTokens.accentBlue,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // User Identity Row
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                              child: Row(
                                children: [
                                  AccountAvatar(
                                    name: profile?.fullName.isNotEmpty == true
                                        ? profile!.fullName
                                        : 'User',
                                    imageUrl: profile?.fullProfilePicUrl ?? '',
                                    size: 56,
                                    fontSize: 22,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -0.2,
                                            color: textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          maskedPhone,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: textMuted,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        InkWell(
                                          onTap: () async {
                                            await context
                                                .pushNamed(RouteNames.profile);
                                            if (context.mounted) {
                                              context
                                                  .read<ProfileBloc>()
                                                  .add(
                                                    const RefreshProfileEvent(),
                                                  );
                                            }
                                          },
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical: 2,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  'Edit profile',
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: HomeDesignTokens
                                                        .accentBlue,
                                                  ),
                                                ),
                                                SizedBox(width: 2),
                                                Icon(
                                                  Icons.chevron_right_rounded,
                                                  size: 17,
                                                  color: HomeDesignTokens
                                                      .accentBlue,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ── 3-Column Quick Stats ────────────────────────
                          _QuickStatsRow(
                            walletText: walletText,
                            onBookingsTap: () => context.go(RouteNames.bookings),
                            onFavoritesTap: () =>
                                context.go(RouteNames.favorites),
                            onWalletTap: () async {
                              await context.pushNamed(RouteNames.wallet);
                              if (context.mounted) {
                                context
                                    .read<ProfileBloc>()
                                    .add(const RefreshProfileEvent());
                              }
                            },
                          ),

                          const SizedBox(height: 14),

                          // ── GloUp Gold Banner ───────────────────────────
                          _GloUpGoldBanner(onJoin: _openGoldSheet),

                          const SizedBox(height: 12),

                          // ── Referral Banner ─────────────────────────────
                          _ReferralBanner(
                            onTap: () =>
                                context.pushNamed(RouteNames.inviteAndEarn),
                          ),

                          const SizedBox(height: 20),

                          // ── BOOKINGS & ACTIVITY ─────────────────────────
                          const AccountSectionOverline('BOOKINGS & ACTIVITY'),
                          AccountGroupedCard(
                            dividerIndent: 58,
                            children: [
                              _ProfileMenuRow(
                                icon: Icons.calendar_today_outlined,
                                label: 'My bookings',
                                onTap: () => context.go(RouteNames.bookings),
                              ),
                              _ProfileMenuRow(
                                icon: Icons.star_border_rounded,
                                label: 'My reviews',
                                trailing: _pendingReviewCount > 0
                                    ? Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE6F0FC),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          '$_pendingReviewCount pending',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: AccountTokens.badgeBlueText,
                                          ),
                                        ),
                                      )
                                    : null,
                                onTap: () async {
                                  await context.pushNamed(RouteNames.reviews);
                                  if (mounted) {
                                    await _loadPendingReviews();
                                  }
                                },
                              ),
                              _ProfileMenuRow(
                                icon: Icons.group_outlined,
                                label: 'Saved guests',
                                onTap: () =>
                                    context.pushNamed(RouteNames.savedGuests),
                              ),
                            ],
                          ),

                          const SizedBox(height: 18),

                          // ── MONEY ───────────────────────────────────────
                          const AccountSectionOverline('MONEY'),
                          AccountGroupedCard(
                            dividerIndent: 58,
                            children: [
                              _ProfileMenuRow(
                                icon: Icons.account_balance_wallet_outlined,
                                label: 'GloUp wallet',
                                trailing: Text(
                                  walletText,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: textMuted,
                                  ),
                                ),
                                onTap: () async {
                                  await context.pushNamed(RouteNames.wallet);
                                  if (context.mounted) {
                                    context
                                        .read<ProfileBloc>()
                                        .add(const RefreshProfileEvent());
                                  }
                                },
                              ),
                              _ProfileMenuRow(
                                icon: Icons.percent_rounded,
                                label: 'Coupons & offers',
                                onTap: _openCouponsSheet,
                              ),
                            ],
                          ),

                          const SizedBox(height: 18),

                          // ── MORE ────────────────────────────────────────
                          const AccountSectionOverline('MORE'),
                          AccountGroupedCard(
                            dividerIndent: 58,
                            children: [
                              _ProfileMenuRow(
                                icon: Icons.notifications_none_rounded,
                                label: 'Notifications',
                                onTap: () =>
                                    context.pushNamed(RouteNames.notifications),
                              ),
                              // Hidden until the app has translations: the sheet
                              // only changed this label, not the app language.
                              if (_languageSelectionEnabled)
                                _ProfileMenuRow(
                                  icon: Icons.language_rounded,
                                  label: 'Language',
                                  trailing: Text(
                                    _selectedLanguage,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: textMuted,
                                    ),
                                  ),
                                  onTap: _openLanguageSheet,
                                ),
                              _ProfileMenuRow(
                                icon: Icons.settings_outlined,
                                label: 'Settings',
                                onTap: () {
                                  if (profile != null) {
                                    context.pushNamed(
                                      RouteNames.settings,
                                      extra: profile,
                                    );
                                  } else {
                                    CustomToast.showInfo(
                                      context,
                                      'Loading profile details...',
                                    );
                                  }
                                },
                              ),
                              _ProfileMenuRow(
                                icon: Icons.help_outline_rounded,
                                label: 'Help & support',
                                onTap: () =>
                                    context.pushNamed(RouteNames.support),
                              ),
                              _ProfileMenuRow(
                                icon: Icons.description_outlined,
                                label: 'Policies & terms',
                                onTap: _openPoliciesSheet,
                              ),
                              _ProfileMenuRow(
                                icon: Icons.logout_rounded,
                                label: 'Log out',
                                showChevron: false,
                                onTap: () {
                                  CustomDialogues.showCancelDialogue(
                                    context,
                                    title: 'Logout',
                                    submitOnTap: () {
                                      Navigator.of(context).pop();
                                      context
                                          .read<ProfileBloc>()
                                          .add(const LogoutEvent());
                                    },
                                  );
                                },
                              ),
                            ],
                          ),

                          const SizedBox(height: 24),

                          // ── Brand Footer ────────────────────────────────
                          Center(
                            child: Column(
                              children: [
                                Text(
                                  'gloup',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                    color: isDark
                                        ? Colors.white38
                                        : const Color(0xFF9AA3B0),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _appVersion,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: isDark
                                        ? Colors.white30
                                        : const Color(0xFF9AA3B0),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Opaque strip under the clock/battery icons: the header scrolls with
            // the list, so without it rows slide visibly behind the status bar.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: MediaQuery.paddingOf(context).top,
              child: ColoredBox(color: headerBg),
            ),

            if (isLoggingOut)
              Container(
                color: Colors.black.withValues(alpha: 0.45),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Logging out...',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _QuickStatsRow extends StatelessWidget {
  final String walletText;
  final VoidCallback onBookingsTap;
  final VoidCallback onFavoritesTap;
  final VoidCallback onWalletTap;

  const _QuickStatsRow({
    required this.walletText,
    required this.onBookingsTap,
    required this.onFavoritesTap,
    required this.onWalletTap,
  });

  String _bookingsSubtext() {
    if (!sl.isRegistered<AppointmentsBloc>()) return 'View';
    final state = sl<AppointmentsBloc>().state;
    final count = state.upcoming.length;
    return '$count upcoming';
  }

  @override
  Widget build(BuildContext context) {
    String favSubtext = 'View';
    try {
      final favState = context.watch<FavoritesBloc>().state;
      final count = favState.favoritesList.length;
      favSubtext = '$count ${count == 1 ? 'salon' : 'salons'}';
    } catch (_) {}

    final bookingsSub = sl.isRegistered<AppointmentsBloc>()
        ? BlocBuilder<AppointmentsBloc, AppointmentsState>(
            bloc: sl<AppointmentsBloc>(),
            builder: (context, _) => _StatTile(
              icon: Icons.calendar_today_outlined,
              label: 'Bookings',
              value: _bookingsSubtext(),
              onTap: onBookingsTap,
            ),
          )
        : _StatTile(
            icon: Icons.calendar_today_outlined,
            label: 'Bookings',
            value: _bookingsSubtext(),
            onTap: onBookingsTap,
          );

    return Row(
      children: [
        Expanded(child: bookingsSub),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            icon: Icons.favorite_border_rounded,
            label: 'Favorites',
            value: favSubtext,
            onTap: onFavoritesTap,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Wallet',
            value: walletText,
            onTap: onWalletTap,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.surfaceDark : Colors.white;
    final titleColor =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final subColor =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;
    final badgeBg =
        isDark ? const Color(0xFF1F2B38) : const Color(0xFFEBF4FF);
    final iconColor =
        isDark ? const Color(0xFF7CB7F0) : HomeDesignTokens.accentBlue;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: isDark
            ? Border.all(color: AppColors.borderDark, width: 1)
            : null,
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x1214181E),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
                BoxShadow(
                  color: Color(0x0814181E),
                  blurRadius: 3,
                  offset: Offset(0, 1),
                ),
              ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 108),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      icon,
                      size: 18,
                      color: iconColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: titleColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          value,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: subColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GloUpGoldBanner extends StatelessWidget {
  final VoidCallback onJoin;
  const _GloUpGoldBanner({required this.onJoin});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AccountTokens.darkCard,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -30,
            top: -24,
            child: Container(
              width: 136,
              height: 136,
              decoration: const BoxDecoration(
                color: AccountTokens.darkAccentCircle,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AccountTokens.skyButton,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    size: 22,
                    color: AccountTokens.darkCard,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GloUp Gold',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Extra 10% off at 500+ salons · ₹0 platform fee',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.white70,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(9),
                  child: InkWell(
                    onTap: onJoin,
                    borderRadius: BorderRadius.circular(9),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Text(
                        'Notify me',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AccountTokens.darkCard,
                        ),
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

class _ReferralBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _ReferralBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1D2632) : AccountTokens.iceBg;
    final border = isDark ? const Color(0xFF314459) : AccountTokens.iceBorder;
    final titleColor =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final subColor =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: 1),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceDark : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.card_giftcard_rounded,
                  size: 18,
                  color: AccountTokens.linkBlue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Invite friends, earn ₹100',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'For every friend\'s first booking',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: subColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileMenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget? trailing;
  final bool showChevron;
  final VoidCallback onTap;

  const _ProfileMenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    this.showChevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconTile = isDark ? AppColors.backgroundDark : AccountTokens.iconTileGray;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final chevronColor =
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
              child: Icon(icon, size: 17, color: textPrimary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
            ),
            if (trailing != null) ...[
              trailing!,
              if (showChevron) const SizedBox(width: 6),
            ],
            if (showChevron)
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: chevronColor,
              ),
          ],
        ),
      ),
    );
  }
}

class _PolicyLinkTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _PolicyLinkTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        icon,
        color: isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          color: isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard,
        ),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}

class _ProfilePageShimmer extends StatelessWidget {
  final bool isDarkMode;
  const _ProfilePageShimmer({required this.isDarkMode});

  @override
  Widget build(BuildContext context) {
    final base = isDarkMode ? AppColors.surfaceDark : AppColors.divider;
    final highlight = isDarkMode ? AppColors.borderDark : AppColors.background;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Shimmer.fromColors(
          baseColor: base,
          highlightColor: highlight,
          child: Column(
            children: [
              Container(
                height: 112,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: List.generate(
                  3,
                  (index) => Expanded(
                    child: Container(
                      height: 92,
                      margin: EdgeInsets.only(right: index < 2 ? 10 : 0),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                height: 76,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                height: 170,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
