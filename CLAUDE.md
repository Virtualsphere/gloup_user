# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Gloup customer app: salon discovery, booking, and payment. Flutter, package name `tressy` (imports are `package:tressy/...`), app ID `com.gloup.userapp`. Only Android and iOS ship; the web and desktop folders are unused scaffolding. The backend, partner app, and admin panel live in other repos. The backend is authoritative for availability, order totals, payment verification, and refunds.

## Commands

```bash
flutter pub get
flutter run                                                  # debug build: talks to UAT (see below)
flutter run --dart-define=API_BASE_URL=http://<lan-ip>:5678  # local backend
flutter analyze --no-fatal-infos
flutter test
flutter test test/features/booking_confirmation/order_bloc_test.dart
flutter test <file> --plain-name "resets to initial state"
dart format <files you changed>
```

CI (`.github/workflows/ci.yml`, on `main` and `develop`) runs `dart format --output=none --set-exit-if-changed .`, analyze, and test, then builds a debug APK and an unsigned iOS release. Analyzer warnings fail CI; infos don't. Many existing files are not `dart format` clean, so format only the files you touch. `dart format .` creates a large unrelated diff.

`graphify-out/` is a committed, generated knowledge graph; see the graphify section at the end for how to use it.

## Environments

- `ApiRoutes.baseUrl` defaults to the **UAT server in debug** (plain HTTP; `flutter test` too) and **production in profile/release**. `--dart-define=API_BASE_URL` overrides both.
- `ApiRoutes.razorpayKey` is a hardcoded **live** key with no test switch, so checkout in a debug build still uses the live key.

## Releases

- Android and iOS have separate version lines. `pubspec.yaml` holds both `version:` lines and the inactive platform's is commented out; they are swapped by hand before each platform's build. Also update the fallback in `AppVersionService`, whose value is sent to the backend as `X-App-Version`.
- Store builds must go through `shorebird release` (`android/fastlane/Fastfile`, lanes `staging` and `production`). A plain `flutter build` has no updater, so its users can never be patched.
- Shorebird patches are Dart-only; plugin or native changes need a store release. `scripts/shorebird_patch_all.sh` has a hardcoded release list, so check it or pass versions explicitly.
- Without `android/key.properties` (or the `KEY_ALIAS`/`KEY_PASSWORD`/`KEYSTORE_PATH`/`STORE_PASSWORD` env vars), release builds silently fall back to debug signing.
- `dependency_overrides` in `pubspec.yaml` are deliberate (map teardown crash; `package_info_plus` breaks Shorebird builds, ADR-0014).

## Architecture

Layered by feature in `lib/features/<name>/{data,domain,presentation}`:

```
Page → Bloc/Cubit → UseCase → Repository (Either<Failure, T>) → RemoteDataSource → DioClient
```

`lib/core` holds app-wide infrastructure and `lib/shared` holds cross-feature salon data plus domain-aware widgets. Home, explore, and category load salons through `shared`'s `GetSalonsUseCase`, and every salon list renders the shared `SalonCard`; extend these rather than adding per-feature variants. Some features are thinner: several `core/services` classes (reviews, feedback, analytics) and a few pages call `sl<DioClient>()` directly.

### Startup order (`main.dart`)

Order matters: storage → session-expired callback → Firebase → local notifications → app version → DI → presence/location/analytics/attribution → FCM. Everything after DI resolves `sl<DioClient>()`.

### DI and BLoC lifetimes (`core/di/injection_container.dart`)

- Lazy singletons: `HomeBloc`, `CategoryBloc`, `FavoritesBloc`, `AppointmentsBloc`. Provide these with `BlocProvider.value`; `BlocProvider(create:)` would close them on dispose. The first three are provided at the root, while `AppointmentsBloc` is provided by `BookingsPage`.
- `ProfileBloc` is registered as a factory but is effectively global (one root instance). Use `context.read<ProfileBloc>()`; `sl<ProfileBloc>()` returns a detached one.
- Other BLoCs are factories created per screen. `ThemeProvider` and `LocationProvider` use `provider`.

### Errors

`DioClient` already converts every `DioException` to an `ApiException` subclass (`NetworkException`, `TimeoutException`, `UnauthorizedException`, ...). Consequences:

- `on DioException` blocks in data sources are dead code.
- A bare `catch (e) { throw ApiException('Unexpected error: ...') }` destroys the typed exception, so the repository's `on NetworkException` branch never runs. Many data sources still do this. New code needs `if (e is ApiException) rethrow;` first (see `slot_remote_datasource.dart`).
- The API also reports failure as HTTP 200 with `success: false`, so check `response.data['success']`.

Repositories start with `leftIfDisconnected(networkInfo)`, then map exceptions to `Failure`s. `order_repository_impl.dart` is the reference.

### Auth and session

The token is sent as a `userauth` header, read synchronously from `LocalStorageService`'s in-memory cache over secure storage. A 401 forces logout only when `ApiRoutes.requiresAuth(uri)` is true. **When adding an endpoint**, define it in `ApiRoutes`, add it to `registeredEndpoints`, and, if it works logged out or is tracking, add its path to `_publicDiscoveryPathSuffixes` or `_trackingPathSuffixes`. Otherwise a 401 on it logs the user out.

