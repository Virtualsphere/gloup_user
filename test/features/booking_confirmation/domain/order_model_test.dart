import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/booking_confirmation/data/models/order_model.dart';

void main() {
  group('OrderModel.fromJson', () {
    test('parses paid_by_wallet, wallet_deducted and confirmation_data', () {
      final model = OrderModel.fromJson({
        'order_id': 9123,
        'razorpay_order_id': '',
        'amount': 0,
        'currency': 'INR',
        'booking_date': '2026-12-17',
        'status': 'booked',
        'paid_by_wallet': true,
        'wallet_deducted': 107.0,
        'confirmation_data': {
          'orderId': 9123,
          'bookingCode': 'GLU-9123',
          'servicePin': '4821',
          'paymentId': 'wallet_9123',
        },
      });

      expect(model.orderId, 9123);
      expect(model.razorpayOrderId, '');
      expect(model.amount, 0.0);
      expect(model.status, 'booked');
      expect(model.paidByWallet, isTrue);
      expect(model.walletDeducted, 107.0);
      expect(model.confirmationData?.orderId, 9123);
      expect(model.confirmationData?.bookingCode, 'GLU-9123');
      expect(model.confirmationData?.servicePin, '4821');
      expect(model.confirmationData?.paymentId, 'wallet_9123');
    });

    test('defaults wallet payment fields when omitted', () {
      final model = OrderModel.fromJson({
        'order_id': 501,
        'razorpay_order_id': 'order_abc',
        'amount': 35000,
        'currency': 'INR',
        'booking_date': '2026-12-17',
        'status': 'pending',
      });

      expect(model.paidByWallet, isFalse);
      expect(model.walletDeducted, 0.0);
      expect(model.confirmationData, isNull);
    });
  });
}
