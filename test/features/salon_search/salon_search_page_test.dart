import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/error/failures.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/features/category/domain/entities/category_entity.dart';
import 'package:tressy/features/category/presentation/bloc/category_bloc.dart';
import 'package:tressy/features/category/presentation/bloc/category_state.dart';
import 'package:tressy/features/home/data/datasources/service_discovery_datasource.dart';
import 'package:tressy/features/home/data/models/service_category_model.dart';
import 'package:tressy/features/map_markers/data/models/map_marker_models.dart';
import 'package:tressy/features/map_markers/domain/entities/map_marker_entities.dart';
import 'package:tressy/features/salon_search/domain/repositories/search_repository.dart';
import 'package:tressy/features/salon_search/domain/usecases/get_nearby_salons_usecase.dart';
import 'package:tressy/features/salon_search/domain/usecases/search_salons_usecase.dart';
import 'package:tressy/features/salon_search/presentation/bloc/search_bloc.dart';
import 'package:tressy/features/salon_search/presentation/pages/salon_search_page.dart';
import 'package:tressy/shared/data/models/salon_model.dart';
import 'package:tressy/shared/domain/entities/offer_badge.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/shared/domain/repositories/salon_repository.dart';
import 'package:tressy/shared/domain/usecases/get_salons_usecase.dart';
import 'package:tressy/shared/widgets/category_image.dart';
import 'package:tressy/shared/widgets/hd_cached_network_image.dart';

import '../../helpers/widget_test_helpers.dart';

class _MockDioClient extends Mock implements DioClient {}

class _MockServiceDiscoveryDataSource extends Mock
    implements ServiceDiscoveryDataSource {}

class _FakeSearchRepo implements SearchRepository {
  final List<SalonEntity> searchResults;
  final List<SalonEntity> nearbyResults;

  _FakeSearchRepo({
    required this.searchResults,
    required this.nearbyResults,
  });

  @override
  Future<Either<Failure, List<SalonEntity>>> getNearbySalons({
    required double latitude,
    required double longitude,
    int? limit,
    int? page,
    String? gender,
  }) async =>
      Right(nearbyResults);

  @override
  Future<Either<Failure, List<SalonEntity>>> searchSalons({
    required double latitude,
    required double longitude,
    String? query,
    String? categoryId,
    String? gender,
    int? limit,
    int? page,
    Map<String, dynamic>? filters,
  }) async =>
      Right(searchResults);

  @override
  Future<Either<Failure, MapMarkersEntity>> getClusteredMarkers({
    required MapMarkersRequestModel request,
  }) async =>
      Right(
        MapMarkersEntity(
          zoom: 12,
          clusteringEnabled: false,
          clusters: const [],
          markers: const [],
          totalCount: 0,
        ),
      );
}

class _FakeSalonRepo implements SalonRepository {
  @override
  Future<Either<Failure, List<SalonEntity>>> getSalons({
    required double latitude,
    required double longitude,
    int? limit,
    int? page,
    String? gender,
    String? search,
    String? category,
    Map<String, dynamic>? filters,
  }) async =>
      const Right([]);

  @override
  Future<Either<Failure, SalonPage>> getSalonsPage({
    required double latitude,
    required double longitude,
    int? limit,
    int? page,
    String? gender,
    String? search,
    String? category,
    Map<String, dynamic>? filters,
  }) async =>
      const Right(SalonPage(salons: [], totalRecords: 0));
}

