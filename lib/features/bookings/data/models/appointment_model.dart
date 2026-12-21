import 'package:tressy/core/utils/json_parse.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';

class AppointmentItemModel {
  final double amount;
  final int serviceId;
  final String serviceName;
  final String serviceDuration;
  final double? listAmount;
  final String? serviceFor;

  const AppointmentItemModel({
    required this.amount,
    required this.serviceId,
    required this.serviceName,
    required this.serviceDuration,
    this.listAmount,
    this.serviceFor,
  });

  factory AppointmentItemModel.fromJson(Map<String, dynamic> json) {
    return AppointmentItemModel(
      amount: JsonParse.toDouble(json['amount']),
      serviceId: JsonParse.toInt(json['service_id']),
      serviceName: json['service_name']?.toString() ?? '',
      serviceDuration: json['service_duration']?.toString() ?? '',
      listAmount: json['list_amount'] == null
          ? null
          : JsonParse.toDouble(json['list_amount']),
      serviceFor: json['service_for']?.toString(),
    );
  }

  AppointmentItemEntity toEntity() => AppointmentItemEntity(
        amount: amount,
        serviceId: serviceId,
        serviceName: serviceName,
        serviceDuration: serviceDuration,
        listAmount: listAmount,
        serviceFor: serviceFor,
      );
}

class AppointmentModel {
  final int id;
  final String bookingDate;
  final double totalAmount;
  final double discountedAmount;
  final String appointmentStatus;
  final String slotFrom;
  final String slotTo;
  final int storeId;
  final String salonName;
  final List<String> images;
  final String addressLine1;
  final String addressLine2;
  final String district;
  final String city;
  final String latitude;
  final String longitude;
  final double averageRating;
  final String status;
  final List<AppointmentItemModel> items;
  final int? slotId;
  final String? storePhone;
  final String? bookingCode;
  final String? servicePin;
  final double gst;
  final double platformFee;
  final bool isWallet;
  final double walletUsed;
  final String? couponCode;
  final String? paymentId;
  final double userRating;
  final double? refundAmount;
  final String? refundMethod;
  final String? refundStatus;
  final String? cancelReason;
  final bool? refundToWallet;

  const AppointmentModel({
    required this.id,
    required this.bookingDate,
    required this.totalAmount,
    required this.discountedAmount,
    required this.appointmentStatus,
    required this.slotFrom,
    required this.slotTo,
    required this.storeId,
    required this.salonName,
    required this.images,
    required this.addressLine1,
    required this.addressLine2,
    required this.district,
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.averageRating,
    required this.status,
    required this.items,
    this.slotId,
    this.storePhone,
    this.bookingCode,
    this.servicePin,
    this.gst = 0,
    this.platformFee = 3,
    this.isWallet = false,
    this.walletUsed = 0,
    this.couponCode,
    this.paymentId,
    this.userRating = 0,
    this.refundAmount,
    this.refundMethod,
    this.refundStatus,
    this.cancelReason,
    this.refundToWallet,
  });

  factory AppointmentModel.fromJson(Map<String, dynamic> json) {
    final common = json['common_data'] as Map<String, dynamic>;
    final rawItems = json['items'] as List<dynamic>? ?? [];

    return AppointmentModel(
      id: JsonParse.toInt(common['id']),
      bookingDate: common['booking_date']?.toString() ?? '',
      totalAmount: JsonParse.toDouble(common['total_amount']),
      // `discounted_amount` / `gst` keep their legacy meaning on the server (price after
      // coupon, GST percent); the bill lines come from the derived keys.
      discountedAmount: JsonParse.toDouble(
          common['coupon_discount'] ?? common['discounted_amount']),
      appointmentStatus: common['appointment_status']?.toString() ?? '',
      slotFrom: common['slot_from']?.toString() ?? '',
      slotTo: common['slot_to']?.toString() ?? '',
      storeId: JsonParse.toInt(common['store_id']),
      salonName: common['name']?.toString() ?? '',
      images: (common['images'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      addressLine1: common['addressLine1']?.toString() ?? '',
      addressLine2: common['addressLine2']?.toString() ?? '',
      district: common['district']?.toString() ?? '',
      city: common['city']?.toString() ?? '',
      latitude: common['latitude']?.toString() ?? '0',
      longitude: common['longitude']?.toString() ?? '0',
      averageRating: JsonParse.toDouble(common['averagerating']),
      status: common['status']?.toString() ?? '',
      items: rawItems
          .map((e) => AppointmentItemModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      slotId: JsonParse.toIntOrNull(common['slot_id']),
      storePhone: common['store_phone']?.toString(),
      bookingCode: common['booking_code']?.toString(),
      servicePin: common['service_pin']?.toString(),
      gst: JsonParse.toDouble(common['gst_amount'] ?? common['gst']),
      platformFee: JsonParse.toDouble(common['platform_fee'], fallback: 3),
      isWallet: common['is_wallet'] == true ||
          common['is_wallet'] == 1 ||
          common['is_wallet']?.toString() == '1',
      walletUsed: JsonParse.toDouble(common['wallet_used']),
      couponCode: common['coupon_code']?.toString(),
      paymentId: common['payment_id']?.toString(),
      userRating: JsonParse.toDouble(common['user_rating']),
      refundAmount: JsonParse.toDoubleOrNull(common['refund_amount']),
      refundMethod: common['refund_method']?.toString(),
      refundStatus: common['refund_status']?.toString(),
      cancelReason: common['cancel_reason']?.toString(),
      refundToWallet: common['refund_to_wallet'] == null
          ? null
          : (common['refund_to_wallet'] == true ||
              common['refund_to_wallet'] == 1 ||
              common['refund_to_wallet']?.toString() == '1'),
    );
  }

  AppointmentEntity toEntity() => AppointmentEntity(
        id: id,
        bookingDate: bookingDate,
        totalAmount: totalAmount,
        discountedAmount: discountedAmount,
        appointmentStatus: appointmentStatus,
        slotFrom: slotFrom,
        slotTo: slotTo,
        storeId: storeId,
        salonName: salonName,
        images: images,
        addressLine1: addressLine1,
        addressLine2: addressLine2,
        district: district,
        city: city,
        latitude: latitude,
        longitude: longitude,
        averageRating: averageRating,
        status: status,
        items: items.map((e) => e.toEntity()).toList(),
        slotId: slotId,
        storePhone: storePhone,
        bookingCode: bookingCode,
        servicePin: servicePin,
        gst: gst,
        platformFee: platformFee,
        isWallet: isWallet,
        walletUsed: walletUsed,
        couponCode: couponCode,
        paymentId: paymentId,
        userRating: userRating,
        refundAmount: refundAmount,
        refundMethod: refundMethod,
        refundStatus: refundStatus,
        cancelReason: cancelReason,
        refundToWallet: refundToWallet,
      );
}
