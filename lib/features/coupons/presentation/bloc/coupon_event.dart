import 'package:equatable/equatable.dart';

abstract class CouponEvent extends Equatable {
  const CouponEvent();

  @override
  List<Object?> get props => [];
}

class GetActiveCouponsEvent extends CouponEvent {
  final int? storeId;
  final String? city;
  final List<int>? serviceIds;

  const GetActiveCouponsEvent({this.storeId, this.city, this.serviceIds});

  @override
  List<Object?> get props => [storeId, city, serviceIds];
}

class RefreshCouponsEvent extends CouponEvent {
  final int? storeId;
  final String? city;

  const RefreshCouponsEvent({this.storeId, this.city});

  @override
  List<Object?> get props => [storeId, city];
}
