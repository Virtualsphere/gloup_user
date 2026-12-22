import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/extensions/string_extensions.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_bloc.dart';
import 'package:tressy/features/bookings/presentation/pages/booking_details_page.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/features/profile/presentation/widgets/account_ui_components.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';
import 'package:url_launcher/url_launcher.dart';

class _HelpTopic {
  final String label;
  final VoidCallback onTap;
  const _HelpTopic(this.label, this.onTap);
}

class _PopularQuestion {
  final String question;
  final String answer;
  const _PopularQuestion(this.question, this.answer);
}

/// Figma section `10 · Account, wallet & support` — `33 Help & support` (node `78-2`).
class Support extends StatefulWidget {
  final AppointmentEntity? recentBookingOverride;

  const Support({super.key, this.recentBookingOverride});

  @override
  State<Support> createState() => _SupportState();
}

class _SupportState extends State<Support> {
  final TextEditingController _searchController = TextEditingController();
  final Set<int> _expandedQuestions = {0};

  static List<_PopularQuestion> get _questions => [
        if (FeatureFlags.partnerV2Ready)
          const _PopularQuestion(
            'What is the service PIN?',
            'A 4-digit code you share at the salon reception. It confirms you\'ve arrived and starts your service.',
          ),
        _PopularQuestion(
          'When will I get my refund?',
          'Refunds to GloUp wallet credit instantly on cancellation. Original payment method refunds take 3–5 working days.',
        ),
        _PopularQuestion(
          'How do I reschedule a booking?',
          'Open My bookings → Reschedule up to 2 hours before your slot time at no extra cost.',
        ),
        _PopularQuestion(
          'How can I use GloUp wallet balance?',
          'Toggle GloUp Cash on the Review & Confirm screen to pay part or all of your next booking.',
        ),
      ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  AppointmentEntity? _recentBooking() {
    if (widget.recentBookingOverride != null) {
      return widget.recentBookingOverride;
    }
    if (!sl.isRegistered<AppointmentsBloc>()) return null;
    final state = sl<AppointmentsBloc>().state;
    if (state.upcoming.isNotEmpty) return state.upcoming.first;
    if (state.completed.isNotEmpty) return state.completed.first;
    if (state.cancelled.isNotEmpty) return state.cancelled.first;
    return null;
  }

  /// "9821597226" -> "+91 98215 97226"; landlines and other formats as given.
  static String _displayPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final local = digits.length == 12 && digits.startsWith('91')
        ? digits.substring(2)
        : digits;
    if (local.length == 10 && RegExp(r'^[6-9]').hasMatch(local)) {
      return '+91 ${local.substring(0, 5)} ${local.substring(5)}';
    }
    return raw;
  }

  Future<void> _launchPhone(String phone) async {
    final clean = phone.replaceAll(RegExp(r'\s+'), '');
    final uri = Uri(scheme: 'tel', path: clean);
    if (!await launchUrl(uri)) {
      if (mounted) {
        CustomToast.showError(context, 'Could not open phone dialer.');
      }
    }
  }

