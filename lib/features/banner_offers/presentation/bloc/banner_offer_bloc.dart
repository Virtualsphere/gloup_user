import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tressy/features/banner_offers/data/datasources/banner_offer_remote_datasource.dart';
import 'package:tressy/features/banner_offers/presentation/bloc/banner_offer_event.dart';
import 'package:tressy/features/banner_offers/presentation/bloc/banner_offer_state.dart';

class BannerOfferBloc extends Bloc<BannerOfferEvent, BannerOfferState> {
  BannerOfferBloc({required this.remoteDataSource})
      : super(const BannerOfferState()) {
    on<LoadBannerOffersEvent>(_onLoad);
    on<ChangeBannerOfferFilterEvent>(_onChangeFilter);
    on<LoadMoreBannerOffersEvent>(_onLoadMore);
    on<RefreshBannerOffersEvent>(_onRefresh);
  }

  final BannerOfferRemoteDataSource remoteDataSource;

  Future<void> _onLoad(
    LoadBannerOffersEvent event,
    Emitter<BannerOfferState> emit,
  ) async {
    emit(
      state.copyWith(
        status: BannerOfferStatus.loading,
        bannerId: event.bannerId,
        latitude: event.latitude,
        longitude: event.longitude,
        clearError: true,
      ),
    );
    await _fetchPage(emit, page: 1, append: false, initialLoad: true);
  }

  Future<void> _onChangeFilter(
    ChangeBannerOfferFilterEvent event,
    Emitter<BannerOfferState> emit,
  ) async {
    emit(
      state.copyWith(
        dealFilter: event.dealFilter ?? state.dealFilter,
        sort: event.sort ?? state.sort,
        filters: event.filters ?? state.filters,
        isFiltering: true,
        clearError: true,
      ),
    );
    await _fetchPage(emit, page: 1, append: false, initialLoad: false);
  }

  Future<void> _onLoadMore(
    LoadMoreBannerOffersEvent event,
    Emitter<BannerOfferState> emit,
  ) async {
    if (state.isLoadingMore || state.isFiltering || !state.hasMore) return;
    emit(state.copyWith(isLoadingMore: true));
    await _fetchPage(
      emit,
      page: state.page + 1,
      append: true,
      initialLoad: false,
    );
  }

  Future<void> _onRefresh(
    RefreshBannerOffersEvent event,
    Emitter<BannerOfferState> emit,
  ) async {
    await _fetchPage(emit, page: 1, append: false, initialLoad: false);
  }

  Future<void> _fetchPage(
    Emitter<BannerOfferState> emit, {
    required int page,
    required bool append,
    required bool initialLoad,
  }) async {
    try {
      final result = await remoteDataSource.getBannerOffers(
        bannerId: state.bannerId,
        latitude: state.latitude,
        longitude: state.longitude,
        page: page,
        limit: 10,
        sort: state.sort,
        dealFilter: state.dealFilter,
        gender: state.filters.gender?.name,
        minRating: state.filters.minRating,
        maxPrice: state.filters.maxPrice,
        maxDistance: state.filters.maxDistanceKm,
      );

      final combined = append
          ? [...state.offerSalons, ...result.allOfferSalons]
          : result.allOfferSalons;

      emit(
        state.copyWith(
          status: BannerOfferStatus.loaded,
          campaign: result.campaign,
          signatureSalons: result.signatureSalons,
          offerSalons: combined,
          page: result.page,
          totalRecords: result.totalRecords,
          totalPages: result.totalPages,
          isFiltering: false,
          isLoadingMore: false,
          clearError: true,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status:
              initialLoad ? BannerOfferStatus.failure : BannerOfferStatus.loaded,
          isFiltering: false,
          isLoadingMore: false,
          errorMessage: error.toString(),
        ),
      );
    }
  }
}
