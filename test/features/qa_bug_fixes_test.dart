import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/cancellation_policy.dart';
import 'package:tressy/core/utils/duration_utils.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/cancellation_policy_card.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/review_booking_summary_card.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/selected_services_card.dart';
import 'package:tressy/features/category/domain/entities/category_entity.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';
import '../helpers/widget_test_helpers.dart';
import 'package:tressy/features/home/domain/entities/filter_state.dart';
import 'package:tressy/features/home/presentation/widgets/home_category_grid.dart';
import 'package:tressy/features/home/presentation/widgets/home_salon_card.dart';
import 'package:tressy/features/home/presentation/widgets/salon_list_header.dart';
import 'package:tressy/features/salon_details/data/models/salon_detail_model.dart';
import 'package:tressy/features/widgets/custom_dialogues.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/shared/extensions/string_extensions.dart';
import 'package:tressy/shared/widgets/reason_prompt_sheet.dart';

Widget _wrapScreenUtil(Widget child, {ThemeData? theme}) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    minTextAdapt: true,
    builder: (_, __) => MaterialApp(
      theme: theme ?? ThemeData.light(),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  group('BUG-21 & BUG-26: DurationUtils & StringExtensions', () {
    test('parses MM:SS, HH:MM:SS, and raw strings accurately', () {
      expect(DurationUtils.parseMinutes('30:00'), 30);
      expect(DurationUtils.parseMinutes('30:00 min'), 30);
      expect(DurationUtils.parseMinutes('1:00:00 hrs'), 60);
      expect(DurationUtils.parseMinutes('01:00:00'), 60);
      expect(DurationUtils.parseMinutes('20:00:00'), 20);
      expect(DurationUtils.parseMinutes('1:30:00'), 90);
      expect('30:00 min'.formattedDuration, '30 min');
      expect('1:00:00 hrs'.formattedDuration, '60 min');
      expect('01:30:00'.formattedDuration, '90 min');
    });

    test('BUG-22: parses closing time in 24h and 12h formats', () {
      final closing = DurationUtils.parseTimeOfDayMinutes('21:00:00');
      final slot2030 = DurationUtils.parseTimeOfDayMinutes('20:30');
      final closingPm = DurationUtils.parseTimeOfDayMinutes('9:00 PM');
      expect(closing, 21 * 60);
      expect(closingPm, 21 * 60);
      expect(slot2030! + 60 > closing!, isTrue);
      expect(slot2030 + 30 <= closing, isTrue);
    });
  });

  group('BUG-25 & BUG-27: ReviewBookingSummaryCard & SelectedServicesCard', () {
    testWidgets('formats 14:30:00 to 2:30 PM', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReviewBookingSummaryCard(
              salonName: 'Test Salon',
              address: 'Indore',
              rating: 4.5,
              selectedDate: '2026-12-12',
              selectedTime: '14:30:00',
              services: const [
                {'name': 'Haircut', 'duration': '60 min', 'price': 200},
              ],
              onChangePressed: () {},
            ),
          ),
        ),
      );
      expect(find.textContaining('2:30 PM'), findsOneWidget);
      expect(find.textContaining('14:30:00'), findsNothing);
    });

    testWidgets('uses correct gender icons for men, female, and unisex',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SelectedServicesCard(
              services: [
                {'name': "Men's Haircut", 'price': 200, 'serviceFor': 'men'},
                {'name': 'Threading', 'price': 50, 'serviceFor': 'female'},
                {'name': 'Head Massage', 'price': 150, 'serviceFor': 'unisex'},
              ],
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.male_rounded), findsOneWidget);
      expect(find.byIcon(Icons.female_rounded), findsOneWidget);
      expect(find.byIcon(Icons.people_outline_rounded), findsOneWidget);
    });
  });

  group('BUG-18: Pluralization and category code stripping', () {
    test('strips -F and -M suffixes from category names', () {
      final model = ServiceModel.fromJson({
        'id': 1,
        'name': 'Fruit Clean-Up',
        'duration': '30:00',
        'price': 299,
        'category': 'Clean-Up -F',
        'service_for': 'female',
      });
      expect(model.category, 'Clean-Up');

      final maleModel = ServiceModel.fromJson({
        'id': 2,
        'name': 'Haircut',
        'duration': '30:00',
        'price': 199,
        'category': 'Haircut - M',
        'service_for': 'male',
      });
      // Hair-related categories are grouped under "Hair" in the services list.
      expect(maleModel.category, 'Hair');
    });

    testWidgets('HomeSalonCard displays 1 rating (singular) when count is 1',
        (tester) async {
      const oneReviewSalon = SalonEntity(
        id: '10',
        salonName: 'Alpha Salon',
        salonImage: '',
        images: [],
        rating: 4.8,
        reviewCount: 1,
        distance: 1.5,
        address: 'Indore',
        displayAddress: 'Vijay Nagar, Indore',
        isPremium: false,
        isFavorite: false,
        serviceName: 'Haircut',
        categories: ['Haircut'],
        languageCodes: ['en'],
      );
      final favBloc = MockFavoritesBloc();
      stubBlocBase<FavoritesBloc, FavoritesState>(
        favBloc,
        const FavoritesState(),
      );
      await tester.pumpWidget(
        BlocProvider<FavoritesBloc>.value(
          value: favBloc,
          child: _wrapScreenUtil(
            HomeSalonCard(salon: oneReviewSalon, onTap: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 rating'), findsOneWidget);
      expect(find.text('1 ratings'), findsNothing);
    });
  });

  group('BUG-04, BUG-24, BUG-28: Policy, ReasonPromptSheet & Dialog wording', () {
    test('CancellationPolicy evaluates 2-hour refund eligibility consistently',
        () {
      final now = DateTime(2026, 12, 15, 10, 0);
      expect(
        CancellationPolicy.isEligibleForRefund(
          DateTime(2026, 12, 15, 13, 0),
          now: now,
        ),
        isTrue,
      );
      expect(
        CancellationPolicy.isEligibleForRefund(
          DateTime(2026, 12, 15, 11, 30),
          now: now,
        ),
        isFalse,
      );
    });

    testWidgets('CancellationPolicyCard renders unified policy summary',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: CancellationPolicyCard()),
        ),
      );
      expect(find.text(CancellationPolicy.checkoutSummary), findsOneWidget);
    });

    test('CustomDialogues formats Logout & Delete confirmation copy cleanly',
        () {
      expect(
        CustomDialogues.formatConfirmQuestion('Logout'),
        'Are you sure you want to log out?',
      );
      expect(CustomDialogues.formatConfirmButtonLabel('Logout'), 'Log out');
      expect(
        CustomDialogues.formatConfirmQuestion('Delete Account'),
        'Are you sure you want to delete your account?',
      );
      expect(
        CustomDialogues.formatConfirmButtonLabel('Delete Account'),
        'Delete account',
      );
    });

    testWidgets('ReasonPromptSheet.showWithResult distinguishes Skip from Back',
        (tester) async {
      ReasonPromptResult? result = const ReasonPromptResult(reason: 'unset');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await ReasonPromptSheet.showWithResult(
                    context,
                    title: 'Delete Account',
                    reasons: const [
                      ReasonOption(code: 'other', label: 'Other reason'),
                    ],
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      // Case 1: Skip returns non-null ReasonPromptResult(reason: null)
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(result, isNotNull);
      expect(result?.reason, isNull);

      // Case 2: Dismissing barrier (like Back) returns null
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });
  });

  group('BUG-11: Dark mode readable colors on Home widgets', () {
    testWidgets('HomeCategoryGrid and SalonListHeader use light text in dark mode',
        (tester) async {
      await tester.pumpWidget(
        _wrapScreenUtil(
          Column(
            children: [
              HomeCategoryGrid(
                categories: const [
                  CategoryEntity(id: '1', label: 'Haircut', imageUrl: ''),
                ],
                onCategoryTap: (_, __) {},
                onSeeAll: () {},
              ),
              SalonListHeader(
                totalRecords: 3,
                filters: FilterState.empty,
                onChanged: (_) {},
                onSortTap: () {},
              ),
            ],
          ),
          theme: ThemeData.dark(),
        ),
      );
      await tester.pumpAndSettle();

      final heading =
          tester.widget<Text>(find.text('What are you looking for?'));
      final categoryLabel = tester.widget<Text>(find.text('Haircut'));
      final salonCount = tester.widget<Text>(find.byKey(const Key('salon_count')));

      expect(heading.style?.color, AppColors.textPrimaryDark);
      expect(categoryLabel.style?.color, AppColors.textPrimaryDark);
      expect(salonCount.style?.color, AppColors.textPrimaryDark);
    });
  });
}
