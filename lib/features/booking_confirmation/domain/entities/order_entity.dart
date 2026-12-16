import 'package:tressy/core/utils/json_parse.dart';

class OrderEntity {
  final int orderId;
  final String razorpayOrderId;
  final double amount;
  final String currency;
  final String bookingDate;
  final String status;
  final bool paidByWallet;
  final double walletDeducted;
  final PaymentConfirmationData? confirmationData;

  const OrderEntity({
    required this.orderId,
    required this.razorpayOrderId,
    required this.amount,
    required this.currency,
    required this.bookingDate,
    required this.status,
    this.paidByWallet = false,
    this.walletDeducted = 0.0,
    this.confirmationData,
  });
}

class PaymentConfirmationData {
  final int orderId;
  final String bookingCode;
  final String servicePin;
  final String? paymentId;
  final DateTime? paidAt;

  const PaymentConfirmationData({
    required this.orderId,
    required this.bookingCode,
    required this.servicePin,
    this.paymentId,
    this.paidAt,
  });

  factory PaymentConfirmationData.fromJson(Map<String, dynamic> json) {
    final orderId = JsonParse.toInt(json['orderId']);
    final rawPin = json['servicePin']?.toString() ?? '';
    return PaymentConfirmationData(
      orderId: orderId,
      bookingCode: json['bookingCode']?.toString() ??
          (orderId > 0 ? 'GLU-$orderId' : 'GLU-BOOKING'),
      servicePin: rawPin.length == 4 ? rawPin : '0000',
      paymentId: json['paymentId']?.toString(),
      paidAt: json['paidAt'] != null
          ? DateTime.tryParse(json['paidAt'].toString())
          : null,
    );
  }
}
