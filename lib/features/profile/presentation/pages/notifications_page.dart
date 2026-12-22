import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/services/review_service.dart';
import 'package:tressy/core/utils/image_url_resolver.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_bloc.dart';
import 'package:tressy/features/bookings/presentation/pages/booking_details_page.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/features/my_reviews/rate_visit_page.dart';
import 'package:tressy/features/profile/presentation/widgets/account_ui_components.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';

enum NotificationCategory { all, bookings, offers }

class AppNotificationItem {
  final String id;
  final String title;
  final String description;
  final String category; // 'booking' | 'offer' | 'wallet' | 'review'
  final String badgeText;
  final String? imageUrl;
  final DateTime date;
  final bool isWalletCredit;
  final AppointmentEntity? booking;
  final PendingReview? pendingReview;

  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.badgeText,
    required this.date,
    this.imageUrl,
    this.isWalletCredit = false,
    this.booking,
    this.pendingReview,
  });

  bool get isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }
}

/// Figma section `10 · Account, wallet & support` — `32 Notifications` (node `77-2`).
class NotificationsPage extends StatefulWidget {
  final List<AppNotificationItem>? initialItemsOverride;

  const NotificationsPage({super.key, this.initialItemsOverride});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  NotificationCategory _filter = NotificationCategory.all;
  bool _loading = true;
  List<AppNotificationItem> _items = const [];
  Set<String> _readIds = <String>{};

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    _readIds = LocalStorageService.getReadNotificationIds();

    if (widget.initialItemsOverride != null) {
      setState(() {
        _items = widget.initialItemsOverride!;
        _loading = false;
      });
      return;
    }

    setState(() => _loading = true);
    final merged = <AppNotificationItem>[];

    // 1. Live notifications from NotificationLogs (/v2/notifications)
    try {
      final res = await sl<DioClient>().get(ApiRoutes.getNotificationsV2);
      final rawList = res.data?['data'];
      if (rawList is List) {
        for (final row in rawList.whereType<Map<String, dynamic>>()) {
          final id = 'log_${row['id']}';
          final title = row['title']?.toString() ?? 'Notification';
          final desc = row['description']?.toString() ?? '';
          final cat = row['category']?.toString() ?? 'offer';
          final dt = DateTime.tryParse(row['date']?.toString() ?? '') ??
              DateTime.now();
          String? imagePath;
          final rawImg = row['image'];
          if (rawImg is List && rawImg.isNotEmpty) {
            imagePath = rawImg.first?.toString();
          } else if (rawImg is String && rawImg.isNotEmpty) {
            imagePath = rawImg;
          }
          merged.add(
            AppNotificationItem(
              id: id,
              title: title,
              description: desc,
              category: cat,
              badgeText: _monogram(title),
              imageUrl: imagePath != null
                  ? ImageUrlResolver.resolveCdnAsset(
                      path: imagePath,
                      imageBaseUrl: ApiRoutes.imageBaseUrl,
                    )
                  : null,
              date: dt.toLocal(),
              isWalletCredit: cat == 'wallet',
            ),
          );
        }
      }
    } catch (_) {}

    // 2. Contextual notifications from live upcoming / refunded bookings
    if (sl.isRegistered<AppointmentsBloc>()) {
      final apptsState = sl<AppointmentsBloc>().state;
      for (final appt in apptsState.upcoming.take(2)) {
        final slotTime = BookingFormatters.formatTime(appt.slotFrom);
        merged.add(
          AppNotificationItem(
            id: 'upcoming_${appt.id}',
            title:
                'Upcoming booking · ${BookingFormatters.startsInLabel(appt)}',
            description: FeatureFlags.partnerV2Ready
                ? '${appt.salonName} · $slotTime. Show PIN ${appt.effectiveServicePin} at reception.'
                : '${appt.salonName} · $slotTime.',
            category: 'booking',
            badgeText: _monogram(appt.salonName),
            date: DateTime(
              DateTime.now().year,
              DateTime.now().month,
              DateTime.now().day,
              9,
            ),
            booking: appt,
          ),
        );
      }
      for (final appt in apptsState.cancelled
          .where(
            (a) =>
                a.appointmentStatus == 'refunded' ||
                a.refundStatus == 'approved',
          )
          .take(1)) {
        final dt = BookingFormatters.parseDate(appt.bookingDate) ??
            DateTime.now().subtract(const Duration(days: 2));
        final amt = appt.refundAmount ?? appt.payableAmount;
        merged.add(
          AppNotificationItem(
            id: 'refund_${appt.id}',
            title: '${BookingFormatters.rupees(amt)} refund processed',
            description: 'For your cancelled booking at ${appt.salonName}',
            category: 'wallet',
            badgeText: '₹',
            isWalletCredit: true,
            date: dt,
            booking: appt,
          ),
        );
      }
    }

