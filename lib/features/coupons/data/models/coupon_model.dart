import 'package:tressy/core/utils/json_parse.dart';
import 'package:tressy/features/coupons/domain/entities/coupon_entity.dart';

class CouponModel extends CouponEntity {
  const CouponModel({
    required super.id,
    required super.code,
    required super.discountAmount,
    super.discountType,
    super.description,
    super.expiryDate,
  });

  factory CouponModel.fromJson(Map<String, dynamic> json) {
    final rawExpiry = json['expiryDate']?.toString();
    return CouponModel(
      id: JsonParse.toInt(json['id']),
      code: json['code']?.toString() ?? '',
      discountAmount: JsonParse.toInt(json['discountValue']),
      discountType: json['discountType']?.toString() ?? 'flat',
      description: json['description']?.toString(),
      expiryDate: rawExpiry != null ? DateTime.tryParse(rawExpiry) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'discount_value': discountAmount,
      'discountType': discountType,
    };
  }
}
