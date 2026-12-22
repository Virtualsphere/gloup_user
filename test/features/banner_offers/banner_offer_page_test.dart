import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tressy/features/banner_offers/data/datasources/banner_offer_remote_datasource.dart';
import 'package:tressy/features/banner_offers/domain/entities/banner_offer_entity.dart';
import 'package:tressy/features/banner_offers/presentation/bloc/banner_offer_bloc.dart';
import 'package:tressy/features/banner_offers/presentation/bloc/banner_offer_state.dart';
import 'package:tressy/features/banner_offers/presentation/pages/banner_offer_page.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';

import '../../helpers/widget_test_helpers.dart';

class _FakeBannerOfferRemoteDataSource implements BannerOfferRemoteDataSource {
  _FakeBannerOfferRemoteDataSource(this.handler);

  final Future<BannerOfferResponseEntity> Function({
    String? bannerId,
    required double latitude,
    required double longitude,
    int page,
    int limit,
    String sort,
    String dealFilter,
    String? gender,
    double? minRating,
    int? maxPrice,
    double? maxDistance,
  }) handler;

  @override
  Future<BannerOfferResponseEntity> getBannerOffers({
    String? bannerId,
    required double latitude,
    required double longitude,
    int page = 1,
    int limit = 10,
    String sort = 'biggest_discount',
    String dealFilter = 'all',
    String? gender,
    double? minRating,
    int? maxPrice,
    double? maxDistance,
  }) {
    return handler(
      bannerId: bannerId,
      latitude: latitude,
      longitude: longitude,
      page: page,
      limit: limit,
      sort: sort,
      dealFilter: dealFilter,
      gender: gender,
      minRating: minRating,
      maxPrice: maxPrice,
      maxDistance: maxDistance,
    );
  }
}

BannerOfferResponseEntity _sampleResponse({
  String dealFilter = 'all',
  int totalRecords = 214,
}) {
  return BannerOfferResponseEntity(
    campaign: BannerCampaignEntity(
      bannerId: 131,
      title: 'Festive Glow-Up',
      eyebrow: 'GLOUP · FESTIVE GLOW-UP',
      headlinePrefix: 'Services from',
      heroPriceLabel: '₹9',
      subtitle: 'Up to 60% off at 200+ salons across Chennai, Bengaluru & Hyderabad',
      endsAt: DateTime.now().add(const Duration(days: 4, hours: 12, minutes: 36)),
      tillLabel: 'Till 20 Dec',
      collageImages: const [],
      perks: const [
        CampaignPerkEntity(
          title: '₹9',
          subtitle: 'Threading & trims on your first visit',
        ),
        CampaignPerkEntity(
          title: '60%',
          subtitle: 'Off hair, skin & spa menus',
        ),
        CampaignPerkEntity(
          title: 'Free',
          subtitle: 'Hair spa on bills above ₹1,499',
          isAccent: true,
        ),
      ],
      signatureSectionEyebrow: 'HANDPICKED',
      signatureSectionTitle: 'Signature salons',
      allOffersEyebrow: 'ALL OFFERS',
      allOffersSuffix: 'salons on Festive Glow-Up',
      terms:
          '₹9 deal valid once per user on the first booking, on selected services.',
      shareText: 'Check out GloUp Festive Glow-Up!',
    ),
    signatureSalons: const [
      BannerOfferSalonEntity(
        id: '950',
        salonName: 'Glamour Studio',
        salonImage: '',
        rating: 4.8,
        reviewCount: 410,
        distanceKm: 1.2,
        area: 'Anna Nagar',
        city: 'Chennai',
        salonType: 'Unisex',
        isSignature: true,
        dealsCount: 3,
        nextSlotShort: '12:30 PM',
        featuredDeals: [
          BannerSalonDealEntity(
            name: 'Haircut & blow dry',
            discountedPrice: 9,
            originalPrice: 499,
          ),
          BannerSalonDealEntity(
            name: 'Hydra facial',
            discountedPrice: 899,
            originalPrice: 2199,
          ),
        ],
      ),
    ],
    allOfferSalons: [
      const BannerOfferSalonEntity(
        id: '947',
        salonName: 'Kutz & Kurls',
        salonImage: '',
        rating: 4.6,
        reviewCount: 320,
        distanceKm: 1.6,
        area: 'Shanti Colony',
        city: 'Chennai',
        salonType: 'Unisex',
        highlightDeal: BannerHighlightDealEntity(
          badgeText: '₹9',
          isFlatPrice: true,
          serviceName: 'Beard trim',
          discountedPrice: 9,
          originalPrice: 149,
        ),
        moreDealsLabel: '+ 4 more deals up to 55% off',
      ),
      if (dealFilter == 'all')
        const BannerOfferSalonEntity(
          id: '948',
          salonName: 'Bloom Beauty Lounge',
          salonImage: '',
          rating: 4.5,
          reviewCount: 240,
          distanceKm: 0.9,
          area: 'Anna Nagar',
          city: 'Chennai',
          salonType: 'Female only',
          highlightDeal: BannerHighlightDealEntity(
            badgeText: '60%',
            isFlatPrice: false,
            serviceName: 'Aroma body spa',
            discountedPrice: 1199,
            originalPrice: 2999,
            discountPercent: 60,
          ),
          moreDealsLabel: '+ Free hair spa above ₹1,499',
        ),
    ],
    page: 1,
    limit: 10,
    totalRecords: totalRecords,
    totalPages: 1,
  );
}

