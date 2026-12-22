import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/core/config/feature_flags.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';
import 'package:tressy/features/profile/domain/entities/profile_entity.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/features/profile/presentation/pages/my_profile.dart';
import 'package:tressy/features/profile/presentation/pages/notifications_page.dart';
import 'package:tressy/features/profile/presentation/pages/profile_page.dart';
import 'package:tressy/features/profile/presentation/pages/support.dart';
import 'package:tressy/features/profile/presentation/pages/wallet.dart';

import '../../helpers/widget_test_helpers.dart';

class MockProfileBloc extends Mock implements ProfileBloc {}

class MockFavoritesBloc extends Mock implements FavoritesBloc {}

void main() {
  // These screens show the Service PIN, which is held back until the new partner app ships.
  setUp(() => FeatureFlags.setForTest(partnerV2Ready: true));
  tearDown(FeatureFlags.setForTest);

  const sampleProfile = ProfileEntity(
    id: 3516,
    firstname: 'Vikalp',
    lastname: 'Paliwal',
    phone: 9119360926,
    age: 26,
    email: 'vikalp@virtualspheretechnologies.in',
    dateOfBirth: '11/06/1999',
    city: 'Indore',
    invitedCode: 'VIKALP91',
    wallet: '250.0000',
    profilePic: '',
    fullProfilePicUrl: '',
    gender: 'Male',
    country: 'India',
    status: 'active',
  );

  late MockProfileBloc profileBloc;
  late MockFavoritesBloc favoritesBloc;

  setUpAll(() async {
    registerWidgetTestFallbacks();
    registerFallbackValue(const GetProfileEvent());
    registerFallbackValue(UpdateProfileEvent(sampleProfile));
    await initWidgetTestStorage(
      preferences: {
        'is_logged_in': true,
        'onboarding_completed': true,
      },
    );
  });

  setUp(() async {
    await initWidgetTestStorage(
      preferences: {
        'is_logged_in': true,
        'onboarding_completed': true,
      },
    );
    profileBloc = MockProfileBloc();
    favoritesBloc = MockFavoritesBloc();
    when(() => profileBloc.state).thenReturn(const ProfileLoaded(sampleProfile));
    when(() => profileBloc.stream).thenAnswer((_) => const Stream.empty());
    when(() => favoritesBloc.state).thenReturn(const FavoritesState());
    when(() => favoritesBloc.stream).thenAnswer((_) => const Stream.empty());
  });

  Widget wrapWithBlocs(Widget child) {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MultiBlocProvider(
        providers: [
          BlocProvider<ProfileBloc>.value(value: profileBloc),
          BlocProvider<FavoritesBloc>.value(value: favoritesBloc),
        ],
        child: MaterialApp(home: child),
      ),
    );
  }

  testWidgets('14 Profile renders redesigned hero, quick stats, banners and menu',
      (tester) async {
    await LocalStorageService.setLoggedIn(true);
    await LocalStorageService.setAccessToken('test-token');
    await tester.pumpWidget(wrapWithBlocs(const ProfilePage()));
    await tester.pump();

    expect(find.text('Vikalp P.'), findsOneWidget);
    expect(find.text('+91 91xxxxxx26'), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Bookings'), findsOneWidget);
    expect(find.text('Favorites'), findsOneWidget);
    expect(find.text('Wallet'), findsOneWidget);
    expect(find.text('₹250'), findsAtLeastNWidgets(1));
    expect(find.text('GloUp Gold'), findsOneWidget);
    expect(find.text('Notify me'), findsOneWidget);
    expect(find.text('Invite friends, earn ₹100'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Log out'), 250);
    expect(find.text('My bookings'), findsOneWidget);
    expect(find.text('My reviews'), findsOneWidget);
    expect(find.text('Saved guests'), findsOneWidget);
    expect(find.text('GloUp wallet'), findsOneWidget);
    expect(find.text('Coupons & offers'), findsOneWidget);
    expect(find.text('Language'), findsNothing);
    expect(find.text('Policies & terms'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);
    expect(find.text('gloup'), findsOneWidget);
  });

  testWidgets('15 Edit profile populates form and dispatches UpdateProfileEvent',
      (tester) async {
    await tester.pumpWidget(wrapWithBlocs(const MyProfile()));
    await tester.pump();

    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Change photo'), findsOneWidget);
    expect(find.text('+91 91193 60926'), findsOneWidget);
    expect(find.text('More about you'), findsOneWidget);
    expect(find.text('Update profile'), findsOneWidget);

    // Switch gender to Female and tap Update profile
    await tester.tap(find.text('Female'));
    await tester.pump();
    await tester.tap(find.text('Update profile'));
    await tester.pump();

    verify(() => profileBloc.add(any(that: isA<UpdateProfileEvent>()))).called(1);
  });

  testWidgets('31 Wallet renders dark hero card, quick pills and transactions',
      (tester) async {
    final txs = [
      const WalletTransactionItem(
        id: 1,
        type: 'credit',
        amount: 50,
        description: 'Cashback · Glamour Studio',
        formattedDate: '2 Nov',
      ),
      const WalletTransactionItem(
        id: 2,
        type: 'debit',
        amount: 549,
        description: 'Paid · Kutz & Kurls',
        formattedDate: '28 Oct',
      ),
    ];

    await tester.pumpWidget(
      wrapWithBlocs(
        Wallet(
          initialBalanceOverride: 250,
          initialTransactionsOverride: txs,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('GloUp wallet'), findsOneWidget);
    expect(find.text('Available balance'), findsOneWidget);
    expect(find.text('Add money'), findsOneWidget);
    expect(find.text('How it works'), findsOneWidget);
    expect(find.text('+ ₹500'), findsOneWidget);
    expect(find.text('+ ₹1,000'), findsOneWidget);
    expect(find.text('+ ₹2,000'), findsOneWidget);
    expect(find.text('Cashback · Glamour Studio'), findsOneWidget);
    expect(find.text('Paid · Kutz & Kurls'), findsOneWidget);
    expect(find.text('+ ₹50'), findsOneWidget);
    expect(find.text('− ₹549'), findsOneWidget);

    // Filter to Credits only
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Credits only (+ ₹)'));
    await tester.pumpAndSettle();

    expect(find.text('Cashback · Glamour Studio'), findsOneWidget);
    expect(find.text('Paid · Kutz & Kurls'), findsNothing);
  });

  testWidgets(
      '32 Notifications filters TODAY/EARLIER and marks all notifications read',
      (tester) async {
    final now = DateTime.now();
    final items = [
      AppNotificationItem(
        id: 'n1',
        title: 'Your appointment is in 2 hours',
        description: 'Glamour Studio · 11:30 AM. Show PIN 8347 at reception.',
        category: 'booking',
        badgeText: 'GS',
        date: now,
      ),
      AppNotificationItem(
        id: 'n2',
        title: '50% off on spa this weekend',
        description: 'At 12 salons near you · Ends Sunday',
        category: 'offer',
        badgeText: 'OF',
        date: now.subtract(const Duration(days: 1)),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(home: NotificationsPage(initialItemsOverride: items)),
    );
    await tester.pump();

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('EARLIER'), findsOneWidget);
    expect(find.text('Your appointment is in 2 hours'), findsOneWidget);
    expect(find.text('50% off on spa this weekend'), findsOneWidget);

    // Filter to Offers only
    await tester.tap(find.text('Offers'));
    await tester.pump();
    expect(find.text('Your appointment is in 2 hours'), findsNothing);
    expect(find.text('50% off on spa this weekend'), findsOneWidget);

    // Switch back to All and Mark all read
    await tester.tap(find.text('All'));
    await tester.pump();
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();

    expect(LocalStorageService.getReadNotificationIds(), containsAll(['n1', 'n2']));
  });

  testWidgets(
      '33 Help & support renders recent booking, FAQ accordion and search filter',
      (tester) async {
    const recent = AppointmentEntity(
      id: 48213,
      bookingDate: '2026-11-05',
      totalAmount: 1998,
      discountedAmount: 1757,
      appointmentStatus: 'booked',
      slotFrom: '11:30:00',
      slotTo: '12:30:00',
      storeId: 946,
      salonName: 'Glamour Studio',
      images: [],
      addressLine1: 'Vijay Nagar',
      addressLine2: '',
      district: 'Indore',
      city: 'Indore',
      latitude: '22.75',
      longitude: '75.89',
      averageRating: 4.8,
      status: 'upcoming',
      storePhone: '+91 44 2626 1188',
      bookingCode: 'GLU-48213',
      items: [],
    );

    await tester.pumpWidget(
      const MaterialApp(home: Support(recentBookingOverride: recent)),
    );
    await tester.pump();

    expect(find.text('Help & support'), findsOneWidget);
    expect(find.text('YOUR RECENT BOOKING'), findsOneWidget);
    expect(find.text('Glamour Studio'), findsOneWidget);
    expect(find.text('11:30 AM · GLU-48213'), findsOneWidget);
    expect(find.text('Get help with this booking'), findsOneWidget);
    expect(find.text('TOPICS'), findsOneWidget);

    // Scroll to Popular Questions and expand second FAQ
    final mainScrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('What is the service PIN?'),
      200,
      scrollable: mainScrollable,
    );
    expect(find.text('What is the service PIN?'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('When will I get my refund?'),
      200,
      scrollable: mainScrollable,
    );
    await tester.tap(find.text('When will I get my refund?'));
    await tester.pump();
    expect(
      find.textContaining('Refunds to GloUp wallet credit instantly'),
      findsOneWidget,
    );

    // Scroll down to verify Contact Us & GloUp chat
    await tester.scrollUntilVisible(
      find.text('GloUp chat'),
      250,
      scrollable: mainScrollable,
    );
    expect(find.text('support@gloup.in'), findsOneWidget);
    expect(find.text('Coming soon'), findsOneWidget);
  });
}
