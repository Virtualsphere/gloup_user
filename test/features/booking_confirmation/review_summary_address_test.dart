import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/booking_confirmation/presentation/widgets/review_booking_summary_card.dart';

void main() {
  test('areaSegment skips door and building numbers', () {
    expect(
      ReviewBookingSummaryCard.areaSegment(
          ['Building No : 13', 'Anna Nagar', 'Chennai']),
      'Anna Nagar',
    );
    expect(
      ReviewBookingSummaryCard.areaSegment(['12/4', 'Flat 3B', 'Adyar']),
      'Adyar',
    );
    expect(ReviewBookingSummaryCard.areaSegment(['Anna Nagar']), 'Anna Nagar');
    expect(ReviewBookingSummaryCard.areaSegment(['Plot 9']), 'Plot 9');
    expect(ReviewBookingSummaryCard.areaSegment([]), isNull);
  });
}
