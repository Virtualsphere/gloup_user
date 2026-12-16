# Location Selection Design Validation & Fix Summary (Figma `135-2`)

**Figma Reference:** `GloUp app for development` → `GloUp Redesign v1` → `03 · Location & permissions` → **`21b Select location — saved & nearby`** (`node-id=135-2`, `390 × 855`)

---

## 1. Visual & UX Issues Identified vs Figma `135-2`

1. **`NEARBY LOCALITIES` card wrapper mismatch:**
   - **Before:** Wrapped rows in a white rounded shadow card (`_Card`).
   - **Figma `21b`:** Renders locality rows **directly on the cool light-gray page surface** separated by hairline dividers.
2. **Missing live salon counts & awkward distance copy:**
   - **Before:** Showed `"1.1 km away"` solely from client-side Google Places `nearbysearch` (`type=locality`), falling back to synthetic `"Location 1..5"` coordinates on failure.
   - **Figma `21b`:** Displays **`1.1 km · 38 salons`** / **`2.4 km · 21 salons`** backed by real salon inventory.
3. **Color, border & pill token drift:**
   - **Before:** Search input, dividers, and chip buttons used darker `AppColors.border` (`#BDBDBD`) and sharp `4px` green badges.
   - **Figma `21b`:** Uses subtle `#E4E7EB` hairlines (`HomeDesignTokens.border`), `HomeDesignTokens.textPrimary` (`#262A30`), `HomeDesignTokens.accentBlue` (`#2E6FA6`), mint-green rounded pill badge (`#E2F5EA` / `#1E824C`), and `1.5px` active card border.
4. **Functional bugs fixed:**
   - **Swapped `city` and `area` on locality selection:** `_buildLocalityRow` previously returned `'city': location['name']` and `'area': location['area']`, inverting city/area in `LocationProvider` and breaking cross-city detection.
   - **Stale async search race:** Rapid typing in the search field lacked a sequence guard against out-of-order Google Places Autocomplete responses.
   - **City alias & whitespace normalization:** `PartnerAddress.city` values in MySQL and legacy names (e.g., `"Bangalore"` vs `"Bengaluru"`, leading/trailing spaces) caused duplicate clusters on backend and false `"Switches city to ..."` warnings on client.

---

## 2. Backend Changes (`Gloup-Test-Backend`, branch `uat`)

### Endpoint: `POST /user/app/v2/location/nearby-localities`
Registered in `src/User/routes/userapproutes.js` (`OptionalUserAuthenticate`, `trackScreen("location")`).

**Request Body:**
```json
{
  "lat": 13.0827,
  "lng": 80.2707,
  "radiusKm": 25,
  "limit": 8,
  "q": "Anna"
}
```

### Clustering & Ranking Algorithm (`getNearbyLocalitiesV2`)
Implemented in `src/core/database/Controller/userDbController.js` and `src/User/middleware/appmiddleware.js`:
1. **Canonical Normalization & Grouping:** Filters active & completed stores (`S.status = 'active' AND S.completion_status = 'completed' AND PA.status = 'active'`) with non-empty `PA.area` and `PA.city`, grouping by `TRIM(LOWER(PA.city)), TRIM(LOWER(PA.area))` so dirty whitespace/casing (`" Kolathur"` vs `"Kolathur"`) merges accurately under `ONLY_FULL_GROUP_BY`.
2. **Spatial Bounding-Box Pre-filter + Spherical Distance:** Computes `(latDelta, lngDelta)` bounding box around `(lat, lng)` adjusted by `cos(lat)`, then enforces exact `ST_Distance_Sphere(PA.location, POINT(lng, lat)) <= radiusMeters`.
3. **Weighted Centroid Calculation:** Computes each locality's centroid `(AVG(latitude), AVG(longitude))` across its active stores and calculates exact WGS-84 Haversine distance (`distanceKm`, rounded to 1 decimal place) from user coordinates.
4. **Adaptive Radius Widening:** If `0` localities match within `radiusKm` (e.g. `25 km`), widens automatically to `100 km` before returning empty.
5. **Deterministic Ranking & Caching:** Scores prefix/city matches when `q` is provided, then sorts by `distanceKm ASC, salonCount DESC, area ASC` and caches in Redis (`cacheAside`, 180s TTL, quantized to `0.01°` grid).

---

## 3. Frontend Architecture & Algorithms (`gloup_user`)

