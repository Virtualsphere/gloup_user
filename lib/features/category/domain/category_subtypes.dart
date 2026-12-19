import 'package:tressy/features/home/domain/entities/filter_state.dart';

/// One round chip under a main category (Figma 05: Haircut → Men's cut,
/// Women's cut, Beard trim, Kids). A sub-type narrows the salon list with a
/// [search] word matched against service names, and/or a [gender].
class CategorySubtype {
  final String label;
  final String? search;
  final GenderFilter? gender;

  /// Bundled picture for the chip; empty falls back to one picked by [label].
  final String image;

  const CategorySubtype(this.label,
      {this.search, this.gender, this.image = ''});
}

/// Sub-types per main category, matched by a word in the category name. A
/// category with no entry keeps the plain main-category chips.
class CategorySubtypes {
  CategorySubtypes._();

  static const Map<String, List<CategorySubtype>> _byKeyword = {
    'hair': [
      CategorySubtype("Men's cut",
          gender: GenderFilter.male, image: 'assets/images/png/gender_men.png'),
      CategorySubtype("Women's cut",
          gender: GenderFilter.female,
          image: 'assets/images/png/hair_style_c.png'),
      CategorySubtype('Beard trim',
          search: 'beard', image: 'assets/images/png/trim.png'),
      CategorySubtype('Kids',
          search: 'kids', image: 'assets/images/png/scissor_1.png'),
    ],
    'beard': [
      CategorySubtype('Trim', search: 'trim', image: 'assets/images/png/trim.png'),
      CategorySubtype('Shave',
          search: 'shave', image: 'assets/images/png/shave.png'),
      CategorySubtype('Styling', search: 'styl'),
    ],
    'facial': [
      CategorySubtype('Cleanup',
          search: 'cleanup', image: 'assets/images/png/facial.png'),
      CategorySubtype('Glow',
          search: 'glow', image: 'assets/images/png/gender_women.png'),
      CategorySubtype('De-tan',
          search: 'tan', image: 'assets/images/png/detain.png'),
      CategorySubtype('Gold', search: 'gold'),
    ],
    'nail': [
      CategorySubtype('Manicure', search: 'manicure'),
      CategorySubtype('Pedicure', search: 'pedicure'),
      CategorySubtype('Nail art', search: 'art'),
      CategorySubtype('Extensions', search: 'extension'),
    ],
    'makeup': [
      CategorySubtype('Bridal', search: 'bridal'),
      CategorySubtype('Party', search: 'party'),
      CategorySubtype('Engagement', search: 'engagement'),
      CategorySubtype('Groom', search: 'groom'),
    ],
    'massage': [
      CategorySubtype('Head', search: 'head'),
      CategorySubtype('Body', search: 'body'),
      CategorySubtype('Foot', search: 'foot'),
      CategorySubtype('Spa', search: 'spa'),
    ],
    'thread': [
      CategorySubtype('Eyebrow', search: 'eyebrow'),
      CategorySubtype('Upper lip', search: 'lip'),
      CategorySubtype('Forehead', search: 'forehead'),
      CategorySubtype('Full face', search: 'face'),
    ],
    'styl': [
      CategorySubtype('Blow dry', search: 'blow'),
      CategorySubtype('Colour', search: 'colo'),
      CategorySubtype('Keratin', search: 'keratin'),
      CategorySubtype('Smoothening', search: 'smooth'),
    ],
  };

  /// Sub-types for a main category name ("Haircut", "Facial"), or empty.
  static List<CategorySubtype> forCategory(String? name) {
    final lower = (name ?? '').trim().toLowerCase();
    if (lower.isEmpty || lower == 'all') return const [];
    for (final entry in _byKeyword.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return const [];
  }
}