FavoritesBloc _favoritesBloc() {
  final bloc = MockFavoritesBloc();
  stubBlocBase<FavoritesBloc, FavoritesState>(bloc, const FavoritesState());
  when(() => bloc.add(any())).thenReturn(null);
  return bloc;
}

void main() {
  setUpAll(() async {
    registerWidgetTestFallbacks();
    await initWidgetTestStorage(preferences: {'is_logged_in': false});
  });

  group('BannerOfferPage & BannerOfferBloc', () {
    testWidgets(
      'renders full backend-driven Festive Glow-Up sections cleanly at 390x844',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        String? lastFilter;
        final remote = _FakeBannerOfferRemoteDataSource(
          ({
            bannerId,
            required latitude,
            required longitude,
            page = 1,
            limit = 10,
            sort = 'biggest_discount',
            dealFilter = 'all',
            gender,
            minRating,
            maxPrice,
            maxDistance,
          }) async {
            lastFilter = dealFilter;
            return _sampleResponse(
              dealFilter: dealFilter,
              totalRecords: dealFilter == 'deals_9' ? 1 : 214,
            );
          },
        );
        final bloc = BannerOfferBloc(remoteDataSource: remote);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => BlocProvider<FavoritesBloc>.value(
              value: _favoritesBloc(),
              child: MaterialApp(
                home: BannerOfferPage(
                  bannerId: '131',
                  latitude: 22.7196,
                  longitude: 75.8577,
                  bloc: bloc,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(bloc.state.status, BannerOfferStatus.loaded);
        expect(find.text('GLOUP · FESTIVE GLOW-UP'), findsOneWidget);
        expect(find.text('Services from'), findsOneWidget);
        expect(find.byKey(const Key('banner_perk_strip')), findsOneWidget);
        expect(find.text('Signature salons'), findsOneWidget);
        expect(find.text('Glamour Studio'), findsOneWidget);
        expect(find.text('Haircut & blow dry'), findsOneWidget);
        expect(find.text('214 salons on Festive Glow-Up'), findsOneWidget);

        // Scroll outer vertical list to All Offers & verify quick filter triggers backend fetch.
        await tester.scrollUntilVisible(
          find.text('Bloom Beauty Lounge'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Kutz & Kurls'), findsOneWidget);
        expect(find.text('Bloom Beauty Lounge'), findsOneWidget);
        expect(find.text('Aroma body spa'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Filters'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.scrollUntilVisible(
          find.text('₹9 deals'),
          150,
          scrollable: find.ancestor(
            of: find.text('Filters'),
            matching: find.byType(Scrollable),
          ).first,
        );
        await tester.tap(find.text('₹9 deals'));
        await tester.pump();
        await tester.pump();

        expect(lastFilter, 'deals_9');
        expect(find.text('1 salons on Festive Glow-Up'), findsOneWidget);
        expect(find.text('Kutz & Kurls'), findsOneWidget);
        expect(find.text('Bloom Beauty Lounge'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        unawaited(bloc.close());
        await tester.pump();
      },
    );

    testWidgets('shows failure retry when backend fails on initial load',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      int attempts = 0;
      final remote = _FakeBannerOfferRemoteDataSource(
        ({
          bannerId,
          required latitude,
          required longitude,
          page = 1,
          limit = 10,
          sort = 'biggest_discount',
          dealFilter = 'all',
          gender,
          minRating,
          maxPrice,
          maxDistance,
        }) async {
          attempts++;
          if (attempts == 1) {
            throw Exception('Server unavailable');
          }
          return _sampleResponse();
        },
      );
      final bloc = BannerOfferBloc(remoteDataSource: remote);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => BlocProvider<FavoritesBloc>.value(
            value: _favoritesBloc(),
            child: MaterialApp(
              home: BannerOfferPage(
                bannerId: '131',
                latitude: 22.7196,
                longitude: 75.8577,
                bloc: bloc,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Try again'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();

      expect(attempts, 2);
      expect(find.text('Signature salons'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      unawaited(bloc.close());
      await tester.pump();
    });
  });
}
