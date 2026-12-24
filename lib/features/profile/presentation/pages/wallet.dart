import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/utils/json_parse.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/features/profile/domain/entities/profile_entity.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/features/profile/presentation/widgets/account_ui_components.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';

class WalletTransactionItem {
  final int id;
  final String type; // 'credit' | 'debit'
  final double amount;
  final String description;
  final String formattedDate;

  const WalletTransactionItem({
    required this.id,
    required this.type,
    required this.amount,
    required this.description,
    required this.formattedDate,
  });

  bool get isCredit => type.toLowerCase() == 'credit';

  static final _ref = RegExp(r'GLU-\d+$');

  /// "Paid · Kutz & Kurls", without the booking number.
  String get title {
    final old = RegExp(r'^Paid via GloUp Wallet for booking GLU-\d+$');
    if (old.hasMatch(description)) return 'Paid · GloUp Wallet';
    if (RegExp(r'^Refund for booking #\d+$').hasMatch(description)) {
      return 'Refund';
    }
    final parts = description.split(' · ');
    if (parts.length > 1 && _ref.hasMatch(parts.last)) {
      return parts.sublist(0, parts.length - 1).join(' · ');
    }
    return description;
  }

  /// "GLU-5622" for a booking line, shown on the second line.
  String? get bookingRef {
    final match = RegExp(r'GLU-\d+|#(\d+)$').firstMatch(description);
    if (match == null) return null;
    final id = match.group(1);
    return id != null ? 'GLU-$id' : match.group(0);
  }

  factory WalletTransactionItem.fromJson(Map<String, dynamic> json) {
    final rawDate = (json['raw_date'] ?? json['date'])?.toString() ?? '';
    return WalletTransactionItem(
      id: JsonParse.toInt(json['id']),
      type: json['type']?.toString().toLowerCase() ?? 'credit',
      amount: JsonParse.toDouble(
        json['transaction_amount'] ?? json['amount'],
      ),
      description: json['description']?.toString().trim() ?? 'Wallet update',
      formattedDate: _formatTxDate(rawDate),
    );
  }

  static String _formatTxDate(String raw) {
    if (raw.trim().isEmpty) return '';
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed != null) {
      return DateFormat('d MMM').format(parsed.toLocal());
    }
    try {
      final usParsed = DateFormat('MM/dd/yyyy, HH:mm:ss').parse(raw.trim());
      return DateFormat('d MMM').format(usParsed);
    } catch (_) {
      return raw.split(',').first.trim();
    }
  }
}

enum _TxFilter { all, credits, debits }

/// Figma section `10 · Account, wallet & support` — `31 Wallet` (node `76-2`).
class Wallet extends StatefulWidget {
  final double? initialBalanceOverride;
  final List<WalletTransactionItem>? initialTransactionsOverride;
  final Future<List<WalletTransactionItem>> Function()? onLoadTransactions;

  const Wallet({
    super.key,
    this.initialBalanceOverride,
    this.initialTransactionsOverride,
    this.onLoadTransactions,
  });

  @override
  State<Wallet> createState() => _WalletState();
}

class _WalletState extends State<Wallet> {
  static const List<int> _quickAmounts = [500, 1000, 2000];

  int _selectedQuickAmount = 1000;
  _TxFilter _filter = _TxFilter.all;
  bool _loading = true;
  bool _processingTopUp = false;
  double _balance = 0;
  List<WalletTransactionItem> _transactions = const [];