    // 3. Pending unrated completed visits
    try {
      final pending = await ReviewService.fetchPendingReviews();
      for (final p in pending.take(1)) {
        merged.add(
          AppNotificationItem(
            id: 'rate_${p.appointmentId}',
            title: 'How was ${p.storeName}?',
            description:
                'Rate your recent visit and help others choose better.',
            category: 'review',
            badgeText: _monogram(p.storeName),
            date: DateTime.now(),
            pendingReview: p,
          ),
        );
      }
    } catch (_) {}

    merged.sort((a, b) => b.date.compareTo(a.date));

    if (!mounted) return;
    setState(() {
      _items = merged;
      _loading = false;
    });
  }

  static String _monogram(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'GL';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  List<AppNotificationItem> get _filteredItems {
    switch (_filter) {
      case NotificationCategory.bookings:
        return _items
            .where((e) =>
                e.category == 'booking' ||
                e.category == 'review' ||
                e.category == 'wallet')
            .toList();
      case NotificationCategory.offers:
        return _items.where((e) => e.category == 'offer').toList();
      case NotificationCategory.all:
        return _items;
    }
  }

  Future<void> _markAllRead() async {
    final allIds = _items.map((e) => e.id).toSet();
    if (allIds.isEmpty) return;
    await LocalStorageService.markNotificationsRead(allIds);
    if (!mounted) return;
    setState(() => _readIds = {..._readIds, ...allIds});
  }

  Future<void> _markRead(String id) async {
    if (_readIds.contains(id)) return;
    await LocalStorageService.markNotificationsRead([id]);
    if (!mounted) return;
    setState(() => _readIds = {..._readIds, id});
  }

  String _relativeDateLabel(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(d).inDays;
    if (diff == 0) return '';
    if (diff == 1) return 'Yesterday';
    return DateFormat('d MMM').format(dt);
  }

  Future<void> _openRateFromNotification(
    PendingReview pending,
    int stars,
    String notificationId,
  ) async {
    await _markRead(notificationId);
    if (!mounted) return;
    final submitted =
        await Navigator.of(context, rootNavigator: true).push<int?>(
      MaterialPageRoute<int?>(
        builder: (_) => RateVisitPage(
          args: RateVisitArgs.fromPendingReview(
            pending,
            initialRating: stars,
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (submitted != null) {
      CustomToast.showSuccess(context, 'Thanks for your review!');
      await _loadNotifications();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.backgroundDark : AccountTokens.pageBg;
    final headerBg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AccountTokens.cardBorder;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final textMuted =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;

    final filtered = _filteredItems;
    final todayItems = filtered.where((e) => e.isToday).toList();
    final earlierItems = filtered.where((e) => !e.isToday).toList();

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        // 3-button / gesture nav bar: keep content above it.
        top: false,
        child: Column(
          children: [
            AccountTopBar(
              title: 'Notifications',
              trailing: TextButton(
                onPressed: _items.isEmpty ? null : _markAllRead,
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
                child: const Text(
                  'Mark all read',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AccountTokens.linkBlue,
                  ),
                ),
              ),
            ),

            // Filter Pills Strip
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: headerBg,
                border: Border(bottom: BorderSide(color: border, width: 1)),
              ),
              child: Row(
                children: [
                  _FilterChipPill(
                    label: 'All',
                    selected: _filter == NotificationCategory.all,
                    onTap: () =>
                        setState(() => _filter = NotificationCategory.all),
                  ),
                  const SizedBox(width: 8),
                  _FilterChipPill(
                    label: 'Bookings',
                    selected: _filter == NotificationCategory.bookings,
                    onTap: () =>
                        setState(() => _filter = NotificationCategory.bookings),
                  ),
                  const SizedBox(width: 8),
                  _FilterChipPill(
                    label: 'Offers',
                    selected: _filter == NotificationCategory.offers,
                    onTap: () =>
                        setState(() => _filter = NotificationCategory.offers),
                  ),
                ],
              ),
            ),

            // Feed
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? Center(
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
                                    Icons.notifications_none_rounded,
                                    size: 28,
                                    color: AccountTokens.linkBlue,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'No notifications yet',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Booking updates, reminders and offers will show up here.',
                                  textAlign: TextAlign.center,
                                  style:
                                      TextStyle(fontSize: 13, color: textMuted),
                                ),
                              ],
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadNotifications,
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                            children: [
                              if (todayItems.isNotEmpty) ...[
                                const AccountSectionOverline('TODAY'),
                                for (final item in todayItems) ...[
                                  _NotificationCard(
                                    item: item,
                                    unread: !_readIds.contains(item.id),
                                    dateLabel: _relativeDateLabel(item.date),
                                    onTap: () async {
                                      await _markRead(item.id);
                                      if (!context.mounted) return;
                                      if (item.booking != null) {
                                        await Navigator.of(
                                          context,
                                          rootNavigator: true,
                                        ).push(
                                          MaterialPageRoute(
                                            builder: (_) => BookingDetailsPage(
                                              appointment: item.booking!,
                                            ),
                                          ),
                                        );
                                      } else if (item.pendingReview != null) {
                                        await _openRateFromNotification(
                                          item.pendingReview!,
                                          0,
                                          item.id,
                                        );
                                      }
                                    },
                                    onViewBooking: item.booking != null
                                        ? () async {
                                            await _markRead(item.id);
                                            if (!context.mounted) return;
                                            context.go(RouteNames.bookings);
                                          }
                                        : null,
                                    onRateStar: item.pendingReview != null
                                        ? (stars) => _openRateFromNotification(
                                              item.pendingReview!,
                                              stars,
                                              item.id,
                                            )
                                        : null,
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                const SizedBox(height: 8),
                              ],
                              if (earlierItems.isNotEmpty) ...[
                                const AccountSectionOverline('EARLIER'),
                                for (final item in earlierItems) ...[
                                  _NotificationCard(
                                    item: item,
                                    unread: !_readIds.contains(item.id),
                                    dateLabel: _relativeDateLabel(item.date),
                                    onTap: () => _markRead(item.id),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                              ],
                            ],
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = selected
        ? (isDark ? const Color(0xFF1F2D3D) : AccountTokens.iceBg)
        : (isDark ? AppColors.backgroundDark : Colors.white);
    final border = selected
        ? (isDark ? Colors.white : AccountTokens.darkCard)
        : (isDark ? AppColors.borderDark : AccountTokens.cardBorder);
    final textColor =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: textColor,
          ),
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final AppNotificationItem item;
  final bool unread;
  final String dateLabel;
  final VoidCallback onTap;
  final VoidCallback? onViewBooking;
  final ValueChanged<int>? onRateStar;

  const _NotificationCard({
    required this.item,
    required this.unread,
    required this.dateLabel,
    required this.onTap,
    this.onViewBooking,
    this.onRateStar,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = unread
        ? (isDark ? const Color(0xFF1A2634) : AccountTokens.iceBg)
        : (isDark ? AppColors.surfaceDark : Colors.white);
    final border = unread
        ? (isDark ? const Color(0xFF314459) : AccountTokens.iceBorder)
        : (isDark ? AppColors.borderDark : AccountTokens.cardBorder);
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final textMuted =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;

    // Read cards are plain white with a hairline border (Figma 32). The old soft
    // shadow was painted over the transparent container, so it showed through the
    // card as a grey blur.
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: 1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _NotificationLeading(item: item),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 7,
                            height: 7,
                            margin: const EdgeInsets.only(top: 5),
                            decoration: const BoxDecoration(
                              color: AccountTokens.linkBlue,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.description,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: textMuted,
                      ),
                    ),
                    if (onViewBooking != null) ...[
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: onViewBooking,
                        child: const Text(
                          'View booking',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AccountTokens.linkBlue,
                          ),
                        ),
                      ),
                    ],
                    if (onRateStar != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: List.generate(5, (index) {
                          return GestureDetector(
                            onTap: () => onRateStar!(index + 1),
                            child: Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Icon(
                                Icons.star_rounded,
                                size: 22,
                                color: isDark
                                    ? Colors.white24
                                    : const Color(0xFFD1D5DB),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                    if (dateLabel.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        dateLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: AccountTokens.mutedOverline,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationLeading extends StatelessWidget {
  final AppNotificationItem item;
  const _NotificationLeading({required this.item});

  @override
  Widget build(BuildContext context) {
    if (item.imageUrl != null && item.imageUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: CachedNetworkImage(
          imageUrl: item.imageUrl!,
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => _monogramBox(),
          placeholder: (_, __) => _monogramBox(),
        ),
      );
    }
    if (item.isWalletCredit) {
      return Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AccountTokens.greenBg,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: const Text(
          '₹',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AccountTokens.greenText,
          ),
        ),
      );
    }
    return _monogramBox();
  }

  Widget _monogramBox() {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AccountTokens.darkCard,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Text(
        item.badgeText,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}
