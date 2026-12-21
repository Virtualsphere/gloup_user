import 'package:tressy/features/booking_confirmation/domain/entities/order_entity.dart';

/// Request payload for creating an order
class CreateOrderRequest {
  final String bookingDate;
  final int slotId;
  final List<Map<String, dynamic>> services;
  final bool isCombo;
  final String bookingFor;
  final int? guestId;
  final int? professionalId;
  final dynamic storeId;
  final double gst;
  final double platformFee;
  final double serviceAmount;
  final double serviceDiscount;
  final double? couponDiscount;
  final int? couponId;
  final String? couponCode;
  final double walletAmountUsed;
  final double finalAmount;
  final String customerName;
  final String customerPhone;
  final String customerEmail;
  final double? lat;
  final double? lng;

  const CreateOrderRequest({
    required this.bookingDate,
    required this.slotId,
    required this.services,
    required this.isCombo,
    required this.bookingFor,
    this.guestId,
    this.professionalId,
    required this.storeId,
    required this.gst,
    required this.platformFee,
    required this.serviceAmount,
    required this.serviceDiscount,
    this.couponDiscount,
    this.couponId,
    this.couponCode,
    required this.walletAmountUsed,
    required this.finalAmount,
    required this.customerName,
    required this.customerPhone,
    required this.customerEmail,
    this.lat,
    this.lng,
  });

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {
      'booking_date': bookingDate,
      'slot_id': slotId,
      'services': services,
      'is_combo': isCombo,
      'booking_for': bookingFor,
      'store_id': storeId,
      'gst': gst,
      'platform_fee': platformFee,
      'amount': finalAmount,
      'payment_status': 'pending',
      'status': 'pending',
      // Coupon flag only — line-item promos are already baked into DB prices.
      'is_discounted': couponId != null,
      'discounted_amount': couponDiscount ?? 0,
      'discount_id': couponId,
      'wallet_amount_used': walletAmountUsed,
      'is_wallet': walletAmountUsed > 0,
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'customer_email': customerEmail,
    };

    if (lat != null) data['lat'] = lat;
    if (lng != null) data['lng'] = lng;
    if (guestId != null) data['guest_id'] = guestId;
    if (professionalId != null) data['professional_id'] = professionalId;
    if (couponCode != null) data['coupon_code'] = couponCode;
    if (couponDiscount != null) data['coupon_discount_amount'] = couponDiscount;

    return data;
  }
}

/// Response model for create order API
class OrderModel extends OrderEntity {
  const OrderModel({
    required super.orderId,
    required super.razorpayOrderId,
    required super.amount,
    required super.currency,
    required super.bookingDate,
    required super.status,
    super.paidByWallet = false,
    super.walletDeducted = 0.0,
    super.confirmationData,
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawConfirm = json['confirmation_data'];
    return OrderModel(
      orderId: json['order_id'] ?? 0,
      razorpayOrderId: json['razorpay_order_id'] ?? '',
      amount: (json['amount'] ?? 0).toDouble(),
      currency: json['currency'] ?? 'INR',
      bookingDate: json['booking_date'] ?? '',
      status: json['status'] ?? 'pending',
      paidByWallet: json['paid_by_wallet'] == true,
      walletDeducted: (json['wallet_deducted'] ?? 0).toDouble(),
      confirmationData: rawConfirm is Map<String, dynamic>
          ? PaymentConfirmationData.fromJson(rawConfirm)
          : null,
    );
  }

  OrderEntity toEntity() {
    return OrderEntity(
      orderId: orderId,
      razorpayOrderId: razorpayOrderId,
      amount: amount,
      currency: currency,
      bookingDate: bookingDate,
      status: status,
      paidByWallet: paidByWallet,
      walletDeducted: walletDeducted,
      confirmationData: confirmationData,
    );
  }
}
