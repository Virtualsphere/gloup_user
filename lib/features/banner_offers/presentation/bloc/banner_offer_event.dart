import 'package:equatable/equatable.dart';
import 'package:tressy/features/home/domain/entities/filter_state.dart';

abstract class BannerOfferEvent extends Equatable {
  const BannerOfferEvent();

  @override
  List<Object?> get props => [];
}

class LoadBannerOffersEvent extends BannerOfferEvent {
  const LoadBannerOffersEvent({
    this.bannerId,
    required this.latitude,
    required this.longitude,
  });

  final String? bannerId;
  final double latitude;
  final double longitude;

  @override
  List<Object?> get props => [bannerId, latitude, longitude];
}

class ChangeBannerOfferFilterEvent extends BannerOfferEvent {
  const ChangeBannerOfferFilterEvent({
    this.dealFilter,
    this.sort,
    this.filters,
  });

  final String? dealFilter;
  final String? sort;
  final FilterState? filters;

  @override
  List<Object?> get props => [dealFilter, sort, filters];
}

class LoadMoreBannerOffersEvent extends BannerOfferEvent {
  const LoadMoreBannerOffersEvent();
}

class RefreshBannerOffersEvent extends BannerOfferEvent {
  const RefreshBannerOffersEvent();
}
