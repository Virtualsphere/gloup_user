class RouteNames {
  RouteNames._();

  // Root
  static const String splash = '/';
  static const String onboarding = '/onboarding';

  // App Launch Flow preview routes
  static const String launchFirstOpen = '/launch/first-open';
  static const String launchChairLoader = '/launch/chair-loader';
  static const String launchSlowNetwork = '/launch/slow-network';
  static const String launchFailure = '/launch/failure';
  static const String launchHomeSkeleton = '/launch/home-skeleton';

  // Auth
  static const String login = '/login';
  static const String otp = '/otp';
  static const String aboutYou = '/about-you';
  static const String locationAccess = '/location-access';
  static const String confirmLocation = '/confirm-location';

  // Main App Routes (Shell Routes with Bottom Nav)
  static const String home = '/home';
  static const String explore = '/explore';
  static const String favorites = '/favorites';
  static const String bookings = '/bookings';

  // Category
  static const String category = '/category';

  // Banner Offers
  static const String bannerOffers = '/banner-offers';

  // Salon Details
  static const String salonDetails = '/salon-details';
  static const String slotBooking = '/salon-details/slot-booking';
  static const String reviewConfirm =
      '/salon-details/slot-booking/review-confirm';

  // Salon Search
  static const String salonSearch = '/salon-search';

  //profile
  static String personalProfile = 'personal_profile';

  //support
  static String support = 'support';
  static String devInfo = 'dev_info';
  static String privacyPolicy = 'privacy_policy';
  static String termsConditions = 'terms_conditions';
  static String cancellation = 'cancellation';
  static String faqs = 'faqs';

  //Invite And Earn
  static String inviteAndEarn = 'invite_and_earn';

  //Settings
  static String settings = 'settings';

  //wallet
  static String wallet = 'wallet';
  static String notifications = 'notifications';
  static String savedGuests = 'saved_guests';

  //Profile
  static String profile = 'profile';
  static String editProfile = 'edit_profile';
  static String reviews = 'reviews';
}