### Pure Geospatial & Ranking Utilities (`lib/features/location/domain/location_algorithms.dart`)
- **`LocationAlgorithms.haversineDistanceKm`:** Pure Dart great-circle distance calculation (independent of platform plugins for unit testing).
- **`LocationAlgorithms.normalizeCityName` / `isSameCity`:** Trims spaces and maps regional aliases (`bangalore` ↔ `bengaluru`, `bombay` ↔ `mumbai`, `madras` ↔ `chennai`, `gurgaon` ↔ `gurugram`, etc.).
- **`LocationAlgorithms.annotateAndRankSavedAddresses`:**
  - Marks active card (`isSelected`) within `50m` (`0.05 km`) of `LocationProvider` coordinates.
  - Evaluates cross-city switch state canonically (`switchesCity`).
  - Computes GPS distance labels (`"0.4 km"`, `"346 km"`).
  - Ranks `isSelected` first, then `Home → Work → Other`, tie-broken by nearest distance.
- **`LocationAlgorithms.extractCityAndArea`:** Keeps `city` and `area` strictly separated across GPS reverse-geocoding, Google Places details, and nearby localities.
- **`LocationAlgorithms.formatCurrentAddressLine` & `formatLocalitySubtitle`:** Formats clean address lines (filtering `+` plus-codes and duplicate segments) and renders `"1.1 km · 38 salons"` (`"1 salon"` singular).
- **`LocationAlgorithms.filterNearbyLocalities`:** Instant client-side prefix/substring filtering while Google Places Autocomplete is debounced (`350ms`) with a monotonic `_searchSeq` guard.

### Data & UI Integration
- **`lib/core/constants/api_routes.dart`:** Registered `ApiRoutes.nearbyLocalities` in `registeredEndpoints` and `_publicDiscoveryPathSuffixes`.
- **`lib/features/location/data/nearby_localities_service.dart`:** Calls `POST /user/app/v2/location/nearby-localities` with graceful fallback to Google Places Nearby Search if offline/empty.
- **`lib/features/location/presentation/pages/location_page.dart`:** Updated to Figma `node-id=135-2` tokens, flat `NEARBY LOCALITIES` layout, hybrid search results, and clean `city`/`area` return contract. *(Note: Retained `Edit / Share / Delete` action pills on all saved cards including cross-city addresses so users can still manage them.)*

---

## 4. Test Coverage Added
- **`test/features/location/location_algorithms_test.dart`:** Unit tests for Haversine distance, city alias matching, compact distance/subtitle formatting, plus-code removal, `city`/`area` extraction, saved-address ranking/annotation, and local search scoring.
- **`test/features/location/location_page_test.dart`:** Widget tests at `390 × 844` verifying Figma `21b` sections, flat nearby locality rows (`"1.1 km · 38 salons"`), non-swapped `{city, area}` return payload on tap, live locality search filtering, and Figma `21d` GPS-off issue card.
- **`test/features/location/add_address_page_test.dart`:** Widget tests at `390 × 844` verifying Figma `21c` overlapping rounded sheet geometry (`Radius.circular(22)`), map pin tooltip, field/chip layout, validation/save flow, and `pickOnly` confirmation mode.

---

## 5. Add / Edit Address Layout Alignment (Figma `136-2` — `21c`)

Updated `lib/features/location/presentation/pages/add_address_page.dart`:
- **Overlapping Rounded Sheet:** Replaced the flat vertical `Column` split with a `Stack` where the white form container (`BorderRadius.vertical(top: Radius.circular(22))`) overlaps the bottom `22px` of the map viewport (`0.34` visible height).
- **Map Floating Controls & Pin:** Sized back button to `40 × 40` (`topInset + 10`, `left: 16`), positioned `"Locate me"` `12px` above the sheet overlap (`bottom: 34`, `right: 16`, `14 × 9` pill padding), added the `24 × 24` translucent outer halo to the concentric map pin, and optically centered the pin in the visible map area.
- **Form Paddings, Margins & Tokens:** Used `HomeDesignTokens` colors/borders (`#262A30`, `#5D636C`, `#2E6FA6`, `#E8F3FC`, `#D1D5DB`), `fromLTRB(16, 22, 16, 16)` sheet padding, `22px` summary-to-field gap, `18px` inter-field gap, `horizontal: 16, vertical: 16` input padding (`12px` corner radius), `"Near Tower Park"` landmark hint, `22px` gap above `"SAVE AS"` (`10px` before pill chips, muted unselected label color), and `fromLTRB(16, 10, 16, 24 + bottom)` padding on the `52px` `"Save address"` CTA.
