import 'package:equatable/equatable.dart';

abstract class CouponEvent extends Equatable {
  const CouponEvent();

  @override
  List<Object?> get props => [];
}

class GetActiveCouponsEvent extends CouponEvent {
  final int? storeId;
  final String? city;

  const GetActiveCouponsEvent({this.storeId, this.city});

  @override
  List<Object?> get props => [storeId, city];
}

class RefreshCouponsEvent extends CouponEvent {
  final int? storeId;
  final String? city;

  const RefreshCouponsEvent({this.storeId, this.city});

  @override
  List<Object?> get props => [storeId, city];
}
