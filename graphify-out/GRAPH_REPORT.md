# Graph Report - gloup_user  (2026-11-25)

## Corpus Check
- Large corpus: 722 files · ~395,640 words. Semantic extraction will be expensive (many Claude tokens). Consider running on a subfolder.

## Summary
- 5622 nodes · 9009 edges · 259 communities (250 shown, 9 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 99 edges (avg confidence: 0.88)
- Token cost: 368,596 input · 0 output

## Community Hubs (Navigation)
- App Size Constants
- Support & Policy Screens
- App Color Palette
- Country Selector & Guest Shimmers
- Location Picker Page
- Launch Skeleton & Form Widgets
- Profile Card Widgets
- App Icon Constants
- API Route Constants
- Firebase Push Notifications
- Review & Confirm Booking
- Slot Booking BLoC
- Salon Detail Model
- Coupon BLoC
- Booking Details Bottom Sheet
- Add Address Page
- Home Repository & Use Cases
- Service Card Widget
- Home Page
- Category BLoC
- Category Image Widgets
- Custom Text Field
- DI Container & Interceptors
- Confirm Location Page
- Local Storage Service
- Salon Detail Design Tokens
- Map Marker Models
- Salon Detail Entity
- JSON Key Constants
- Notification Deep-Link Routing
- Home BLoC
- Auth Widget Tests
- Profile BLoC
- Route Names
- Search Bar Widget
- App Strings
- My Profile Page
- Enums & Custom Dialogs
- App Theme
- App Launch Local Data
- Auth BLoC & Events
- Explore BLoC
- Salon Card Widget
- Order Repository
- Edit Person Bottom Sheet
- App Launch Failure View
- Services At 49 Page
- Salon Model
- Dev Info
- App Analytics Service
- Guest Repository Impl
- Get Nearby Salons Usecase
- Profile Bloc
- Custom Button
- Gender Toggle Widget
- Misc
- Category Page
- Location Required Dialog
- Salon Search Page
- Order Bloc
- Salon Details Page
- Salon Info Card
- Context Extensions
- Profile Repository Impl
- Main
- Auth Bloc
- Appointment Model
- Home Header
- Saved Address
- User Location Sync Service
- Permission Bottom Sheet
- Widget Test Helpers
- Review Service
- Order Model
- Appointment Entity
- Services At 49 Section
- Add Person Bottom Sheet
- Validators
- Auth Repository Impl
- About You Page
- Guest Event
- Map Marker Entities
- Slot State
- Home Design Tokens
- Text Styles
- Location Provider
- Coupons Bottom Sheet
- Bookings Page
- Salon All Reviews Sheet
- Scrollable Calendar
- App Launch Bloc
- Misc (2)
- Home Models
- Favorites Repository Impl
- Wallet
- Salon Detail State
- Get Salons Usecase
- Dio Network Client
- Architecture
- Salon Details Sections
- Booking Price Calculator
- Guest State
- Home State
- My Reviews
- Profile Entity
- Review Data
- Search State
- String Extensions
- Service Ticker
- Billing Summary Card
- Profile Text Field
- App Images
- App Launch Event
- Order Event
- Home Gender
- Filter State
- Salon Header Section
- Salon Entity
- Login Bottom Sheet
- Login Required Widget
- Circular Chair Indicator
- Feature Catalog
- User Booking Sequence
- Login Page
- Coupon Remote Datasource
- Coupon Repository Impl
- Settings
- Search Bloc
- Search Event
- Salon Details Bottom Bar
- User Architecture
- Phone Input Field
- Order State
- Favorites Page
- Search Remote Datasource
- Salon Detail Event
- Appointment Lifecycle
- Auth Entity
- Social Auth Service
- Recommended Service Card
- Category Repository Impl
- Home Entity
- Presence Heartbeat Service
- Location Access Page
- Salon Address Formatter
- Otp Page
- Appointments Repository Impl
- Favorites State
- Salon Services Section
- Map Markers State
- Misc (3)
- Interceptor
- Risks And Tech Debt
- Salon Details Page Cubit
- Attribution Service
- Misc (4)
- Appointments Remote Datasource
- Category State
- Onboarding Page
- Salon Remote Datasource
- Reason Prompt Sheet
- Profile Model
- Go Router Navigation
- C4 Context
- Theme Provider
- App Launch Flow Page
- Service Item Widget
- Location Widget
- Slot Day Result
- C4 Containers
- Glossary
- Home Redesign Requirements
- Guest Entity
- Date Formatter
- Guest Bloc
- Category Remote Datasource
- Map Markers Event
- Custom Search Field
- Map Marker Manager
- Navigation And Deep Links
- Build Release Deployment
- Architecture (2)
- Api Exception
- Themes
- App Launch State
- Salon Gallery Section
- Search Salons Usecase
- Slot Entity
- Misc (5)
- Home Page Test
- Force Update Strategy
- Networking And Auth
- Salon Detail Entity (2)
- Failures
- Category Image Resolver
- App Launch Repository Impl
- Booking Remote Datasource
- Coupon Card
- Explore State
- Service Category Model
- Filter Badges
- Salon Details Shimmers
- Slot Remote Datasource
- Add Rating Dialogue
- Profile Appbar
- Dio Client
- Architecture (3)
- Analytics Route Observer
- Analytics Tap Tracker
- App Version Service
- App Launch Status
- Auth Remote Datasource
- Category Event
- Misc (6)
- Favorites Bloc
- Profile Remote Datasources
- Responsive Ellipsis Text
- App Logger
- App Architecture
- Home Redesign Requirements (2)
- Architecture Documentation Plan
- Strings
- String Extensions (2)
- Image Url Resolver
- Guest Remote Datasource
- Order Entity
- Bookings Page (2)
- Explore Event
- Favorites Remote Datasource
- Salon Details Page State
- Offer Badge
- Home Header Test
- Architecture (4)
- Architecture (5)
- Cancellation Policy
- Auth Session Manager
- Force Update Service
- Image Cache Dimensions
- Coupon Entity
- Favorite Model
- Favorites List Model
- Custom Rating Bar
- Appointments State
- Home Gender Store
- Salon Details Action Bar
- Access Token Migration
- App Launch Repository
- Misc (7)
- Appointments Bloc
- Favorites Event
- Misc (8)
- About You Page (2)
- App Analytics Service (2)
- About You Page (3)
- Access Token Migration Test
- Booking Price Calculator Test
- Misc (9)
- Location Page
- Architecture (6)

## God Nodes (most connected - your core abstractions)
1. `LocationProvider` - 54 edges
2. `ProfileBloc` - 50 edges
3. `AuthBloc` - 30 edges
4. `DioClient` - 27 edges
5. `GuestBloc` - 22 edges
6. `SearchBloc` - 22 edges
7. `CategoryBloc` - 21 edges
8. `FavoritesBloc` - 19 edges
9. `Feature Catalog` - 19 edges
10. `HomeBloc` - 17 edges

## Surprising Connections (you probably didn't know these)
- `MockDioClient` --implements--> `DioClient`  [EXTRACTED]
  test/features/auth/about_you_page_test.dart → lib/core/network/dio_client.dart
- `MockAuthBloc` --implements--> `AuthBloc`  [EXTRACTED]
  test/features/auth/login_page_test.dart → lib/features/auth/presentation/bloc/auth_bloc.dart
- `MockAuthBloc` --implements--> `AuthBloc`  [EXTRACTED]
  test/features/auth/otp_page_test.dart → lib/features/auth/presentation/bloc/auth_bloc.dart
- `main` --calls--> `SendOtpEvent`  [EXTRACTED]
  test/features/auth/login_page_test.dart → lib/features/auth/presentation/bloc/auth_event.dart
- `MockCategoryBloc` --implements--> `CategoryBloc`  [EXTRACTED]
  test/helpers/widget_test_helpers.dart → lib/features/category/presentation/bloc/category_bloc.dart

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Auth header and session expiry handling** — docs_architecture_dioclient, docs_architecture_authinterceptor, docs_architecture_authsessionmanager, docs_architecture_flutter_secure_storage_token, docs_architecture_go_router_app_router [EXTRACTED 1.00]
- **First ADRs to write** — docs_architecture_documentation_plan_adr_0001_clean_architecture_bloc, docs_architecture_documentation_plan_adr_0002_get_it, docs_architecture_documentation_plan_adr_0003_go_router, docs_architecture_documentation_plan_adr_0004_dio_interceptors, docs_architecture_documentation_plan_adr_0005_dartz_either [EXTRACTED 1.00]
- **Screens sharing SalonCard** — docs_home_redesign_requirements_home_screen, docs_home_redesign_requirements_category_page, docs_home_redesign_requirements_favorites_screen, docs_home_redesign_requirements_salon_card [EXTRACTED 1.00]
- **API request pipeline: DioClient, auth token, Either failure mapping** — docs_adr_0004_dio_network_client_dioclient, docs_adr_0004_dio_network_client_auth_interceptor, docs_adr_0006_secure_access_token_storage_flutter_secure_storage, docs_adr_0005_either_failure_results_either_failure_t [INFERRED 0.85]
- **Release and update delivery: Shorebird patches, force updates, version metadata, dependency pin** — docs_adr_0009_shorebird_code_push_shorebird_patches, docs_adr_0010_force_update_strategy_forceupdateservice, docs_adr_0011_platform_version_lines_platform_version_lines, docs_adr_0014_package_info_plus_pin_package_info_plus_override [INFERRED 0.75]
- **App architecture foundation: clean architecture, BLoC, get_it, go_router** — docs_adr_0001_clean_architecture_with_bloc_feature_oriented_clean_architecture, docs_adr_0001_clean_architecture_with_bloc_bloc_cubit_state, docs_adr_0002_get_it_dependency_injection_get_it_service_locator, docs_adr_0003_go_router_navigation_go_router [INFERRED 0.75]
- **Clean Architecture Layer Flow** — docs_architecture_03_c4_containers_presentation_layer, docs_architecture_03_c4_containers_domain_layer, docs_architecture_03_c4_containers_data_layer, docs_architecture_03_c4_containers_dioclient [EXTRACTED 1.00]
- **Session Authentication Lifecycle** — docs_architecture_07_networking_and_auth_authinterceptor, docs_architecture_03_c4_containers_localstorageservice, docs_architecture_10_local_storage_and_caching_fluttersecurestorage, docs_architecture_10_local_storage_and_caching_token_migration, docs_architecture_02_c4_context_userauth_header, docs_architecture_07_networking_and_auth_presence_heartbeat [INFERRED 0.85]
- **Booking Price Breakdown Inputs** — docs_architecture_08_data_flows_bookingpricecalculator, docs_architecture_16_glossary_payable_price, docs_architecture_16_glossary_original_price_mrp, docs_architecture_16_glossary_coupon, docs_architecture_16_glossary_platform_fee, docs_architecture_16_glossary_gloup_cash [INFERRED 0.85]
- **Main appointment path** — docs_architecture_diagrams_appointment_lifecycle_pending, docs_architecture_diagrams_appointment_lifecycle_booked, docs_architecture_diagrams_appointment_lifecycle_confirmed, docs_architecture_diagrams_appointment_lifecycle_completed, docs_architecture_diagrams_appointment_lifecycle_reviewed, docs_architecture_diagrams_appointment_lifecycle_review_pending [EXTRACTED 1.00]
- **Cancellation exits** — docs_architecture_diagrams_appointment_lifecycle_pending, docs_architecture_diagrams_appointment_lifecycle_booked, docs_architecture_diagrams_appointment_lifecycle_confirmed, docs_architecture_diagrams_appointment_lifecycle_cancelled [EXTRACTED 1.00]
- **Booking path: salon -> slot -> confirm -> Razorpay -> backend** — docs_architecture_diagrams_user_architecture_salon, docs_architecture_diagrams_user_architecture_slot, docs_architecture_diagrams_user_architecture_confirm, docs_architecture_diagrams_user_architecture_razorpay, docs_architecture_diagrams_user_architecture_backend [EXTRACTED 1.00]
- **Clean architecture layers** — docs_architecture_diagrams_user_architecture_confirm, docs_architecture_diagrams_user_architecture_usecases, docs_architecture_diagrams_user_architecture_data, docs_architecture_diagrams_user_architecture_storage, docs_architecture_diagrams_user_architecture_backend [EXTRACTED 1.00]
- **Platform services outside the booking path** — docs_architecture_diagrams_user_architecture_router, docs_architecture_diagrams_user_architecture_fcm, docs_architecture_diagrams_user_architecture_shorebird, docs_architecture_diagrams_user_architecture_maps, docs_architecture_diagrams_user_architecture_cdn, docs_architecture_diagrams_user_architecture_signin, docs_architecture_diagrams_user_architecture_backend [EXTRACTED 1.00]
- **Booking payment happy path (create order, checkout, verify)** — docs_architecture_diagrams_user_booking_sequence_user, docs_architecture_diagrams_user_booking_sequence_bookingconfirmation, docs_architecture_diagrams_user_booking_sequence_post_createorder, docs_architecture_diagrams_user_booking_sequence_razorpay, docs_architecture_diagrams_user_booking_sequence_post_paymentsuccess, docs_architecture_diagrams_user_booking_sequence_bookings [EXTRACTED 1.00]
- **Booking payment failure and cancel flow** — docs_architecture_diagrams_user_booking_sequence_razorpay, docs_architecture_diagrams_user_booking_sequence_paymentfailedevent, docs_architecture_diagrams_user_booking_sequence_post_cancel_pending_order, docs_architecture_diagrams_user_booking_sequence_pending_appointment, docs_architecture_diagrams_user_booking_sequence_unpaid_booking_expiry [EXTRACTED 1.00]
- **OrderBloc payment events** — docs_architecture_diagrams_user_booking_sequence_createorderevent, docs_architecture_diagrams_user_booking_sequence_verifypaymentevent, docs_architecture_diagrams_user_booking_sequence_paymentfailedevent [EXTRACTED 1.00]

## Communities (259 total, 9 thin omitted)

### Community 0 - "App Size Constants"
Cohesion: 0.02
Nodes (100): appBarElevation, appBarHeight, AppSizes, borderWidth, borderWidthSmall, borderWidthThick, borderWidthThin, bottomNavHeight (+92 more)

### Community 1 - "Support & Policy Screens"
Cohesion: 0.03
Nodes (86): build, Cancellation, _CancellationContent, _launchWebsite, _WebsiteLinkText, build, Faq, _FaqContent (+78 more)

### Community 2 - "App Color Palette"
Cohesion: 0.02
Nodes (82): accent, accentLight, AppColors, background, backgroundDark, black, border, borderColor (+74 more)

### Community 3 - "Country Selector & Guest Shimmers"
Cohesion: 0.03
Nodes (58): build, CountryCodeSelector, initialSelection, _guestCardShimmer, guestListShimmer, GuestShimmers, _bookingCardShimmer, bookingListShimmer (+50 more)

### Community 4 - "Location Picker Page"
Cohesion: 0.03
Nodes (73): background, build, _buildAddAddressRow, _buildCurrentLocationRow, _buildDefaultContent, _buildHeader, _buildIssueCard, _buildLocalityRow (+65 more)

### Community 5 - "Launch Skeleton & Form Widgets"
Cohesion: 0.03
Nodes (58): AppLaunchHomeSkeletonView, build, _buildNavItem, locality, build, cityName, _CityPill, LiveCitiesSection (+50 more)

### Community 6 - "Profile Card Widgets"
Cohesion: 0.04
Nodes (50): age, build, gender, isSelected, name, onEdit, onTap, ProfileCard (+42 more)

### Community 7 - "App Icon Constants"
Cohesion: 0.03
Nodes (61): AppIcons, arrowBack, bfButton, call, camera, cancel, cancelNotAllowed, copy (+53 more)

### Community 8 - "API Route Constants"
Cohesion: 0.03
Nodes (60): addGuest, addReview, ApiRoutes, appEvents, appleLogin, attribution, bannerImageBaseUrl, baseUrl (+52 more)

### Community 9 - "Firebase Push Notifications"
Cohesion: 0.04
Nodes (42): androidDetails, androidSettings, body, clearPendingLaunchMessage, darwinDetails, darwinSettings, data, decodeNotificationPayload (+34 more)

### Community 10 - "Review & Confirm Booking"
Cohesion: 0.04
Nodes (40): addedServices, availableCoupons, _billingBreakdown, bookingData, _buildContactDetailRow, _buildContactDetailsSection, _buildGloupCashCheckbox, _buildRecommendedServices (+32 more)

### Community 11 - "Slot Booking BLoC"
Cohesion: 0.06
Nodes (41): getSlotStatusUseCase, getStoreHolidaysUseCase, _onClearSelectedSlot, _onLoadHolidays, _onLoadSlots, _onSelectSlot, SlotBloc, ClearSelectedSlotEvent (+33 more)

### Community 12 - "Salon Detail Model"
Cohesion: 0.04
Nodes (48): about, address, AmbientModel, ambients, category, closingTime, discountPercentage, duration (+40 more)

### Community 13 - "Coupon BLoC"
Cohesion: 0.06
Nodes (37): CouponBloc, getActiveCouponsUseCase, _mapFailureToMessage, _onGetActiveCoupons, _onRefreshCoupons, CouponEvent, GetActiveCouponsEvent, props (+29 more)

### Community 14 - "Booking Details Bottom Sheet"
Cohesion: 0.04
Nodes (42): BookingContactDetails, _BookingDetailsBottomSheet, _BookingDetailsBottomSheetState, build, _buildGenderSelector, controller, createState, dispose (+34 more)

### Community 15 - "Add Address Page"
Cohesion: 0.04
Nodes (45): AddAddressPage, _AddAddressPageState, _AddressField, _area, build, _buildForm, _buildMap, _buildSaveBar (+37 more)

### Community 16 - "Home Repository & Use Cases"
Cohesion: 0.05
Nodes (36): dataSource, getCarouselBanners, getPopularServices, getTopSalons, HomeRepositoryImpl, networkInfo, getCarouselBanners, getPopularServices (+28 more)

### Community 17 - "Service Card Widget"
Cohesion: 0.05
Nodes (40): brushFill, brushHeight, build, _buildServiceList, cardBase, cardGradient, cardHeight, cardOverlay (+32 more)

### Community 18 - "Home Page"
Cohesion: 0.05
Nodes (35): LocationProvider, AppRouter, didChangeDependencies, _buildLocationBlockedBanner, _checkPendingReviews, createState, _currentCarouselIndex, didChangeAppLifecycleState (+27 more)

### Community 19 - "Category BLoC"
Cohesion: 0.07
Nodes (36): CategoryBloc, getCategoriesUseCase, getSalonsUseCase, _mapFailureToMessage, _onLoadCategories, _onLoadCategorySalons, _onRefreshCategories, CategoryEvent (+28 more)

### Community 20 - "Category Image Widgets"
Cohesion: 0.05
Nodes (34): apiCategories, build, CategoryImage, categoryName, _fallbackAsset, fit, height, imageUrl (+26 more)

### Community 21 - "Custom Text Field"
Cohesion: 0.05
Nodes (32): build, child, controller, copyWith, CustomTextField, DecoratedInputBorder, dimensions, ExpiryDateFormatter (+24 more)

### Community 22 - "DI Container & Interceptors"
Cohesion: 0.06
Nodes (16): initializeDependencies, sl, AuthInterceptor, LoggerInterceptor, getSlotStatus, getStoreHolidays, networkInfo, remoteDataSource (+8 more)

### Community 23 - "Confirm Location Page"
Cohesion: 0.05
Nodes (36): _area, _blue, _border, build, _buildChip, _buildConfirmBar, _buildDetails, _buildPin (+28 more)

### Community 24 - "Local Storage Service"
Cohesion: 0.05
Nodes (35): _accessTokenCacheReady, _cachedAccessToken, clearAll, clearDismissedPendingReviews, clearTokens, dismissPendingReviewAppointment, getBool, getDismissedPendingReviewAppointmentIds (+27 more)

### Community 25 - "Salon Detail Design Tokens"
Cohesion: 0.05
Nodes (37): accentBlue, addButtonBg, addedButtonBg, addedButtonBorder, addedButtonText, carouselGradient, carouselHeightFraction, chipCategoryBg (+29 more)

### Community 26 - "Map Marker Models"
Cohesion: 0.05
Nodes (38): avgRating, bounds, categoryId, ClusterBoundsModel, clusteringEnabled, ClusterModel, clusters, count (+30 more)

### Community 27 - "Salon Detail Entity"
Cohesion: 0.05
Nodes (38): about, address, ambients, category, closingTime, discountPercentage, duration, gender (+30 more)

### Community 28 - "JSON Key Constants"
Cohesion: 0.05
Nodes (37): address, averageRating, basicInfo, bookedDate, bookingDate, categoryId, commonData, data (+29 more)

### Community 29 - "Notification Deep-Link Routing"
Cohesion: 0.06
Nodes (25): _categoryExtra, extra, _firstNonEmpty, location, navigateFromData, navigateFromMessage, _NotificationRouteKind, NotificationRoutes (+17 more)

### Community 30 - "Home BLoC"
Cohesion: 0.09
Nodes (31): getCarouselBannersUseCase, getPopularServicesUseCase, getSalonsUseCase, getTopSalonsUseCase, HomeBloc, _mapFailureToMessage, _onLoadAllHomeData, _onLoadCarouselBanners (+23 more)

### Community 31 - "Auth Widget Tests"
Cohesion: 0.07
Nodes (14): main, dioClient, main, MockDioClient, pumpAboutYouPage, authBloc, pumpLoginPage, tapContinue (+6 more)

### Community 32 - "Profile BLoC"
Cohesion: 0.11
Nodes (35): _contactFromBookingData, _promptForContactDetails, _requestProfileIfNeeded, _requestProfileIfNeeded, ProfileBloc, GetProfileEvent, LogoutEvent, note (+27 more)

### Community 33 - "Route Names"
Cohesion: 0.06
Nodes (35): aboutYou, bookings, cancellation, category, confirmLocation, devInfo, editProfile, explore (+27 more)

### Community 34 - "Search Bar Widget"
Cohesion: 0.06
Nodes (30): build, onSettingsTap, onTap, padding, SearchBarWidget, showBorder, backgroundColor, borderRadius (+22 more)

### Community 35 - "App Strings"
Cohesion: 0.06
Nodes (34): add, appName, AppStrings, back, cancel, confirm, delete, done (+26 more)

### Community 36 - "My Profile Page"
Cohesion: 0.06
Nodes (29): build, calculateAge, calculatedAge, cityController, countryController, createState, dateOfBirthController, dispose (+21 more)

### Community 37 - "Enums & Custom Dialogs"
Cohesion: 0.06
Nodes (24): ImageType, ServiceStatus, CustomDialogues, showCancelDialogue, showLoadingDialogue, showLocationPermissionDialogue, showNotAllowedCancelDialogue, apiImageUrl (+16 more)

### Community 38 - "App Theme"
Cohesion: 0.06
Nodes (24): AppTheme, darkTheme, lightTheme, icon, onTap, ProfileListTile, Support, build (+16 more)

### Community 39 - "App Launch Local Data"
Cohesion: 0.07
Nodes (24): AppLaunchLocalDataSource, AppLaunchLocalDataSourceImpl, isFirstOpen, markFirstOpenCompleted, build, HomeProfileAvatar, amount, createState (+16 more)

### Community 40 - "Auth BLoC & Events"
Cohesion: 0.12
Nodes (32): AuthBloc, AppleSignInEvent, AuthEvent, GoogleSignInEvent, otp, phone, props, ResetAuthEvent (+24 more)

### Community 41 - "Explore BLoC"
Cohesion: 0.09
Nodes (27): ExploreBloc, getSalonsUseCase, _mapFailureToMessage, _onLoadSalons, _onRefreshSalons, ExploreEvent, LoadExploreSalonsEvent, RefreshExploreSalonsEvent (+19 more)

### Community 42 - "Salon Card Widget"
Cohesion: 0.06
Nodes (29): address, build, _buildContent, _buildDynamicServiceBadge, _buildImageCarousel, _buildSalonInfo, categories, createState (+21 more)

### Community 43 - "Order Repository"
Cohesion: 0.08
Nodes (23): cancelPendingOrder, createOrder, dataSource, networkInfo, OrderRepositoryImpl, verifyPayment, cancelPendingOrder, createOrder (+15 more)

### Community 44 - "Edit Person Bottom Sheet"
Cohesion: 0.06
Nodes (32): age, _ageCtrl, build, controller, createState, dispose, _EditPersonBottomSheet, _EditPersonBottomSheetState (+24 more)

### Community 45 - "App Launch Failure View"
Cohesion: 0.07
Nodes (21): AppLaunchChairLoaderView, build, locality, AppLaunchFailureView, build, errorCode, errorMessage, onOpenNetworkSettings (+13 more)

### Community 46 - "Services At 49 Page"
Cohesion: 0.06
Nodes (31): build, _buildCategoriesRow, _buildCategoryShimmer, _buildFiltersRow, _buildSliverAppBar, _buildStatusText, _carouselImages, _categories (+23 more)

### Community 47 - "Salon Model"
Cohesion: 0.06
Nodes (31): address, categories, displayAddress, distance, dynamicServices, fromJson, id, images (+23 more)

### Community 48 - "Dev Info"
Cohesion: 0.07
Nodes (22): build, child, CircleBorderContainer, CircleContainer, createState, DevInfo, _DevInfoState, height (+14 more)

### Community 49 - "App Analytics Service"
Cohesion: 0.06
Nodes (29): _cleanText, _currentScreen, _currentScreenStartTime, didChangeAppLifecycleState, _enqueue, flush, _flushInterval, initialize (+21 more)

### Community 50 - "Guest Repository Impl"
Cohesion: 0.08
Nodes (22): fromJson, toEntity, toJson, addGuest, getAllGuests, GuestRepositoryImpl, networkInfo, remoteDataSource (+14 more)

### Community 51 - "Get Nearby Salons Usecase"
Cohesion: 0.08
Nodes (23): MapMarkersEntity, dataSource, getClusteredMarkers, getNearbySalons, networkInfo, SearchRepositoryImpl, searchSalons, getClusteredMarkers (+15 more)

### Community 52 - "Profile Bloc"
Cohesion: 0.08
Nodes (25): call, DeleteProfileUseCase, GetProfileUseCase, LogoutUseCase, repository, UpdateProfileUseCase, deleteProfileUseCase, getProfileUseCase (+17 more)

### Community 53 - "Custom Button"
Cohesion: 0.07
Nodes (25): alignment, backgroundColor, build, buttonColor, buttonHeight, ButtonProgressBar, CustomFullButton, CustomFullPayButton (+17 more)

### Community 54 - "Gender Toggle Widget"
Cohesion: 0.07
Nodes (26): accentColor, borderColor, build, createState, _current, defaultHeight, designWidth, didUpdateWidget (+18 more)

### Community 55 - "Misc"
Cohesion: 0.07
Nodes (5): build, error, _ErrorPage, router, _routes

### Community 56 - "Category Page"
Cohesion: 0.07
Nodes (26): build, _buildSearchInput, categoryId, categoryIndex, categoryName, _CategorySectionDelegate, createState, _debounceTimer (+18 more)

### Community 57 - "Location Required Dialog"
Cohesion: 0.07
Nodes (26): build, LocationPermissionDialog, onAllow, onDeny, onEnterManually, show, build, cancelLabel (+18 more)

### Community 58 - "Salon Search Page"
Cohesion: 0.07
Nodes (19): build, createState, _debounceTimer, dispose, _draggableController, _initialPosition, initState, _isLoadingMarkers (+11 more)

### Community 59 - "Order Bloc"
Cohesion: 0.09
Nodes (19): CancelPendingOrderUseCase, CreateOrderUseCase, VerifyPaymentUseCase, cancelPendingOrderUseCase, createOrderUseCase, _onCreateOrder, _onPaymentFailed, _onRazorpayOpened (+11 more)

### Community 60 - "Salon Details Page"
Cohesion: 0.08
Nodes (16): SalonDetailsPageCubit, SalonDetailsPageState, _bottomNavAnimation, _bottomNavController, build, _buildContent, createState, dispose (+8 more)

### Community 61 - "Salon Info Card"
Cohesion: 0.07
Nodes (25): build, imageUrl, name, role, TeamMemberCard, build, _buildInitialAvatar, _buildProfileAvatar (+17 more)

### Community 62 - "Context Extensions"
Cohesion: 0.07
Nodes (22): appSurface, canPop, colorScheme, goTo, goToNamed, isDarkMode, isKeyboardVisible, keyboardHeight (+14 more)

### Community 63 - "Profile Repository Impl"
Cohesion: 0.08
Nodes (19): NetworkInfoImpl, isConnected, NetworkInfo, dataSource, deleteProfile, getProfile, logout, networkInfo (+11 more)

### Community 64 - "Main"
Cohesion: 0.08
Nodes (15): _isGloupBackend, _isUnauthorizedResponse, onError, onRequest, _shouldForceLogout, build, createState, didChangeAppLifecycleState (+7 more)

### Community 65 - "Auth Bloc"
Cohesion: 0.08
Nodes (21): SendOtpUseCase, VerifyOtpUseCase, authRepository, _mapFailureToMessage, _onAppleSignIn, _onGoogleSignIn, _onResetAuth, _onSendOtp (+13 more)

### Community 66 - "Appointment Model"
Cohesion: 0.07
Nodes (27): addressLine1, addressLine2, amount, AppointmentItemModel, AppointmentModel, appointmentStatus, averageRating, bookingDate (+19 more)

### Community 67 - "Home Header"
Cohesion: 0.07
Nodes (26): avatar, banner, build, formatWallet, gender, _GenderTabs, HomeHeader, isLoading (+18 more)

### Community 68 - "Saved Address"
Cohesion: 0.07
Nodes (27): area, city, copyWith, flat, fromJson, fullLine, id, _key (+19 more)

### Community 69 - "User Location Sync Service"
Cohesion: 0.07
Nodes (24): _attachLiveStream, _canPost, didChangeAppLifecycleState, _hasLocationPermission, initialize, instance, _lastLiveLat, _lastLiveLng (+16 more)

### Community 70 - "Permission Bottom Sheet"
Cohesion: 0.07
Nodes (26): accent, accentBlue, build, extra, height, illustration, label, MapPinIllustration (+18 more)

### Community 71 - "Widget Test Helpers"
Cohesion: 0.08
Nodes (24): MockAuthBloc, MockAuthBloc, bloc, buildHomePageTestHarness, buildTestMaterialApp, category, _defaultCategoryBloc, _defaultFavoritesBloc (+16 more)

### Community 72 - "Review Service"
Cohesion: 0.08
Nodes (25): addressLine1, appointmentId, bookingDate, city, deleteReview, description, fetchMyReviews, fetchPendingReviews (+17 more)

### Community 73 - "Order Model"
Cohesion: 0.08
Nodes (25): bookingDate, bookingFor, couponCode, couponDiscount, couponId, customerEmail, customerName, customerPhone (+17 more)

### Community 74 - "Appointment Entity"
Cohesion: 0.08
Nodes (25): addressLine1, addressLine2, amount, AppointmentEntity, AppointmentItemEntity, appointmentStatus, averageRating, bookingDate (+17 more)

### Community 75 - "Services At 49 Section"
Cohesion: 0.09
Nodes (19): _searchArea, GenderTab, build, createState, _fetchCategories, initState, _isLoading, _isMenSelected (+11 more)

### Community 76 - "Add Person Bottom Sheet"
Cohesion: 0.08
Nodes (24): _AddPersonBottomSheet, _AddPersonBottomSheetState, AddPersonResult, age, _ageCtrl, build, controller, createState (+16 more)

### Community 77 - "Validators"
Cohesion: 0.08
Nodes (21): email, gender, genders, _indianMobileRegex, indianPhone, isEmail, isPhone, isValidGender (+13 more)

### Community 78 - "Auth Repository Impl"
Cohesion: 0.10
Nodes (17): appleLogin, AuthRepositoryImpl, googleLogin, networkInfo, remoteDataSource, sendOtp, verifyOtp, appleLogin (+9 more)

### Community 79 - "About You Page"
Cohesion: 0.09
Nodes (23): AboutYouPage, _AboutYouPageState, color, createState, dioClient, dispose, _FemaleIcon, _GenderCard (+15 more)

### Community 80 - "Guest Event"
Cohesion: 0.13
Nodes (22): GuestBloc, AddGuestEvent, age, gender, GuestEvent, guestId, index, LoadGuestsEvent (+14 more)

### Community 81 - "Map Marker Entities"
Cohesion: 0.08
Nodes (23): avgRating, bounds, ClusterBoundsEntity, ClusterEntity, clusteringEnabled, clusters, count, hasPremium (+15 more)

### Community 82 - "Slot State"
Cohesion: 0.08
Nodes (23): availableSlots, bookedSlots, copyWithError, copyWithHolidays, copyWithLoading, copyWithSelectedSlot, copyWithSuccess, currentDate (+15 more)

### Community 83 - "Home Design Tokens"
Cohesion: 0.09
Nodes (22): accentBlue, accentBlueBg, border, cardRadius, chipRadius, designWidth, heroBannerBg, HomeDesignTokens (+14 more)

### Community 84 - "Text Styles"
Cohesion: 0.09
Nodes (19): AppTextStyle, BodyTextColors, BodyTextHint, build, color, decoration, decorationColor, fontSize (+11 more)

### Community 85 - "Location Provider"
Cohesion: 0.09
Nodes (22): _area, _city, clearLocation, clearUpdateFlag, _defaultArea, _defaultCity, _defaultLatitude, _defaultLongitude (+14 more)

### Community 86 - "Coupons Bottom Sheet"
Cohesion: 0.09
Nodes (20): ReviewConfirmPage, build, couponCode, CouponData, coupons, _CouponsBottomSheet, _CouponsBottomSheetState, createState (+12 more)

### Community 87 - "Bookings Page"
Cohesion: 0.09
Nodes (18): _appointmentsBloc, _bannerPlaceholder, _buildBookingCard, _buildContent, _buildList, _canRateBooking, createState, dispose (+10 more)

### Community 88 - "Salon All Reviews Sheet"
Cohesion: 0.10
Nodes (18): _activeFilterIndex, build, createState, initialFilterIndex, initState, isDarkMode, SalonAllReviewsSheet, _SalonAllReviewsSheetState (+10 more)

### Community 89 - "Scrollable Calendar"
Cohesion: 0.10
Nodes (19): build, createState, currentMonth, dates, dispose, _generateDates, holidayDates, initState (+11 more)

### Community 90 - "App Launch Bloc"
Cohesion: 0.09
Nodes (20): _bootstrapInProgress, checkLaunchStatusUseCase, close, _keepWaiting, minAnimationMs, _onAppLaunchTick, _onBrowseSavedSalons, _onCompleteAppLaunch (+12 more)

### Community 91 - "Misc (2)"
Cohesion: 0.11
Nodes (13): AppLaunchRepositoryImpl, AppLaunchRepository, call, CheckLaunchStatusUseCase, repository, call, repository, ResolveLaunchAreaUseCase (+5 more)

### Community 92 - "Home Models"
Cohesion: 0.09
Nodes (18): CategoryModel, fromJson, toJson, CategoryEntity, CarouselBannerModel, fromJson, id, imageUrl (+10 more)

### Community 93 - "Favorites Repository Impl"
Cohesion: 0.11
Nodes (15): FavoritesRepositoryImpl, getFavorites, networkInfo, remoteDataSource, toggleFavorite, FavoriteEntity, FavoritesRepository, getFavorites (+7 more)

### Community 94 - "Wallet"
Cohesion: 0.10
Nodes (18): amountController, amounts, build, capitalizeWords, cleanDateTime, createState, DepositBottomSheet, _DepositBottomSheetState (+10 more)

### Community 95 - "Salon Detail State"
Cohesion: 0.10
Nodes (17): SalonDetailEntity, getSalonDetails, copyWithError, copyWithFavoriteToggled, copyWithLoading, copyWithSuccess, errorMessage, initial (+9 more)

### Community 96 - "Get Salons Usecase"
Cohesion: 0.10
Nodes (16): dataSource, getSalons, networkInfo, SalonRepositoryImpl, getSalons, SalonRepository, call, category (+8 more)

### Community 97 - "Dio Network Client"
Cohesion: 0.10
Nodes (18): ADR Template, ADR-0001: Feature-Oriented Clean Architecture with BLoC, BLoC/Cubit Feature State, Provider for Global Theme/Location State, ADR-0002: get_it for Dependency Injection, get_it Service Locator, ADR-0004: Dio with Interceptors for API Access, API_BASE_URL (+10 more)

### Community 98 - "Architecture"
Cohesion: 0.11
Nodes (17): Dependency pins (google_maps_flutter_android, package_info_plus 10.1.0), DioClient, ADR-0001 Clean Architecture per feature with BLoC, ADR-0002 get_it for DI, ADR-0004 Dio with interceptors, ADR-0005 dartz Either<Failure,T>, ADR-0009 Shorebird OTA patches, ADR-0010 Force update via upgrader/in_app_update (+9 more)

### Community 99 - "Salon Details Sections"
Cohesion: 0.10
Nodes (17): build, _buildAboutSection, _buildAmbientsSection, _buildLocationSection, _buildOpeningHoursSection, _buildSection, _buildSectionShimmer, buildSectionShimmers (+9 more)

### Community 100 - "Booking Price Calculator"
Cohesion: 0.10
Nodes (19): BookingPriceBreakdown, BookingPriceCalculator, couponDiscount, defaultGstPercentage, finalTotal, fromServices, gstAmount, gstPercentage (+11 more)

### Community 101 - "Guest State"
Cohesion: 0.10
Nodes (20): addSuccessMessage, copyWithAdding, copyWithAddSuccess, copyWithError, copyWithLoading, copyWithSelectedGuest, copyWithSuccess, copyWithUpdateSuccess (+12 more)

### Community 102 - "Home State"
Cohesion: 0.10
Nodes (20): carouselBanners, carouselError, copyWith, hasAllData, hasMoreRecommended, isAnyLoading, isCarouselLoading, isLoadingMoreRecommended (+12 more)

### Community 103 - "My Reviews"
Cohesion: 0.10
Nodes (18): build, _buildBody, createState, _error, _handleDelete, _handleEdit, initState, isDarkMode (+10 more)

### Community 104 - "Profile Entity"
Cohesion: 0.10
Nodes (20): age, city, copyWith, country, dateOfBirth, email, firstname, fullName (+12 more)

### Community 105 - "Review Data"
Cohesion: 0.10
Nodes (20): addressLine1, addressLine2, city, cretaedAt, district, id, landmark, latitude (+12 more)

### Community 106 - "Search State"
Cohesion: 0.15
Nodes (20): SearchBloc, categoryId, copyWith, currentPage, currentSalons, gender, hasMore, isSearchActive (+12 more)

### Community 107 - "String Extensions"
Cohesion: 0.10
Nodes (16): isEmptyOrNull, isNullOrEmpty, isNumeric, NullableStringExtensions, orDefault, removeWhitespace, StringExtensions, toTitleCase (+8 more)

### Community 108 - "Service Ticker"
Cohesion: 0.10
Nodes (19): _asDouble, _badgeTextColor, build, _buildItem, createState, _currentIndex, didUpdateWidget, dispose (+11 more)

### Community 109 - "Billing Summary Card"
Cohesion: 0.10
Nodes (17): build, isPrimary, LaunchActionButton, onPressed, title, width, appliedCouponCode, BillingSummaryCard (+9 more)

### Community 110 - "Profile Text Field"
Cohesion: 0.10
Nodes (18): build, controller, focusNode, hintText, includeOuterPadding, inputAction, inputType, isReadOnly (+10 more)

### Community 111 - "App Images"
Cohesion: 0.10
Nodes (19): AppImages, call, cancellation, faq, genderMen, genderWomen, locationOnboardingMap, loginBg (+11 more)

### Community 112 - "App Launch Event"
Cohesion: 0.23
Nodes (19): AppLaunchBloc, AppLaunchEvent, AppLaunchTick, BrowseSavedSalonsTriggered, CompleteAppLaunchTriggered, forceChairLoader, forceFailure, forceFirstOpen (+11 more)

### Community 113 - "Order Event"
Cohesion: 0.20
Nodes (19): CreateOrderRequest, OrderBloc, CreateOrderEvent, OrderEvent, orderId, PaymentFailedEvent, props, RazorpayOpenedEvent (+11 more)

### Community 114 - "Home Gender"
Cohesion: 0.11
Nodes (14): id, imageUrl, label, props, message, props, success, apiValue (+6 more)

### Community 115 - "Filter State"
Cohesion: 0.10
Nodes (18): activeCount, copyWith, empty, FilterState, gender, GenderFilter, hasOffers, isEmpty (+10 more)

### Community 116 - "Salon Header Section"
Cohesion: 0.10
Nodes (18): activeTabIndex, build, _buildInfoSection, _buildInfoSheet, _buildLanguageBadge, _buildSalonGenderTag, _buildTabBar, _buildTitleAndCrownSection (+10 more)

### Community 117 - "Salon Entity"
Cohesion: 0.10
Nodes (19): address, categories, displayAddress, distance, dynamicServices, id, images, isFavorite (+11 more)

### Community 118 - "Login Bottom Sheet"
Cohesion: 0.10
Nodes (15): _countdownTimer, createState, dispose, _formKey, _fullPhoneNumber, _goBackToPhone, _isLoading, _isResending (+7 more)

### Community 119 - "Login Required Widget"
Cohesion: 0.11
Nodes (18): build, _buildLoginPrompt, buttonText, _checkAuthentication, child, createState, didChangeAppLifecycleState, dispose (+10 more)

### Community 120 - "Circular Chair Indicator"
Cohesion: 0.11
Nodes (15): _animController, arcColor, build, ChairIndicatorMode, CircularChairIndicator, _CircularChairIndicatorState, createState, didUpdateWidget (+7 more)

### Community 121 - "Feature Catalog"
Cohesion: 0.11
Nodes (19): auth feature, AuthBloc, bookings feature, category feature, coupons feature, Feature Catalog, explore feature, favorites feature (+11 more)

### Community 122 - "User Booking Sequence"
Cohesion: 0.26
Nodes (16): BookingConfirmation page + OrderBloc, Bookings (appointments tab), CreateOrderEvent, GloUp API (/user/app/v2), GloUp Booking + Payment Sequence Diagram, OrderBloc, PaymentFailedEvent, POST cancel-pending-order (+8 more)

### Community 123 - "Login Page"
Cohesion: 0.11
Nodes (11): authBloc, createState, dispose, _formKey, _isLoading, LoginPage, _LoginPageContent, _LoginPageContentState (+3 more)

### Community 124 - "Coupon Remote Datasource"
Cohesion: 0.12
Nodes (12): DioClient, FeedbackService, instance, sendFeedback, CouponRemoteDataSource, CouponRemoteDataSourceImpl, dioClient, getActiveCoupons (+4 more)

### Community 125 - "Coupon Repository Impl"
Cohesion: 0.13
Nodes (11): fromJson, toJson, CouponRepositoryImpl, dataSource, getActiveCoupons, networkInfo, CouponRepository, getActiveCoupons (+3 more)

### Community 126 - "Settings"
Cohesion: 0.11
Nodes (13): age, createState, gender, imageUrl, name, onDelete, onEdit, phone (+5 more)

### Community 127 - "Search Bloc"
Cohesion: 0.11
Nodes (14): getNearbySalonsUseCase, _lastCategoryId, _lastGender, _lastLatitude, _lastLimit, _lastLongitude, _lastQuery, _mapFailureToMessage (+6 more)

### Community 128 - "Search Event"
Cohesion: 0.16
Nodes (18): ApplyFiltersEvent, categoryId, ClearSearchEvent, gender, latitude, limit, LoadMoreSalonsEvent, LoadNearbySalonsEvent (+10 more)

### Community 129 - "Salon Details Bottom Bar"
Cohesion: 0.11
Nodes (10): bottomNavAnimation, build, _buildBottomNavBar, highestOfferPercentage, isDarkMode, _profileFromState, salonId, selectedServices (+2 more)

### Community 130 - "User Architecture"
Cohesion: 0.23
Nodes (17): GloUp Backend API (api.v1.gloup.in), Booking path guided view, Image CDN (GCS gloup-images), Booking Confirmation (OrderBloc), Repositories + Dio (DioClient, AuthInterceptor), GloUp User App Architecture Diagram, Firebase FCM (push notifications), Google Maps (Maps + Places) (+9 more)

### Community 131 - "Phone Input Field"
Cohesion: 0.12
Nodes (13): build, controller, createState, _fetchSimData, _formatPhoneNumber, _hasShownDialog, hintText, maxLength (+5 more)

### Community 132 - "Order State"
Cohesion: 0.11
Nodes (17): copyWith, copyWithError, copyWithLoading, copyWithPaymentVerified, copyWithReset, copyWithSuccess, copyWithVerifyError, copyWithVerifyingPayment (+9 more)

### Community 133 - "Favorites Page"
Cohesion: 0.17
Nodes (12): FavoritesBloc, LoadFavoritesEvent, FavoritesState, build, createState, FavoritesPage, _FavoritesPageState, initState (+4 more)

### Community 134 - "Search Remote Datasource"
Cohesion: 0.13
Nodes (15): dioClient, getCarouselBanners, getPopularServices, getTopSalons, _handleDioException, HomeDataSource, HomeDataSourceImpl, dioClient (+7 more)

### Community 135 - "Salon Detail Event"
Cohesion: 0.15
Nodes (11): getSalonDetailsUseCase, _onLoadSalonDetail, _onToggleFavorite, SalonDetailBloc, LoadSalonDetailEvent, props, SalonDetailEvent, salonId (+3 more)

### Community 136 - "Appointment Lifecycle"
Cohesion: 0.21
Nodes (13): addreview endpoint, Booked (payment success; paid), Cancelled (slot + coupon released; terminal), Completed (service done; review due), Confirmed (status update; admin), createorder endpoint, GloUp Appointment Lifecycle Diagram, paymentsuccess endpoint (+5 more)

### Community 137 - "Auth Entity"
Cohesion: 0.14
Nodes (15): fromJson, SendOtpModel, toJson, VerifyOtpModel, AuthEntity, gender, isDetailsFound, isNewUser (+7 more)

### Community 138 - "Social Auth Service"
Cohesion: 0.15
Nodes (14): AppleCredential, authorizationCode, getAppleCredential, getGoogleCredential, _googleClientId, GoogleCredential, _googleSignIn, identityToken (+6 more)

### Community 139 - "Recommended Service Card"
Cohesion: 0.12
Nodes (14): build, discountPercentage, duration, isAdded, name, onAdd, originalPrice, price (+6 more)

### Community 140 - "Category Repository Impl"
Cohesion: 0.14
Nodes (11): CategoryRepositoryImpl, dataSource, getCategories, getCategorySalons, networkInfo, CategoryRepository, getCategories, getCategorySalons (+3 more)

### Community 141 - "Home Entity"
Cohesion: 0.12
Nodes (16): address, categories, distance, id, images, imageUrl, isFavorite, isPremium (+8 more)

### Community 142 - "Presence Heartbeat Service"
Cohesion: 0.12
Nodes (12): didChangeAppLifecycleState, initialize, instance, _interval, onUserLogin, onUserLogout, _restartTimer, _setOnline (+4 more)

### Community 143 - "Location Access Page"
Cohesion: 0.14
Nodes (9): BookingLocationValidator, ensureLocationEnabled, createState, _goToConfirmLocation, _handleAllowLocation, _handleEnterManually, _isLoading, LocationAccessPage (+1 more)

### Community 144 - "Salon Address Formatter"
Cohesion: 0.12
Nodes (15): area, areaAndCity, _capLength, city, _cleanSegment, dedupeFullAddress, hasArea, hasCity (+7 more)

### Community 145 - "Otp Page"
Cohesion: 0.12
Nodes (15): authBloc, _countdownTimer, createState, dispose, _handleResendOtp, initState, _isLoading, _isOtpComplete (+7 more)

### Community 146 - "Appointments Repository Impl"
Cohesion: 0.17
Nodes (9): AppointmentsRepositoryImpl, getAllAppointments, networkInfo, remoteDataSource, AppointmentsRepository, getAllAppointments, call, GetAllAppointmentsUseCase (+1 more)

### Community 147 - "Favorites State"
Cohesion: 0.12
Nodes (15): copyWith, errorMessage, favoritesList, FavoritesListStatus, FavoritesStatus, isFavorite, lastToggledStoreId, lastToggledValue (+7 more)

### Community 148 - "Salon Services Section"
Cohesion: 0.12
Nodes (15): activeServiceCategoryIndex, build, _buildDiscountSeal, _buildServiceCardWithCallback, _buildServiceGenderIcons, _buildServicesSection, _formatDiscountLabel, isDarkMode (+7 more)

### Community 149 - "Map Markers State"
Cohesion: 0.20
Nodes (15): MapMarkersBloc, clusteringEnabled, clusters, MapMarkersEmpty, MapMarkersFailure, MapMarkersInitial, MapMarkersLoaded, MapMarkersLoading (+7 more)

### Community 150 - "Misc (3)"
Cohesion: 0.14
Nodes (6): NetworkInfo, any, hasActiveConnectivity, connectivity, noInternetConnectionMessage, main

### Community 151 - "Interceptor"
Cohesion: 0.13
Nodes (11): _elapsedMs, _formatPayload, _maxBodyChars, onError, onRequest, onResponse, _sanitizeHeaders, _sanitizeValue (+3 more)

### Community 152 - "Risks And Tech Debt"
Cohesion: 0.13
Nodes (15): Provider (LocationProvider, ThemeProvider), location feature, AppLinks uriLinkStream Listener, Non-Functional Requirements, Platform and Accessibility, Resilience and Performance, Security and Privacy Requirements, Risk: Client/Server Billing Drift (+7 more)

### Community 153 - "Salon Details Page Cubit"
Cohesion: 0.13
Nodes (12): calculateStarCounts, getUniqueCategories, sectionKeys, serviceCount, setActiveTab, setCollapsed, setImageIndex, setReviewFilterIndex (+4 more)

### Community 154 - "Attribution Service"
Cohesion: 0.13
Nodes (11): AttributionService, _captureAttributionIfNeeded, initialize, instance, onUserLogin, _parseReferrerString, _parseUri, _prefKeyAttributionData (+3 more)

### Community 155 - "Misc (4)"
Cohesion: 0.15
Nodes (10): _proceedToMainApp, build, _confirm, build, build, build, _navigateToLogin, _navigateToNextScreen (+2 more)

### Community 156 - "Appointments Remote Datasource"
Cohesion: 0.16
Nodes (9): AppointmentsRemoteDataSource, AppointmentsRemoteDataSourceImpl, dioClient, getAllAppointments, _handleDioException, dioClient, getSalonDetails, SalonDetailRemoteDataSource (+1 more)

### Community 157 - "Category State"
Cohesion: 0.13
Nodes (14): categories, CategoryState, CategoryStatus, copyWith, currentPage, errorMessage, hasMoreSalons, isLoadingMoreSalons (+6 more)

### Community 158 - "Onboarding Page"
Cohesion: 0.14
Nodes (13): build, _buildIndicator, createState, _currentPage, dispose, initState, _nextPage, _onboardingBackgrounds (+5 more)

### Community 159 - "Salon Remote Datasource"
Cohesion: 0.14
Nodes (10): android, DefaultFirebaseOptions, ios, dioClient, fromJson, getSalons, _handleDioException, _parseSalonsResponse (+2 more)

### Community 160 - "Reason Prompt Sheet"
Cohesion: 0.14
Nodes (14): build, code, confirmButtonText, createState, label, ReasonOption, ReasonPromptSheet, _ReasonPromptSheetState (+6 more)

### Community 161 - "Profile Model"
Cohesion: 0.14
Nodes (10): fromEntity, fromJson, ProfileModel, toFormData, toJson, ProfileEntity, deleteProfile, getProfile (+2 more)

### Community 162 - "Go Router Navigation"
Cohesion: 0.15
Nodes (13): ADR-0003: go_router for Navigation, App Links (inbound URIs logged only), AppRouter, go_router Navigation, RouteNames, ADR-0007: Firebase Cloud Messaging for Push, Firebase Messaging, flutter_local_notifications (+5 more)

### Community 163 - "C4 Context"
Cohesion: 0.23
Nodes (13): System Overview, GloUp User App (tressy), Customer, C4 Level 1: System Context, Facebook App Events, Google Sign-In / Apple Sign-In, Google Cloud Storage (GloUp images), Google Maps / Places / Geocoding (+5 more)

### Community 164 - "Theme Provider"
Cohesion: 0.14
Nodes (10): isDarkMode, isLightMode, _loadThemeMode, setDarkTheme, setLightTheme, setSystemTheme, setThemeMode, _themeKey (+2 more)

### Community 165 - "App Launch Flow Page"
Cohesion: 0.19
Nodes (7): AppLaunchFlowPage, _bloc, createState, forcedPhase, initState, _openNetworkSettings, main

### Community 166 - "Service Item Widget"
Cohesion: 0.14
Nodes (12): build, imageRadius, imageSize, imageUrl, isDarkMode, itemWidth, labelGap, onTap (+4 more)

### Community 167 - "Location Widget"
Cohesion: 0.15
Nodes (11): address, build, createState, initState, latitude, LocationWidget, _LocationWidgetState, longitude (+3 more)

### Community 168 - "Slot Day Result"
Cohesion: 0.14
Nodes (11): fromJson, SlotModel, toEntity, toJson, holidayReason, holidayType, isHoliday, SlotDayResult (+3 more)

### Community 169 - "C4 Containers"
Cohesion: 0.28
Nodes (12): Data Layer (Models, Repositories, Data Sources), C4 Level 2: Containers, Domain Layer (Entities, Use Cases, Contracts), LocalStorageService, Platform SDKs (FCM, Maps, Razorpay, Sign-in), Presentation Layer (Pages, BLoC/Cubit), clearAll() on Logout, Local Storage and Caching (+4 more)

### Community 170 - "Glossary"
Cohesion: 0.21
Nodes (13): BookingPriceCalculator, Appointment, Coupon, Glossary, Gloup Cash / Wallet Amount, Guest, Original Price / MRP, Partner (+5 more)

### Community 171 - "Home Redesign Requirements"
Cohesion: 0.22
Nodes (13): HomeBloc (shared), Backend work still to build, Category page (Figma 5-2), Home & Discovery redesign requirements, Favorites screen (Figma 67-2), Favourite services (new table + endpoints), Home screen (Figma 3-2), HomeHeader (wallet chip, UNI/SEX) (+5 more)

### Community 172 - "Guest Entity"
Cohesion: 0.15
Nodes (11): GuestModel, age, gender, GuestEntity, guestId, hashCode, isActive, name (+3 more)

### Community 173 - "Date Formatter"
Cohesion: 0.15
Nodes (12): dateFormat, DateFormatter, dateTimeFormat, dayMonthFormat, formatDate, formatDateTime, formatTime, fullDateFormat (+4 more)

### Community 174 - "Guest Bloc"
Cohesion: 0.15
Nodes (7): addGuestUseCase, getAllGuestsUseCase, _onAddGuest, _onLoadGuests, _onSelectGuest, _onUpdateGuest, updateGuestUseCase

### Community 175 - "Category Remote Datasource"
Cohesion: 0.17
Nodes (8): CategoryRemoteDataSource, CategoryRemoteDataSourceImpl, dioClient, getCategories, getCategorySalons, _handleDioException, main, _salon

### Community 176 - "Map Markers Event"
Cohesion: 0.17
Nodes (12): categoryId, gender, isPremium, LoadMapMarkersEvent, MapMarkersEvent, northEastLat, northEastLng, props (+4 more)

### Community 177 - "Custom Search Field"
Cohesion: 0.15
Nodes (9): build, controller, CustomSearchField, hintText, inputAction, inputType, isReadOnly, onTap (+1 more)

### Community 178 - "Map Marker Manager"
Cohesion: 0.17
Nodes (9): clearCache, _createClusterIcon, createClusterMarkers, createIndividualMarkers, dispose, _getClusterSize, _getClusterSizeRange, _iconCache (+1 more)

### Community 179 - "Navigation And Deep Links"
Cohesion: 0.27
Nodes (10): Firebase Cloud Messaging, Navigation and Deep Links, go_router app_router.dart, NotificationRoutes, Cancellation and Pending Review Prompts, Data Flows, flutter_local_notifications (gloup_default_channel), Notifications (+2 more)

### Community 180 - "Build Release Deployment"
Cohesion: 0.18
Nodes (12): Android Signing and Debug Fallback, GitHub Actions CI (ci.yml), Dependency Overrides (google_maps_flutter_android, package_info_plus), Build, Release, and Deployment, Shorebird Releases and Patches, Store Release Checklist, Testing Strategy, Physical-Device E2E Smoke Coverage (+4 more)

### Community 181 - "Architecture (2)"
Cohesion: 0.17
Nodes (12): ADR-0006 Secure storage for access token, ADR-0013 Pending review dismissed per appointment, Facebook App Events, FlutterSecureStorage access token with legacy migration, GloUp User App (tressy), Google Sign-In and Sign in with Apple, Google Cloud Storage images, Google Maps / Places / Geocoding (+4 more)

### Community 182 - "Api Exception"
Cohesion: 0.24
Nodes (10): ApiException, error, message, NetworkException, NotFoundException, ServerException, statusCode, TimeoutException (+2 more)

### Community 183 - "Themes"
Cohesion: 0.17
Nodes (9): authBoxDecoration, borderDecoration, bottomSheetDecoration, containerDecoration, dropDownBoxDecoration, primaryBoxDecorationPurple, primaryCircleDecoration, saloonBoxDecoration (+1 more)

### Community 184 - "App Launch State"
Cohesion: 0.17
Nodes (10): AppLaunchState, copyWith, elapsedSeconds, errorCode, errorMessage, initial, isOfflineReady, localityName (+2 more)

### Community 185 - "Salon Gallery Section"
Cohesion: 0.17
Nodes (9): build, _buildCarousel, carouselHeight, currentImageIndex, isDarkMode, isFullyExpanded, onImageChanged, salonDetail (+1 more)

### Community 186 - "Search Salons Usecase"
Cohesion: 0.17
Nodes (11): call, categoryId, gender, latitude, limit, longitude, page, query (+3 more)

### Community 187 - "Slot Entity"
Cohesion: 0.18
Nodes (8): hashCode, isAvailable, isBlocked, isBooked, operator, salonId, status, time

### Community 188 - "Misc (5)"
Cohesion: 0.29
Nodes (5): ThemeProvider, build, ThemeImageToggle, build, ThemeToggleButton

### Community 189 - "Home Page Test"
Cohesion: 0.20
Nodes (7): ServiceDiscoveryDataSource, ServiceDiscoveryDataSourceImpl, homeBloc, main, Mock, MockServiceDiscoveryDataSource, serviceDiscovery

### Community 190 - "Force Update Strategy"
Cohesion: 0.22
Nodes (11): ADR-0009: Shorebird for Dart Code Updates, Shorebird Code Push Patches, ADR-0010: Force Update Checks, ForceUpdateService, in_app_update, upgrader, ADR-0011: Platform Version Metadata, Platform Version Lines (2.8.14+73 / iOS 2.9.11+72 comment) (+3 more)

### Community 191 - "Networking And Auth"
Cohesion: 0.27
Nodes (9): GloUp Backend API, userauth Header, DioClient, AuthInterceptor, Networking and Authentication, LoggerInterceptor, Presence Heartbeat (/user/app/v2/heartbeat), Integrations (+1 more)

### Community 192 - "Salon Detail Entity (2)"
Cohesion: 0.18
Nodes (10): CarouselBannerEntity, SalonEntity, HomeState, DeleteProfile, DeleteProfileEntity, AmbientEntity, LocationEntity, ReviewEntity (+2 more)

### Community 193 - "Failures"
Cohesion: 0.31
Nodes (10): AuthenticationFailure, AuthorizationFailure, CacheFailure, Failure, message, NetworkFailure, NotFoundFailure, props (+2 more)

### Community 194 - "Category Image Resolver"
Cohesion: 0.18
Nodes (10): apiImageFromJson, CategoryImageResolver, defaultAsset, isAssetPath, isSvgAsset, localAssetForCategory, _namesMatch, networkUrlForCategory (+2 more)

### Community 195 - "App Launch Repository Impl"
Cohesion: 0.18
Nodes (8): checkNetworkReachability, checkServerReachability, connectivity, dioClient, isFirstOpen, localDataSource, markFirstOpenCompleted, resolveCurrentArea

### Community 196 - "Booking Remote Datasource"
Cohesion: 0.20
Nodes (8): BookingRemoteDataSource, BookingRemoteDataSourceImpl, cancelPendingOrder, createOrder, dioClient, _handleDioException, verifyPayment, main

### Community 197 - "Coupon Card"
Cohesion: 0.18
Nodes (10): _ApplyToggle, build, CouponCard, couponCode, disabledReason, discountAmount, discountType, isEnabled (+2 more)

### Community 198 - "Explore State"
Cohesion: 0.18
Nodes (10): copyWith, currentPage, error, ExploreState, hasMore, isLoading, isLoadingMore, props (+2 more)

### Community 199 - "Service Category Model"
Cohesion: 0.18
Nodes (8): all, discountedAmount, fromJson, id, imageUrl, name, searchCategory, ServiceCategoryModel

### Community 200 - "Filter Badges"
Cohesion: 0.20
Nodes (10): build, _buildPill, createState, FilterBadges, _FilterBadgesState, _filters, initialGender, initState (+2 more)

### Community 201 - "Salon Details Shimmers"
Cohesion: 0.18
Nodes (10): buildAboutShimmer, buildAmbientsShimmer, buildCarouselShimmer, buildHeaderShimmer, buildLocationShimmer, buildOpeningHoursShimmer, buildReviewsShimmer, buildServicesShimmer (+2 more)

### Community 202 - "Slot Remote Datasource"
Cohesion: 0.20
Nodes (9): _asList, _asStringKeyedMap, dioClient, getSlotStatus, getStoreHolidays, _handleDioException, _parseSlots, SlotRemoteDataSource (+1 more)

### Community 203 - "Add Rating Dialogue"
Cohesion: 0.18
Nodes (5): AddRatingDialogue, _isSubmitting, reviewController, reviewRating, showAddReviewDialogue

### Community 204 - "Profile Appbar"
Cohesion: 0.20
Nodes (6): build, centerTitle, onBack, preferredSize, ProfileAppBar, title

### Community 205 - "Dio Client"
Cohesion: 0.20
Nodes (6): delete, _dio, _handleDioException, patch, post, put

### Community 206 - "Architecture (3)"
Cohesion: 0.24
Nodes (10): Android release signing (debug fallback), APNs development entitlement (A-02), Audit follow-up register (A-01..A-12), GitHub Actions CI workflow, Android usesCleartextTraffic (A-01), Data inventory and processing, GloUp Customer Mobile App Architecture Overview, Evidence map (+2 more)

### Community 207 - "Analytics Route Observer"
Cohesion: 0.20
Nodes (6): AnalyticsRouteObserver, didPop, didPush, didReplace, mapRouteToScreen, _recordRoute

### Community 208 - "Analytics Tap Tracker"
Cohesion: 0.22
Nodes (8): AnalyticsTapTracker, _AnalyticsTapTrackerState, build, child, createState, _lastTapPosition, _onPointerDown, _recentTapTimes

### Community 209 - "App Version Service"
Cohesion: 0.20
Nodes (7): appVersion, AppVersionService, cleanVersion, initialize, _initialized, platform, _version

### Community 210 - "App Launch Status"
Cohesion: 0.20
Nodes (9): AppLaunchPhase, AppLaunchStateEntity, copyWith, elapsedSeconds, errorCode, errorMessage, isOfflineReady, localityName (+1 more)

### Community 211 - "Auth Remote Datasource"
Cohesion: 0.22
Nodes (8): appleLogin, AuthRemoteDataSource, AuthRemoteDataSourceImpl, dioClient, googleLogin, _handleDioException, sendOtp, verifyOtp

### Community 212 - "Category Event"
Cohesion: 0.20
Nodes (9): categoryId, gender, isLoadMore, latitude, limit, longitude, page, props (+1 more)

### Community 213 - "Misc (6)"
Cohesion: 0.20
Nodes (5): _buildContent, build, build, _buildSalonList, _buildContent

### Community 214 - "Favorites Bloc"
Cohesion: 0.20
Nodes (5): getFavoritesUseCase, _mapFailureToMessage, _onLoadFavorites, _onToggleFavorite, toggleFavoriteUseCase

### Community 215 - "Profile Remote Datasources"
Cohesion: 0.22
Nodes (8): deleteProfile, dioClient, getProfile, _handleDioException, logout, ProfileRemoteDataSource, ProfileRemoteDataSourceImpl, updateProfile

### Community 216 - "Responsive Ellipsis Text"
Cohesion: 0.20
Nodes (7): build, maxLines, ResponsiveEllipsisText, semanticsLabel, style, text, textAlign

### Community 217 - "App Logger"
Cohesion: 0.22
Nodes (6): AppLogger, debug, error, info, _tag, warning

### Community 218 - "App Architecture"
Cohesion: 0.31
Nodes (8): API_BASE_URL Dart Define, Adding a Feature Procedure, ApiException, App Architecture, flutter_bloc State Management, get_it injection_container.dart, main.dart Initialization Sequence, ApiRoutes Endpoint Inventory

### Community 219 - "Home Redesign Requirements (2)"
Cohesion: 0.22
Nodes (9): ApiRoutes endpoint inventory, ADR-0012 fakePrice strikethrough (fallback originalPrice), GloUp Backend API (api.v1.gloup.in), Filters and sorting sheet (Figma 6-2), FilterState model with toRequest(), GET /v2/getbanner (banner text fields gap), HeroBannerCarousel, OfferBadge (+1 more)

### Community 220 - "Architecture Documentation Plan"
Cohesion: 0.25
Nodes (6): docs/architecture target folder layout, Architecture Documentation Plan, Glossary (Gloup Cash, platform fee, fake price, tier discount), Mermaid diagrams, Risks and tech debt doc, Documentation rollout order

### Community 221 - "Strings"
Cohesion: 0.22
Nodes (8): loading, noDataFound, noInternet, sessionManagerInitializeError, Strings, tokenExpired, unauthorized, unauthorizedException

### Community 222 - "String Extensions (2)"
Cohesion: 0.22
Nodes (7): capitalize, formatDobDate, formatSingleDate, getShortMonthName, StringExtension, titleCase, toHoursAndMinutes

### Community 223 - "Image Url Resolver"
Cohesion: 0.22
Nodes (8): _cleanBase, ImageUrlResolver, isAbsoluteUrl, resolveCdnAsset, resolveProfileImage, resolveStoreGallery, resolveStoreImage, resolveTeamMemberImage

### Community 224 - "Guest Remote Datasource"
Cohesion: 0.25
Nodes (7): addGuest, dioClient, getAllGuests, GuestRemoteDataSource, GuestRemoteDataSourceImpl, _handleDioException, updateGuest

### Community 225 - "Order Entity"
Cohesion: 0.22
Nodes (8): OrderModel, amount, bookingDate, currency, OrderEntity, orderId, razorpayOrderId, status

### Community 226 - "Bookings Page (2)"
Cohesion: 0.31
Nodes (8): AppointmentsBloc, AppointmentsEvent, LoadAppointmentsEvent, AppointmentsState, BookingsPage, _BookingsPageState, build, initState

### Community 227 - "Explore Event"
Cohesion: 0.22
Nodes (8): gender, isLoadMore, latitude, limit, longitude, page, props, search

### Community 228 - "Favorites Remote Datasource"
Cohesion: 0.25
Nodes (6): dioClient, FavoritesRemoteDataSource, FavoritesRemoteDataSourceImpl, getFavorites, _handleDioException, toggleFavorite

### Community 229 - "Salon Details Page State"
Cohesion: 0.22
Nodes (8): activeReviewFilterIndex, activeServiceCategoryIndex, activeTabIndex, copyWith, currentImageIndex, isCollapsed, props, selectedServices

### Community 230 - "Offer Badge"
Cohesion: 0.22
Nodes (8): flat, label, OfferBadge, percent, props, serviceName, toJson, tryParse

### Community 231 - "Home Header Test"
Cohesion: 0.22
Nodes (4): gender, _harness, loading, main

### Community 232 - "Architecture (4)"
Cohesion: 0.25
Nodes (8): AuthInterceptor (userauth header), AuthSessionManager, ADR-0003 go_router, ADR-0007 Firebase Cloud Messaging, Firebase Cloud Messaging, go_router app_router, NotificationRoutes, Presence heartbeat service

### Community 233 - "Architecture (5)"
Cohesion: 0.25
Nodes (8): BookingPriceCalculator, Discovery, booking and payment flow, ADR-0008 Razorpay payment gateway, OrderBloc / GuestBloc booking confirmation, Razorpay checkout, GLOWNEW welcome coupon, GET /v2/home/welcome-offer, Welcome offer pop-up (Figma 4-2)

### Community 234 - "Cancellation Policy"
Cohesion: 0.25
Nodes (6): cancellationDeadlineMessage, CancellationPolicy, hoursBeforeAppointment, hoursLabel, lessThanBeforeAppointmentTitle, moreThanBeforeAppointmentTitle

### Community 235 - "Auth Session Manager"
Cohesion: 0.25
Nodes (5): AuthSessionManager, handleSessionExpired, _handling, onSessionExpired, SessionExpiredCallback

### Community 236 - "Force Update Service"
Cohesion: 0.25
Nodes (5): checkAndForceUpdate, ForceUpdateService, _inProgress, _openPlayStoreListing, _playStorePackageId

### Community 237 - "Image Cache Dimensions"
Cohesion: 0.25
Nodes (6): forBox, forLogicalHeight, forLogicalSize, forLogicalWidth, ImageCacheDimensions, maxDimension

### Community 238 - "Coupon Entity"
Cohesion: 0.25
Nodes (7): CouponModel, code, CouponEntity, discountAmount, discountType, id, props

### Community 239 - "Favorite Model"
Cohesion: 0.25
Nodes (7): FavoriteModel, fromJson, message, status, success, toEntity, toJson

### Community 240 - "Favorites List Model"
Cohesion: 0.25
Nodes (7): favorites, FavoritesListModel, fromJson, message, status, success, toJson

### Community 241 - "Custom Rating Bar"
Cohesion: 0.25
Nodes (6): build, CustomRatingBar, iconSize, ignoreGestures, isGradient, rating

### Community 242 - "Appointments State"
Cohesion: 0.29
Nodes (6): cancelled, completed, copyWith, errorMessage, isLoading, upcoming

### Community 243 - "Home Gender Store"
Cohesion: 0.29
Nodes (5): HomeGenderStore, _keyTab, _keyUnisex, load, save

### Community 244 - "Salon Details Action Bar"
Cohesion: 0.29
Nodes (5): build, isCollapsed, isDarkMode, onShare, SalonDetailsActionBar

### Community 245 - "Access Token Migration"
Cohesion: 0.33
Nodes (4): existingSecure, migrateLegacyAccessToken, removeLegacy, true

### Community 246 - "App Launch Repository"
Cohesion: 0.33
Nodes (5): checkNetworkReachability, checkServerReachability, isFirstOpen, markFirstOpenCompleted, resolveCurrentArea

### Community 249 - "Favorites Event"
Cohesion: 0.40
Nodes (5): currentIsFavorite, FavoritesEvent, props, storeId, ToggleFavoriteEvent

### Community 251 - "About You Page (2)"
Cohesion: 0.40
Nodes (4): _ArcPainter, _FemaleIconPainter, _MaleIconPainter, DottedBorderPainter

### Community 252 - "App Analytics Service (2)"
Cohesion: 0.50
Nodes (3): AppAnalyticsService, PresenceHeartbeatService, UserLocationSyncService

## Ambiguous Edges - Review These
- `ForceUpdateService` → `package_info_plus 10.1.0 Dependency Override`  [AMBIGUOUS]
  docs/adr/0014-package-info-plus-pin.md · relation: conceptually_related_to

## Knowledge Gaps
- **3720 isolated node(s):** `ApiRoutes`, `_logTag`, `baseUrl`, `imageBaseUrl`, `bannerImageBaseUrl` (+3715 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 3961 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **9 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Networking and Authentication` connect `Networking And Auth` to `App Architecture`, `Misc (3)`?**
  _High betweenness centrality (0.029) - this node is a cross-community bridge._
- **What connects `ApiRoutes`, `_logTag`, `baseUrl` to the rest of the system?**
  _3720 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `App Size Constants` be split into smaller, more focused modules?**
  _Cohesion score 0.0196078431372549 - nodes in this community are weakly interconnected._
- **Why does `DioClient` connect `Networking And Auth` to `C4 Containers`, `App Architecture`, `Navigation And Deep Links`?**
  _High betweenness centrality (0.019) - this node is a cross-community bridge._
- **Should `Support & Policy Screens` be split into smaller, more focused modules?**
  _Cohesion score 0.028289473684210528 - nodes in this community are weakly interconnected._
- **Why does `DioClient` connect `Coupon Remote Datasource` to `Search Remote Datasource`, `Firebase Push Notifications`, `Review & Confirm Booking`, `Presence Heartbeat Service`, `DI Container & Interceptors`, `Attribution Service`, `Appointments Remote Datasource`, `Salon Remote Datasource`, `Auth Widget Tests`, `Category Remote Datasource`, `App Analytics Service`, `App Launch Repository Impl`, `Booking Remote Datasource`, `User Location Sync Service`, `Review Service`, `Slot Remote Datasource`, `Dio Client`, `About You Page`, `Auth Remote Datasource`, `Profile Remote Datasources`, `Guest Remote Datasource`, `Favorites Remote Datasource`?**
  _High betweenness centrality (0.015) - this node is a cross-community bridge._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `ForceUpdateService` and `package_info_plus 10.1.0 Dependency Override`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._