There is no router auth guard: `redirect` returns null, and gating is done per screen with `LoginBottomSheet`/`LoginRequiredWidget`.

Login success is handled separately in `login_page.dart`, `otp_page.dart`, and `login_bottom_sheet.dart` (OTP and social). Any new post-login hook must go in all of them; logout hooks go in `ProfileBloc` (logout and delete) and, for forced logout, `AuthInterceptor`.

### Navigation

- `RouteNames` mixes full paths (`home = '/home'`) with bare names (`wallet = 'wallet'`). Bare ones work only with `pushNamed`/`goNamed`; `NotificationRoutes` hardcodes their paths (`'/wallet'`).
- `ContextExtensions` defines `push`, `pop`, `canPop`, and `pushReplacement` over `Navigator`, which clash with go_router's extension when both are imported. Use `pushTo`/`pushToNamed` or `GoRouter.of(context)`.
- Screens pass data as untyped `Map` extras with string keys, so callers and route builders must change together.
- Push payload types and keys are a backend contract resolved in `NotificationRoutes`. App Links only bring the app to the foreground (plus install attribution); they do not navigate.
- Analytics screen names come from ordered substring matching in `AnalyticsRouteObserver.mapRouteToScreen`. Check a new route against it; unmatched routes are silently not recorded.

### Booking flow

`salon_details_bottom_bar` → `slot_booking_page` → `review_confirm_page`, accumulating one `bookingData` map.

- Each of the three steps independently enforces a live GPS fix (`BookingLocationValidator`, null blocks the booking) and valid contact details (`Validators.normalizeIndianMobile`/`normalizeGender`). Change all three together.
- The order is created on the backend, then Razorpay opens, then `VerifyPaymentEvent`. The booking is confirmed only once the state is `isPaymentVerified`. Never auto-retry `createOrder`: `review_confirm_page` reuses a pending order through a request fingerprint and cancels an unverified order on payment failure and on dispose.
- Totals are computed twice: `BookingPriceCalculator` (the amount sent) and `BillingSummaryCard` (the amount shown). GST (5%) and platform fee (₹3) are hardcoded at their call sites. Keep both in sync with each other and with the backend.
- Prices arrive as int, double, or string under several key names. Parse with `BookingPriceCalculator.parseMoney`/`sellingPriceOf`/`listPriceOf`.
- The cancellation window and its copy come from `CancellationPolicy`.

### Location

`LocationProvider` is the *browsing* location: user-chosen or GPS, persisted, defaulting to Chennai. Booking uses a fresh device position from `BookingLocationValidator`, which also overwrites the browsing location. `UserLocationSyncService` reports both to the backend.

### Background reporting

Heartbeat, location, analytics events, attribution, and feedback must never surface errors or block UI. Analytics is a persisted queue flushed every 30 seconds, on backgrounding, and at logout, and only while logged in.

### UI conventions

- Use `AppSizes` (ScreenUtil-scaled, 390×844 design) and `AppColors`. The palette inverts black/white between themes, so prefer theme-aware `context.*` getters (`primaryFill`, `onPrimaryFill`, `appSurface`, `mutedOnSurface`) over raw colors.
- Resolve image paths with `ImageUrlResolver` (the backend returns both full URLs and legacy filenames) and display them with `HdCachedNetworkImage`/`SalonNetworkImage`.
- User messages: `CustomToast` from `shared/widgets/custom_toast.dart`. Durations: `String.formattedDuration`, which also repairs malformed backend values.
- `always_use_package_imports` is enforced (tests use relative imports for `test/helpers`).

## Tests

`bloc_test` and `mocktail`, with shared helpers in `test/helpers`. Widget tests call `registerWidgetTestFallbacks()` and `initWidgetTestStorage()` in `setUpAll` (this mocks secure storage and SharedPreferences), then wrap with `buildTestMaterialApp` or `buildHomePageTestHarness`. Widgets that resolve from `sl` need the dependency registered and unregistered per test (see `home_page_test.dart`). Overflow exceptions printed by `home_page_test` are expected; the test drains them.

## Docs

`docs/ARCHITECTURE.md`, `docs/architecture/`, and `docs/adr/` cover flows, integrations, and decisions. Update the feature catalog and add an ADR for material design changes. They were last reviewed at 2.8.14 and predate some code. Where they disagree, trust the code, in particular on the API base URL default, the 401/logout policy, the startup sequence, and the analytics, location, attribution, and feedback endpoints.

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

Rules:
- When graphify-out/graph.json exists, run `graphify query "<question>"` before your first grep, search or source-file read for a codebase question, and put this rule in every subagent prompt that explores code. Read raw files only for lines the graph or an earlier read already located. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. When the answer is under a Markdown heading, `graphify section "<heading>"` prints that section's text, so the .md need not be opened. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).
- A committed graphify-out/graph.json is rewritten whole on every build, so a large diff to it in a pull request is expected. Do not flag it as churn or suggest skipping the graph rebuild or its hooks.
