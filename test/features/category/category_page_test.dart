import 'package:dartz/dartz.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/error/failures.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/features/category/domain/entities/category_entity.dart';
import 'package:tressy/features/category/domain/usecases/get_categories_usecase.dart';
import 'package:tressy/features/category/domain/repositories/category_repository.dart';
import 'package:tressy/features/category/presentation/bloc/category_bloc.dart';
import 'package:tressy/features/category/presentation/bloc/category_event.dart';
import 'package:tressy/features/category/presentation/pages/category_page.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';
import 'package:tressy/shared/domain/entities/offer_badge.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/shared/domain/repositories/salon_repository.dart';
import 'package:tressy/shared/domain/usecases/get_salons_usecase.dart';

import '../../helpers/widget_test_helpers.dart';

class _FakeCategoryRepo implements CategoryRepository {
  @override
  Future<Either<Failure, List<CategoryEntity>>> getCategories() async =>
      const Right([
        CategoryEntity(id: '3', label: 'Haircut', imageUrl: ''),
        CategoryEntity(id: '4', label: "Men's cut", imageUrl: ''),
        CategoryEntity(id: '5', label: "Women's cut", imageUrl: ''),
      ]);

  @override
  Future<Either<Failure, List<SalonEntity>>> getCategorySalons({
    required double latitude,
    required double longitude,
    required String categoryId,
    int? limit,
    int? page,
    String? gender,
    String? search,
  }) async =>
      const Right([]);
}

class _FakeSalonRepo implements SalonRepository {
  final List<String?> capturedCategories = [];
  final List<Map<String, dynamic>?> capturedFilters = [];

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
  }) async {
    final res = await getSalonsPage(
      latitude: latitude,
      longitude: longitude,
      limit: limit,
      page: page,
      gender: gender,
      search: search,
      category: category,
      filters: filters,
    );
    return res.map((p) => p.salons);
  }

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
  }) async {
    capturedCategories.add(category);
    capturedFilters.add(filters);

    if (filters?['hasOffers'] == true && limit == 1) {
      return const Right(SalonPage(salons: [], totalRecords: 24));
    }

    return Right(
      SalonPage(
        totalRecords: 86,
        salons: const [
          SalonEntity(
            id: '1',
            salonName: "The Barber's Room",
            salonImage: '',
            images: [],
            rating: 4.7,
            reviewCount: 2100,
            distance: 0.8,
            address: 'Anna Nagar West, Chennai',
            displayAddress: 'Anna Nagar West',
            salonType: 'male',
            isPremium: false,
            isFavorite: false,
            offerBadge: OfferBadge(percent: 0, flat: 50, label: '₹50 OFF'),
            dynamicServices: [
              {'name': 'Haircut', 'price': 149, 'discountedPrice': 99},
            ],
            categories: ['Haircut'],
            languageCodes: [],
          ),
          SalonEntity(
            id: '2',
            salonName: 'Kutz & Kurls',
            salonImage: '',
            images: [],
            rating: 4.4,
            reviewCount: 640,
            distance: 1.6,
            address: 'Shanti Colony, Chennai',
            displayAddress: 'Shanti Colony',
            salonType: 'unisex',
            isPremium: false,
            isFavorite: false,
            dynamicServices: [
              {'name': 'Haircut', 'price': 129, 'discountedPrice': 129},
            ],
            categories: ['Haircut'],
            languageCodes: [],
          ),
        ],
      ),
    );
  }
}

void main() {
  late _FakeSalonRepo salonRepo;
  late CategoryBloc categoryBloc;

  setUpAll(() async {
    await initWidgetTestStorage(
      preferences: {
        'user_latitude': 13.0850,
        'user_longitude': 80.2101,
        'user_city': 'Chennai',
        'user_area': 'Anna Nagar',
      },
    );
  });

  setUp(() async {
    await sl.reset();
    salonRepo = _FakeSalonRepo();
    final getSalonsUseCase = GetSalonsUseCase(salonRepo);
    sl.registerSingleton<GetSalonsUseCase>(getSalonsUseCase);
  });

  tearDown(() async {
    await sl.reset();
  });

  Widget wrap(CategoryBloc bloc, Widget child) {
    final favBloc = MockFavoritesBloc();
    stubBlocBase<FavoritesBloc, FavoritesState>(favBloc, const FavoritesState());
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MultiProvider(
        providers: [
          ChangeNotifierProvider<LocationProvider>(
            create: (_) => LocationProvider(),
          ),
          BlocProvider<CategoryBloc>.value(value: bloc),
          BlocProvider<FavoritesBloc>.value(value: favBloc),
        ],
        child: MaterialApp(home: child),
      ),
    );
  }

  testWidgets(
      'renders Figma 5-2 CategoryPage with Popular Service entry & filters',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    categoryBloc = CategoryBloc(
      getCategoriesUseCase: GetCategoriesUseCase(_FakeCategoryRepo()),
      getSalonsUseCase: sl<GetSalonsUseCase>(),
    )..add(const LoadCategoriesEvent());
    addTearDown(() => categoryBloc.close());

    await tester.pumpWidget(
      wrap(
        categoryBloc,
        const CategoryPage(
          // Simulates tapping Popular services nearby (name + id, no categoryIndex).
          categoryName: 'Haircut',
          categoryId: '3',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Haircut'), findsOneWidget); // Title
    // Figma 5-2: the round chips are sub-types of Haircut, not main categories.
    expect(find.text("Men's cut"), findsOneWidget);
    expect(find.text('Kids'), findsOneWidget);
    expect(find.text('86 salons · Anna Nagar'), findsOneWidget);
    expect(find.byType(ClipOval), findsWidgets);

    // Filter chips include Gender quick pick from Figma 5-2.
    expect(find.byKey(const Key('chip_filters')), findsOneWidget);
    expect(find.byKey(const Key('chip_sort')), findsOneWidget);
    expect(find.byKey(const Key('chip_gender')), findsOneWidget);
    expect(find.byKey(const Key('chip_rating')), findsOneWidget);

    // Offers strip and Figma 5-2 card content.
    expect(
      find.textContaining('24 salons have offers on Haircut today',
          findRichText: true),
      findsOneWidget,
    );
    expect(find.text("The Barber's Room"), findsOneWidget);
    expect(find.text('₹50 OFF'), findsOneWidget);
    expect(find.text('2.1k · 0.8 km'), findsOneWidget);
    expect(find.text('Anna Nagar West · Men'), findsOneWidget);
    expect(find.text('Kutz & Kurls'), findsOneWidget);
    expect(find.text('640 · 1.6 km'), findsOneWidget);
    expect(find.text('Shanti Colony · Unisex'), findsOneWidget);

    // Tapping Gender opens a list; picking Male forwards gender=male.
    await tester.ensureVisible(find.byKey(const Key('chip_gender')));
    await tester.tap(find.byKey(const Key('chip_gender')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gender_option_male')));
    await tester.pumpAndSettle();
    expect(find.text('Male'), findsOneWidget);
    expect(salonRepo.capturedFilters.last?['gender'], 'male');

    // Tapping a sub-type keeps the main category and narrows by a search word.
    await tester.tap(find.text('Kids'));
    await tester.pumpAndSettle();
    expect(salonRepo.capturedCategories.last, '3');
  });
}