  Razorpay? _razorpay;
  int? _pendingTopUpAmount;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  void _ensureRazorpay() {
    if (_razorpay != null) return;
    _razorpay = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _handleRazorpaySuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _handleRazorpayError);
  }

  @override
  void dispose() {
    _razorpay?.clear();
    super.dispose();
  }

  Future<void> _initData() async {
    if (widget.initialBalanceOverride != null) {
      _balance = widget.initialBalanceOverride!;
    } else {
      try {
        final profileState = context.read<ProfileBloc>().state;
        final profile = _profileFromState(profileState);
        if (profile != null) {
          _balance = double.tryParse(profile.wallet.trim()) ?? 0;
        }
      } catch (_) {}
    }

    if (widget.initialTransactionsOverride != null) {
      setState(() {
        _transactions = widget.initialTransactionsOverride!;
        _loading = false;
      });
      return;
    }

    await _refreshWallet();
  }

  ProfileEntity? _profileFromState(ProfileState state) {
    if (state is ProfileLoaded) return state.profile;
    if (state is ProfileUpdating) return state.profile;
    if (state is ProfileUpdateSuccess) return state.profile;
    if (state is ProfileUpdateFailure) return state.profile;
    return null;
  }

  Future<void> _refreshWallet() async {
    if (mounted) setState(() => _loading = true);

    try {
      if (widget.onLoadTransactions != null) {
        final items = await widget.onLoadTransactions!();
        if (mounted) {
          setState(() {
            _transactions = items;
            _loading = false;
          });
        }
        return;
      }

      final dio = sl<DioClient>();
      final results = await Future.wait<Response<dynamic>?>([
        dio
            .post(ApiRoutes.getWalletAmount)
            .then<Response<dynamic>?>((r) => r, onError: (_) => null),
        dio
            .post(ApiRoutes.getWalletTransactions)
            .then<Response<dynamic>?>((r) => r, onError: (_) => null),
      ]);

      double? fetchedBalance;
      final walletRes = results[0];
      if (walletRes != null && walletRes.data is Map) {
        final data = walletRes.data['data'];
        if (data is Map) {
          fetchedBalance = JsonParse.toDoubleOrNull(data['wallet']);
        } else {
          fetchedBalance = JsonParse.toDoubleOrNull(data);
        }
      }

      List<WalletTransactionItem> txList = const [];
      final txRes = results[1];
      if (txRes != null && txRes.data is Map) {
        final rawList = txRes.data['data'];
        if (rawList is List) {
          txList = rawList
              .whereType<Map<String, dynamic>>()
              .map(WalletTransactionItem.fromJson)
              .toList();
        }
      }

      if (!mounted) return;
      setState(() {
        if (fetchedBalance != null) _balance = fetchedBalance;
        _transactions = txList;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleRazorpaySuccess(PaymentSuccessResponse response) async {
    final amount = _pendingTopUpAmount;
    _pendingTopUpAmount = null;
    if (amount == null || amount <= 0) return;

    try {
      await sl<DioClient>().post(
        ApiRoutes.addWallet,
        data: {
          'amount': amount,
          'response': {
            'razorpay_order_id': response.orderId ?? '',
            'razorpay_payment_id': response.paymentId ?? '',
            'razorpay_signature': response.signature ?? '',
          },
        },
      );
      if (!mounted) return;
      try {
        context.read<ProfileBloc>().add(const RefreshProfileEvent());
      } catch (_) {}
      CustomToast.showSuccess(
        context,
        '${BookingFormatters.rupees(amount)} added to your GloUp wallet!',
      );
      await _refreshWallet();
    } catch (_) {
      if (!mounted) return;
      CustomToast.showError(
        context,
        'Payment succeeded, could not confirm wallet credit.',
      );
    } finally {
      if (mounted) setState(() => _processingTopUp = false);
    }
  }

  void _handleRazorpayError(PaymentFailureResponse response) {
    _pendingTopUpAmount = null;
    if (!mounted) return;
    setState(() => _processingTopUp = false);
    CustomToast.showError(
      context,
      response.message ?? 'Wallet top-up cancelled.',
    );
  }

  Future<void> _startTopUp(int amount) async {
    if (amount < 1 || _processingTopUp) return;
    setState(() => _processingTopUp = true);

    try {
      ProfileEntity? profile;
      try {
        profile = _profileFromState(context.read<ProfileBloc>().state);
      } catch (_) {}

      final res = await sl<DioClient>().post(
        ApiRoutes.createWalletOrder,
        data: {'amount': amount},
      );
      final orderId = res.data?['data']?['order_id']?.toString() ?? '';
      if (orderId.isEmpty) {
        throw Exception('Invalid wallet order response');
      }

      _pendingTopUpAmount = amount;
      _ensureRazorpay();
      _razorpay!.open({
        'key': ApiRoutes.razorpayKey,
        'amount': amount * 100,
        'currency': 'INR',
        'name': 'GloUp',
        'description': 'Add money to GloUp wallet',
        'order_id': orderId,
        'prefill': {
          if (profile != null && profile.phone > 0)
            'contact': profile.phone.toString(),
          if (profile != null && profile.email.isNotEmpty)
            'email': profile.email,
        },
      });
    } catch (_) {
      _pendingTopUpAmount = null;
      if (mounted) {
        setState(() => _processingTopUp = false);
        CustomToast.showError(
          context,
          'Could not initiate wallet top-up. Please try again.',
        );
      }
    }
  }

  Future<void> _openAddMoneySheet({int? presetAmount}) async {
    final controller = TextEditingController(
      text: (presetAmount ?? _selectedQuickAmount).toString(),
    );

    final chosen = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final bg = isDark ? AppColors.surfaceDark : Colors.white;
        final textPrimary =
            isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
        final textMuted =
            isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;
        final border =
            isDark ? AppColors.borderDark : const Color(0xFFDDE2EA);

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: SafeArea(
              top: false,
              child: StatefulBuilder(
                builder: (ctx, setSheetState) {
                  final parsed = int.tryParse(controller.text.trim()) ?? 0;
                  return Column(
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
                        'Add money to GloUp wallet',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Instant top-up via UPI, cards & netbanking',
                        style: TextStyle(fontSize: 12.5, color: textMuted),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: controller,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(5),
                        ],
                        onChanged: (_) => setSheetState(() {}),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                        decoration: InputDecoration(
                          prefixText: '₹ ',
                          prefixStyle: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                          hintText: 'Enter amount',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AccountTokens.darkCard,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: _quickAmounts.map((amt) {
                          final selected = parsed == amt;
                          return ChoiceChip(
                            label: Text('+ ${BookingFormatters.rupees(amt)}'),
                            selected: selected,
                            onSelected: (_) {
                              controller.text = amt.toString();
                              setSheetState(() {});
                            },
                            selectedColor: AccountTokens.iceBg,
                            labelStyle: TextStyle(
                              fontSize: 12.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: textPrimary,
                            ),
                            side: BorderSide(
                              color: selected ? AccountTokens.darkCard : border,
                            ),
                            shape: const StadiumBorder(),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: parsed >= 1
                              ? () => Navigator.of(ctx).pop(parsed)
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AccountTokens.darkCard,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            parsed >= 1
                                ? 'Proceed to add ${BookingFormatters.rupees(parsed)}'
                                : 'Enter amount',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );

    controller.dispose();
    if (chosen == null || chosen < 1 || !mounted) return;
    await _startTopUp(chosen);
  }

  Future<void> _openHowItWorksSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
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
                      color: isDark ? Colors.white24 : const Color(0xFFD5DAE1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'How GloUp wallet works',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AccountTokens.darkCard,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  '• Added funds and refunds credit instantly to your GloUp wallet.\n'
                  '• Toggle GloUp Cash on the Review & Confirm screen to pay full or partial booking amounts.\n'
                  '• Wallet balance never expires for self-loaded amounts and is non-transferable.',
                  style: TextStyle(fontSize: 13.5, height: 1.55),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openFilterSheet() async {
    final chosen = await showModalBottomSheet<_TxFilter>(
      context: context,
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
                  const Text(
                    'Filter transactions',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in const [
                    (_TxFilter.all, 'All transactions'),
                    (_TxFilter.credits, 'Credits only (+ ₹)'),
                    (_TxFilter.debits, 'Debits only (− ₹)'),
                  ])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(entry.$2),
                      trailing: _filter == entry.$1
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: AccountTokens.linkBlue,
                            )
                          : null,
                      onTap: () => Navigator.pop(ctx, entry.$1),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (chosen != null && mounted) {
      setState(() => _filter = chosen);
    }
  }

  List<WalletTransactionItem> get _filteredTransactions {
    switch (_filter) {
      case _TxFilter.credits:
        return _transactions.where((e) => e.isCredit).toList();
      case _TxFilter.debits:
        return _transactions.where((e) => !e.isCredit).toList();
      case _TxFilter.all:
        return _transactions;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.backgroundDark : AccountTokens.pageBg;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final textMuted =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;
    final cardBorder =
        isDark ? AppColors.borderDark : AccountTokens.cardBorder;

    final wholeRupees = _balance.floor();
    final decimals =
        ((_balance - wholeRupees) * 100).round().toString().padLeft(2, '0');
    final filtered = _filteredTransactions;

    return Scaffold(
      backgroundColor: pageBg,
      body: Column(
        children: [
          const AccountTopBar(title: 'GloUp wallet'),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshWallet,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  // ── Hero Dark Wallet Card ────────────────────────────────
                  Container(
                    decoration: BoxDecoration(
                      color: AccountTokens.darkCard,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        Positioned(
                          right: -36,
                          top: -28,
                          child: Container(
                            width: 150,
                            height: 150,
                            decoration: const BoxDecoration(
                              color: AccountTokens.darkAccentCircle,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Available balance',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 6),
                              RichText(
                                text: TextSpan(
                                  text: BookingFormatters.rupees(wholeRupees),
                                  style: const TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                    color: Colors.white,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: '.$decimals',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white60,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AccountTokens.darkChipBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'Redeemable at checkout on all salons',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(minHeight: 42),
                                      child: ElevatedButton(
                                        onPressed: _processingTopUp
                                            ? null
                                            : () => _openAddMoneySheet(),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              AccountTokens.skyButton,
                                          foregroundColor:
                                              AccountTokens.darkCard,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                        child: _processingTopUp
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              )
                                            : const FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  'Add money',
                                                  maxLines: 1,
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(minHeight: 42),
                                      child: OutlinedButton(
                                        onPressed: _openHowItWorksSheet,
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.white,
                                          side: const BorderSide(
                                            color: Color(0xFF47505D),
                                            width: 1,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                        child: const FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            'How it works',
                                            maxLines: 1,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ── Quick Top-up Pills ───────────────────────────────────
                  Row(
                    children: _quickAmounts.map((amt) {
                      final selected = _selectedQuickAmount == amt;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: amt == _quickAmounts.last ? 0 : 8,
                          ),
                          child: InkWell(
                            onTap: () {
                              setState(() => _selectedQuickAmount = amt);
                              _openAddMoneySheet(presetAmount: amt);
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: selected
                                    ? (isDark
                                        ? const Color(0xFF1F2D3D)
                                        : AccountTokens.iceBg)
                                    : (isDark
                                        ? AppColors.surfaceDark
                                        : Colors.white),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: selected
                                      ? (isDark
                                          ? Colors.white
                                          : AccountTokens.darkCard)
                                      : cardBorder,
                                  width: selected ? 1.5 : 1,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '+ ${BookingFormatters.rupees(amt)}',
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 20),

                  // ── Transactions Header ──────────────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Transactions',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _openFilterSheet,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          _filter == _TxFilter.all
                              ? 'Filter'
                              : (_filter == _TxFilter.credits
                                  ? 'Credits'
                                  : 'Debits'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AccountTokens.linkBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // ── Transactions List / Empty Card ───────────────────────
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (filtered.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 28,
                      ),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceDark : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: cardBorder),
                        boxShadow: HomeDesignTokens.cardShadow,
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.backgroundDark
                                  : AccountTokens.iceBg,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.receipt_long_outlined,
                              size: 20,
                              color: AccountTokens.linkBlue,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No wallet transactions yet',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Top-ups, cashback and booking refunds will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12.5, color: textMuted),
                          ),
                        ],
                      ),
                    )
                  else
                    AccountGroupedCard(
                      dividerIndent: 58,
                      children: filtered.map((tx) {
                        final isCredit = tx.isCredit;
                        final circleBg = isCredit
                            ? AccountTokens.greenBg
                            : (isDark
                                ? AppColors.backgroundDark
                                : AccountTokens.iconTileGray);
                        final iconColor =
                            isCredit ? AccountTokens.greenText : textMuted;
                        final amountColor =
                            isCredit ? AccountTokens.greenText : textPrimary;
                        final prefix = isCredit ? '+ ' : '− ';

                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: circleBg,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isCredit
                                      ? Icons.add_rounded
                                      : Icons.remove_rounded,
                                  size: 16,
                                  color: iconColor,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tx.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: textPrimary,
                                      ),
                                    ),
                                    if (tx.formattedDate.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        [
                                          if (tx.bookingRef != null)
                                            tx.bookingRef!,
                                          tx.formattedDate,
                                        ].join(' · '),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: textMuted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '$prefix${BookingFormatters.rupees(tx.amount)}',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: amountColor,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