  Future<void> _launchEmail(String email) async {
    final uri = Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: {'subject': 'GloUp Support Request'},
    );
    if (!await launchUrl(uri)) {
      if (mounted) {
        CustomToast.showError(context, 'Could not open email app.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.backgroundDark : AccountTokens.pageBg;
    final surfaceBg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AccountTokens.cardBorder;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final textMuted =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;

    final query = _searchController.text.trim().toLowerCase();
    final recent = _recentBooking();

    final allTopics = <_HelpTopic>[
      _HelpTopic(
        'Bookings & rescheduling',
        () => context.pushNamed(RouteNames.faqs),
      ),
      _HelpTopic(
        'Payments & refunds',
        () => context.pushNamed(RouteNames.faqs),
      ),
      _HelpTopic(
        'Cancellation policy',
        () => context.pushNamed(RouteNames.cancellation),
      ),
      _HelpTopic(
        'Offers, coupons & wallet',
        () => context.pushNamed(RouteNames.wallet),
      ),
      _HelpTopic(
        'Account & profile',
        () => context.pushNamed(RouteNames.profile),
      ),
    ];

    final filteredTopics = query.isEmpty
        ? allTopics
        : allTopics
            .where((t) => t.label.toLowerCase().contains(query))
            .toList();

    final filteredQuestions = _questions
        .asMap()
        .entries
        .where(
          (entry) =>
              query.isEmpty ||
              entry.value.question.toLowerCase().contains(query) ||
              entry.value.answer.toLowerCase().contains(query),
        )
        .toList();

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        // 3-button / gesture nav bar: keep content above it.
        top: false,
        child: Column(
          children: [
            const AccountTopBar(title: 'Help & support'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                children: [
                  // Search Bar
                  Container(
                    decoration: BoxDecoration(
                      color: surfaceBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: border, width: 1),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(fontSize: 13.5, color: textPrimary),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: textMuted,
                        ),
                        hintText: 'Search for help',
                        hintStyle: TextStyle(fontSize: 13.5, color: textMuted),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 13,
                        ),
                      ),
                    ),
                  ),

                  if (recent != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border, width: 1),
                        boxShadow: HomeDesignTokens.cardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const AccountSectionOverline(
                            'YOUR RECENT BOOKING',
                            padding: EdgeInsets.only(bottom: 10),
                          ),
                          Row(
                            children: [
                              Container(
                                width: 44,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 5),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.backgroundDark
                                      : AccountTokens.iconTileGray,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      BookingFormatters.monthAbbrev(
                                        recent.bookingDate,
                                      ),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: textMuted,
                                      ),
                                    ),
                                    Text(
                                      BookingFormatters.dayNumber(
                                        recent.bookingDate,
                                      ),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        height: 1.15,
                                        color: textPrimary,
                                      ),
                                    ),
                                    Text(
                                      BookingFormatters.weekdayAbbrev(
                                        recent.bookingDate,
                                      ),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      recent.salonName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${BookingFormatters.formatTime(recent.slotFrom)} · ${recent.effectiveBookingCode}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 40,
                            child: TextButton(
                              onPressed: () {
                                Navigator.of(context, rootNavigator: true).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        BookingDetailsPage(appointment: recent),
                                  ),
                                );
                              },
                              style: TextButton.styleFrom(
                                backgroundColor: isDark
                                    ? const Color(0xFF1F2D3D)
                                    : AccountTokens.iceBg,
                                foregroundColor: AccountTokens.badgeBlueText,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text(
                                'Get help with this booking',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (filteredTopics.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const AccountSectionOverline('TOPICS'),
                    AccountGroupedCard(
                      children: filteredTopics
                          .map(
                            (topic) => InkWell(
                              onTap: topic.onTap,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        topic.label,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: textMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],

                  if (filteredQuestions.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const AccountSectionOverline('POPULAR QUESTIONS'),
                    AccountGroupedCard(
                      children: filteredQuestions.map((entry) {
                        final idx = entry.key;
                        final q = entry.value;
                        final expanded = _expandedQuestions.contains(idx);
                        return InkWell(
                          onTap: () {
                            setState(() {
                              if (expanded) {
                                _expandedQuestions.remove(idx);
                              } else {
                                _expandedQuestions.add(idx);
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        q.question,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      expanded
                                          ? Icons.keyboard_arrow_up_rounded
                                          : Icons.keyboard_arrow_down_rounded,
                                      size: 20,
                                      color: textMuted,
                                    ),
                                  ],
                                ),
                                if (expanded) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    q.answer,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.45,
                                      color: textMuted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  const SizedBox(height: 20),
                  const AccountSectionOverline('CONTACT US'),
                  AccountGroupedCard(
                    children: [
                      if (recent?.storePhone != null &&
                          recent!.storePhone!.trim().isNotEmpty)
                        _ContactRow(
                          overline: '${recent.salonName} · your salon',
                          value: _displayPhone(recent.storePhone!.trim()),
                          helper: 'For directions, timing or service questions',
                          actionLabel: 'Call',
                          onPressed: () =>
                              _launchPhone(recent.storePhone!.trim()),
                        ),
                      _ContactRow(
                        overline: 'GloUp customer support',
                        value: '+91 80 4718 2200',
                        helper: 'Every day, 9 AM – 9 PM',
                        actionLabel: 'Call',
                        onPressed: () => _launchPhone('+918047182200'),
                      ),
                      _ContactRow(
                        overline: 'Email',
                        value: 'support@gloup.in',
                        helper: 'We reply within 24 hours',
                        actionLabel: 'Write',
                        onPressed: () => _launchEmail('support@gloup.in'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // GloUp Chat Coming Soon Banner
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1D2632)
                          : AccountTokens.iceBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF314459)
                            : AccountTokens.iceBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'GloUp chat',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Chat with our team right inside the app',
                                style:
                                    TextStyle(fontSize: 12, color: textMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color:
                                isDark ? AppColors.surfaceDark : Colors.white,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: border),
                          ),
                          child: Text(
                            'Coming soon',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: textMuted,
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
    );
  }
}

class _ContactRow extends StatelessWidget {
  final String overline;
  final String value;
  final String helper;
  final String actionLabel;
  final VoidCallback onPressed;

  const _ContactRow({
    required this.overline,
    required this.value,
    required this.helper,
    required this.actionLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final textMuted =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  overline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: textMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  helper,
                  style: TextStyle(fontSize: 11.5, color: textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          TextButton(
            onPressed: onPressed,
            style: TextButton.styleFrom(
              backgroundColor:
                  isDark ? const Color(0xFF1F2D3D) : AccountTokens.iceBg,
              foregroundColor: AccountTokens.badgeBlueText,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: Size.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Legacy tile reused by `Settings` (`settings.dart`).
class ProfileListTile extends StatelessWidget {
  const ProfileListTile({
    super.key,
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title, icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      visualDensity: const VisualDensity(vertical: -2),
      tileColor: isDarkMode ? AppColors.surfaceDark : AppColors.white,
      leading: SvgPicture.asset(
        icon,
        height: 24,
        width: 24,
        colorFilter: ColorFilter.mode(
          isDarkMode ? AppColors.textPrimaryDark : AppColors.black,
          BlendMode.srcIn,
        ),
      ),
      title: Text(
        title.capitalize(),
        style: context.textTheme.bodySmall?.copyWith(
          color: isDarkMode ? AppColors.textPrimaryDark : AppColors.black,
          fontSize: 16,
          fontWeight: FontWeight.w300,
        ),
      ),
    );
  }
}
