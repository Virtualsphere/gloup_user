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
    final rawExpiry = json['expiryDate'] as String?;
    return CouponModel(
      id: json['id'] as int? ?? 0,
      code: json['code'] as String? ?? '',
      discountAmount: (json['discountValue'] as num?)?.toInt() ?? 0,
      discountType: json['discountType'] as String? ?? 'flat',
      description: json['description'] as String?,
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
