import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/salon_details/domain/entities/salon_detail_entity.dart';
import 'package:tressy/features/salon_details/presentation/widgets/salon_reviews_section.dart';

SalonDetailEntity _salon({List<ReviewTopic> topics = const []}) => SalonDetailEntity(
      id: 1,
      name: 'Glamour',
      isNew: false,
      isPremium: false,
      rating: 4.5,
      reviewCount: 3,
      gender: 'Unisex',
      address: 'Anna Nagar',
      isOpen: true,
      openingTime: '09:00',
      closingTime: '21:00',
      languages: const [],
      images: const [],
      about: '',
      services: const [],
      ambients: const [],
      teamMembers: const [],
      reviews: const [
        ReviewEntity(
            id: '1', userName: 'A', userImage: '', timeAgo: '1d', rating: 5, reviewText: 'Very clean and hygienic studio'),
        ReviewEntity(
            id: '2', userName: 'B', userImage: '', timeAgo: '2d', rating: 4, reviewText: 'Great staff, worth the price'),
      ],
      reviewTopics: topics,
      openingHours: const {},
      location: const LocationEntity(latitude: 0, longitude: 0, address: ''),
    );

Widget _wrap(SalonDetailEntity salon) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: SalonReviewsSection(
            isDarkMode: false,
            salonDetail: salon,
            activeReviewFilterIndex: 0,
            onReviewFilterChanged: (_) {},
          ),
        ),
      ),
    );

void main() {
  testWidgets('shows topic buttons and filters reviews by topic', (tester) async {
    await tester.pumpWidget(_wrap(_salon(topics: const [
      ReviewTopic(key: 'hygiene', label: 'Hygiene', count: 212),
      ReviewTopic(key: 'staff', label: 'Staff', count: 180),
    ])));
    expect(find.text('Most relevant'), findsOneWidget);
    expect(find.text('Hygiene · 212'), findsOneWidget);
    expect(find.text('Staff · 180'), findsOneWidget);
    expect(find.textContaining('★ ·'), findsNothing);

    await tester.tap(find.text('Hygiene · 212'));
    await tester.pump();
    expect(find.text('Very clean and hygienic studio'), findsOneWidget);
    expect(find.text('Great staff, worth the price'), findsNothing);
  });

  testWidgets('without topics it keeps the star buttons', (tester) async {
    await tester.pumpWidget(_wrap(_salon()));
    expect(find.text('5 ★ · 1'), findsOneWidget);
  });
}