void main() {
  late _MockDioClient mockDio;
  late _MockServiceDiscoveryDataSource mockDiscovery;
  late MockCategoryBloc mockCategoryBloc;

  setUpAll(registerWidgetTestFallbacks);

  final promotedSalon = SalonEntity(
    id: '950',
    salonName: 'Glamour Studio',
    salonImage: '',
    images: const [],
    rating: 4.5,
    reviewCount: 42,
    distance: 1.2,
    isPremium: true,
    isFavorite: false,
    address: 'Anna Nagar, Chennai',
    displayAddress: 'Anna Nagar',
    categories: const ['Hair', 'Skin', 'Spa'],
    languageCodes: const ['en'],
    offerBadge: const OfferBadge(
      percent: 40,
      flat: 400,
      label: 'UP TO 40% OFF',
    ),
    dynamicServices: const [
      {
        'id': 101,
        'name': 'Keratin hair spa',
        'price': 1199,
        'discountedPrice': 799,
        'duration': 60,
        'serviceFor': 'female',
        'categoryName': 'Haircut',
      },
      {
        'id': 102,
        'name': 'Hair spa',
        'price': 799,
        'discountedPrice': 499,
        'duration': 45,
        'serviceFor': 'unisex',
        'categoryName': 'Styling',
      },
      {
        'id': 103,
        'name': 'Scalp massage',
        'price': 349,
        'discountedPrice': 349,
        'duration': 30,
        'serviceFor': 'unisex',
        'categoryName': 'Massage',
      },
    ],
  );

  final standardSalon = SalonEntity(
    id: '951',
    salonName: 'Kutz & Kurls',
    salonImage: '',
    images: const [],
    rating: 4.4,
    reviewCount: 18,
    distance: 1.6,
    isPremium: false,
    isFavorite: false,
    salonType: 'Unisex',
    serviceName: 'Hair spa',
    servicePrice: 549,
    nextSlot: '12:30 PM',
    address: 'Anna Nagar',
    displayAddress: 'Anna Nagar',
    categories: const ['Haircut'],
    languageCodes: const ['en'],
  );

  setUp(() async {
    await sl.reset();
    await initWidgetTestStorage();

    mockDio = _MockDioClient();
    mockDiscovery = _MockServiceDiscoveryDataSource();
    mockCategoryBloc = MockCategoryBloc();

    final searchRepo = _FakeSearchRepo(
      searchResults: [promotedSalon, standardSalon],
      nearbyResults: [standardSalon],
    );

    when(() => mockCategoryBloc.state).thenReturn(
      const CategoryState(
        categories: [
          CategoryEntity(id: '1', label: 'Haircut', imageUrl: ''),
          CategoryEntity(id: '2', label: 'Massage', imageUrl: ''),
        ],
      ),
    );
    when(() => mockCategoryBloc.stream).thenAnswer(
      (_) => const Stream<CategoryState>.empty(),
    );

    when(() => mockDiscovery.getTopCategories(sex: any(named: 'sex')))
        .thenAnswer(
      (_) async => const [
        ServiceCategoryModel(
          id: '11',
          name: 'Hair spa',
          searchCategory: 'Hair Spa',
          discountedAmount: 499,
          amount: 799,
          imageUrl: '',
        ),
      ],
    );

    when(
      () => mockDio.get(
        ApiRoutes.searchServices,
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: ApiRoutes.searchServices),
        statusCode: 200,
        data: {
          'success': true,
          'data': {
            'services': [
              {
                'service_id': 19791,
                'service_name': 'Keratin hair spa',
                'amount': 1199,
                'discounted_amount': 799,
                'duration': '01:00:00',
                'service_for': 'female',
                'store_id': 950,
                'store_name': 'Glamour Studio',
                'store_images': '["/store/154/images/king2.png"]',
                'category_name': 'Haircut',
                'category_image': '',
                // Regression check: MySQL returns AVG(rating) as String
                'store_rating': '4.5000',
                'distance_m': 1200,
              },
              {
                'service_id': 19792,
                'service_name': 'Anti-dandruff hair spa',
                'amount': 699,
                'discounted_amount': 499,
                'duration': 45,
                'service_for': 'male',
                'store_id': 951,
                'store_name': 'The Barber Room',
                'store_images': '',
                'category_name': 'Massage',
                'category_image': '',
                'store_rating': '4.4000',
                'distance_m': 800,
              },
            ],
            'total': 2,
          },
        },
      ),
    );

    sl.registerSingleton<DioClient>(mockDio);
    sl.registerSingleton<ServiceDiscoveryDataSource>(mockDiscovery);
    sl.registerSingleton<GetSalonsUseCase>(GetSalonsUseCase(_FakeSalonRepo()));
    sl.registerFactory<SearchBloc>(
      () => SearchBloc(
        getNearbySalonsUseCase: GetNearbySalonsUseCase(searchRepo),
        searchSalonsUseCase: SearchSalonsUseCase(searchRepo),
      ),
    );
  });

  tearDown(() async {
    await sl.reset();
  });

  Widget buildSubject(WidgetTester tester) {
    setWidgetTestScreenSize(tester, size: const Size(390, 844));
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LocationProvider()),
        BlocProvider<CategoryBloc>.value(value: mockCategoryBloc),
      ],
      child: ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => const MaterialApp(
          home: SalonSearchPage(),
        ),
      ),
    );
  }

  group('SalonModel dynamicServices metadata', () {
    test('preserves id, duration, serviceFor, categoryName, categoryImage', () {
      final model = SalonModel.fromJson(
        {
          'id': 950,
          'salonName': 'Glamour Studio',
          'rating': 4.5,
          'reviewCount': 12,
          'distance': 1.2,
          'categories': ['Hair'],
          'languageCodes': ['en'],
          'dynamicServices': [
            {
              'id': 101,
              'name': 'Keratin hair spa',
              'price': 1199,
              'discountedPrice': 799,
              'duration': '01:00:00.000000',
              'serviceFor': 'female',
              'categoryName': 'Hair Spa',
              'categoryImage': '/upload/figma-home/cat_styling.jpg',
            },
          ],
        },
        imageBaseUrl: 'https://storage.googleapis.com/gloup-images',
      );

      final dynamicSvc = model.dynamicServices!.single;
      expect(dynamicSvc['id'], 101);
      expect(dynamicSvc['duration'], '01:00:00.000000');
      expect(dynamicSvc['serviceFor'], 'female');
      expect(dynamicSvc['categoryName'], 'Hair Spa');
      expect(
        dynamicSvc['categoryImage'],
        'https://storage.googleapis.com/gloup-images/upload/figma-home/cat_styling.jpg',
      );
    });
  });

  group('SalonSearchPage 132-2 & 8-2 UI and interactions', () {
    Future<void> pumpUi(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    testWidgets(
      'promoted card renders 3 mini-service thumbnails with + button & click opens Services tab (8-2)',
      (tester) async {
        await tester.pumpWidget(buildSubject(tester));
        await pumpUi(tester);

        // Submit search query "Hair spa"
        await tester.enterText(find.byKey(const Key('search_input')), 'Hair spa');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await pumpUi(tester);

        // Starts on Services (2) tab (8-2), parses JSON store_images & String store_rating safely
        expect(find.text('Services (2)'), findsOneWidget);
        expect(find.text('Salons (2)'), findsOneWidget);
        expect(find.text('Keratin hair spa'), findsOneWidget);
        expect(find.text('Anti-dandruff hair spa'), findsOneWidget);
        expect(find.text('33% off'), findsOneWidget);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is HdCachedNetworkImage &&
                w.imageUrl ==
                    'https://storage.googleapis.com/gloup-images/store/154/images/king2.png',
          ),
          findsOneWidget,
        );

        // Switch to Salons (2) tab -> 132-2 Promoted card
        await tester.tap(find.text('Salons (2)'));
        await pumpUi(tester);

        expect(find.text('UP TO 40% OFF'), findsOneWidget);
        expect(find.text('Promoted'), findsOneWidget);
        expect(find.text('Glamour Studio'), findsOneWidget);
        expect(find.text('Keratin hair spa'), findsOneWidget);
        expect(find.text('Hair spa'), findsWidgets);
        expect(find.text('Scalp massage'), findsOneWidget);
        expect(find.text('View salon'), findsOneWidget);
        expect(find.byKey(const Key('promoted_mini_add_0')), findsOneWidget);
        expect(find.byKey(const Key('promoted_mini_add_1')), findsOneWidget);
        expect(find.byKey(const Key('promoted_mini_add_2')), findsOneWidget);
        expect(find.byType(CategoryImage), findsWidgets);

        // Standard card below promoted shows Next slot
        expect(find.text('Kutz & Kurls'), findsOneWidget);
        expect(find.text('Next slot 12:30 PM'), findsOneWidget);

        // Quick-adding a mini-service on 132-2 displays bottom sticky bar
        await tester.tap(find.byKey(const Key('promoted_mini_add_0')));
        await pumpUi(tester);
        expect(find.text('1 service · Glamour Studio'), findsOneWidget);
        expect(find.text('Select slot'), findsOneWidget);

        // Tapping the mini-service title opens 08 Search results (Services tab)
        await tester.tap(find.text('Scalp massage'));
        await pumpUi(tester);
        expect(find.text('Services (2)'), findsOneWidget);
        expect(find.text('Anti-dandruff hair spa'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('tapping Popular Service tile opens Services (N) tab (8-2)',
        (tester) async {
      await tester.pumpWidget(buildSubject(tester));
      await pumpUi(tester);

      expect(find.text('Hair spa'), findsOneWidget);
      await tester.tap(find.text('Hair spa'));
      await pumpUi(tester);

      expect(find.text('Services (2)'), findsOneWidget);
      expect(find.text('Keratin hair spa'), findsOneWidget);

      // Toggle ADD + -> ADDED on first service card updates sticky cart bar
      await tester.tap(find.text('ADD +').first);
      await pumpUi(tester);
      expect(find.text('ADDED'), findsOneWidget);
      expect(find.text('Select slot'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'search TextField suppresses theme OutlineInputBorder to avoid double border',
        (tester) async {
      setWidgetTestScreenSize(tester, size: const Size(390, 844));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LocationProvider>(
              create: (_) => LocationProvider(),
            ),
            BlocProvider<CategoryBloc>.value(value: mockCategoryBloc),
          ],
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => MaterialApp(
              theme: ThemeData(
                inputDecorationTheme: InputDecorationTheme(
                  filled: true,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.red),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.red, width: 2),
                  ),
                ),
              ),
              home: const SalonSearchPage(),
            ),
          ),
        ),
      );
      await pumpUi(tester);

      final textField = tester.widget<TextField>(find.byType(TextField));
      final decoration = textField.decoration!;
      expect(decoration.filled, isFalse);
      expect(decoration.border, InputBorder.none);
      expect(decoration.enabledBorder, InputBorder.none);
      expect(decoration.focusedBorder, InputBorder.none);
      expect(decoration.disabledBorder, InputBorder.none);
      expect(decoration.errorBorder, InputBorder.none);
      expect(decoration.focusedErrorBorder, InputBorder.none);
      expect(tester.takeException(), isNull);
    });
  });
}
