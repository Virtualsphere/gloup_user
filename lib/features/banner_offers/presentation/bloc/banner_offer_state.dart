import 'package:equatable/equatable.dart';
import 'package:tressy/features/banner_offers/domain/entities/banner_offer_entity.dart';
import 'package:tressy/features/home/domain/entities/filter_state.dart';

enum BannerOfferStatus { initial, loading, loaded, failure }

class BannerOfferState extends Equatable {
  const BannerOfferState({
    this.status = BannerOfferStatus.initial,
    this.bannerId,
    this.latitude = 22.7196,
    this.longitude = 75.8577,
    this.campaign,
    this.signatureSalons = const <BannerOfferSalonEntity>[],
    this.offerSalons = const <BannerOfferSalonEntity>[],
    this.page = 1,
    this.totalRecords = 0,
    this.totalPages = 1,
    this.dealFilter = 'all',
    this.sort = 'biggest_discount',
    this.filters = FilterState.empty,
    this.isFiltering = false,
    this.isLoadingMore = false,
    this.errorMessage,
  });

  final BannerOfferStatus status;
  final String? bannerId;
  final double latitude;
  final double longitude;
  final BannerCampaignEntity? campaign;
  final List<BannerOfferSalonEntity> signatureSalons;
  final List<BannerOfferSalonEntity> offerSalons;
  final int page;
  final int totalRecords;
  final int totalPages;
  final String dealFilter;
  final String sort;
  final FilterState filters;
  final bool isFiltering;
  final bool isLoadingMore;
  final String? errorMessage;

  bool get hasMore => page < totalPages;

  BannerOfferState copyWith({
    BannerOfferStatus? status,
    String? bannerId,
    double? latitude,
    double? longitude,
    BannerCampaignEntity? campaign,
    List<BannerOfferSalonEntity>? signatureSalons,
    List<BannerOfferSalonEntity>? offerSalons,
    int? page,
    int? totalRecords,
    int? totalPages,
    String? dealFilter,
    String? sort,
    FilterState? filters,
    bool? isFiltering,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
  }) {
    return BannerOfferState(
      status: status ?? this.status,
      bannerId: bannerId ?? this.bannerId,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      campaign: campaign ?? this.campaign,
      signatureSalons: signatureSalons ?? this.signatureSalons,
      offerSalons: offerSalons ?? this.offerSalons,
      page: page ?? this.page,
      totalRecords: totalRecords ?? this.totalRecords,
      totalPages: totalPages ?? this.totalPages,
      dealFilter: dealFilter ?? this.dealFilter,
      sort: sort ?? this.sort,
      filters: filters ?? this.filters,
      isFiltering: isFiltering ?? this.isFiltering,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        status,
        bannerId,
        latitude,
        longitude,
        campaign,
        signatureSalons,
        offerSalons,
        page,
        totalRecords,
        totalPages,
        dealFilter,
        sort,
        filters,
        isFiltering,
        isLoadingMore,
        errorMessage,
      ];
}
