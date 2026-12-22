import 'dart:math' as math;
import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:tressy/features/bookings/presentation/widgets/booking_formatters.dart';
import 'package:tressy/shared/widgets/voice_search_sheet.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/utils/category_image_resolver.dart';
import 'package:tressy/core/utils/duration_utils.dart';
import 'package:tressy/core/utils/image_url_resolver.dart';
import 'package:tressy/core/utils/json_parse.dart';
import 'package:tressy/features/category/domain/entities/category_entity.dart';
import 'package:tressy/features/category/presentation/bloc/category_bloc.dart';
import 'package:tressy/features/category/presentation/bloc/category_event.dart';
import 'package:tressy/features/category/presentation/bloc/category_state.dart';
import 'package:tressy/features/home/data/datasources/service_discovery_datasource.dart';
import 'package:tressy/features/home/data/home_gender_store.dart';
import 'package:tressy/features/home/data/models/service_category_model.dart';
import 'package:tressy/features/home/domain/entities/filter_state.dart';
import 'package:tressy/features/home/domain/entities/home_gender.dart';
import 'package:tressy/features/home/presentation/widgets/filters_sheet.dart';
import 'package:tressy/features/home/presentation/widgets/home_salon_card.dart';
import 'package:tressy/features/home/presentation/widgets/home_sort_sheet.dart';
import 'package:tressy/features/home/presentation/widgets/salon_list_header.dart';
import 'package:tressy/features/salon_search/presentation/bloc/search_bloc.dart';
import 'package:tressy/features/salon_search/presentation/bloc/search_event.dart';
import 'package:tressy/features/salon_search/presentation/bloc/search_state.dart';
import 'package:tressy/features/salon_search/presentation/widgets/search_shimmer.dart';
import 'package:tressy/shared/domain/entities/salon_entity.dart';
import 'package:tressy/shared/domain/usecases/get_salons_usecase.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/widgets/category_image.dart';

enum _SuggestionScope { all, services, salons, areas, categories }

enum _SearchResultTab { services, salons }

class _SearchServiceItem {
  final int serviceId;
  final String serviceName;
  final double amount;
  final double discountedAmount;
  final int duration;
  final String serviceFor;
  final int storeId;
  final String storeName;
  final String storeImage;
  final String? categoryName;
  final String categoryImage;
  final double storeRating;
  final double distanceKm;

  /// Salons offering this service (suggestions only; 0 when the API omits it).
  final int salonCount;

  const _SearchServiceItem({
    required this.serviceId,
    required this.serviceName,
    required this.amount,
    required this.discountedAmount,
    required this.duration,
    required this.serviceFor,
    required this.storeId,
    required this.storeName,
    required this.storeImage,
    this.categoryName,
    this.categoryImage = '',
    required this.storeRating,
    required this.distanceKm,
    this.salonCount = 0,
  });

  String get preferredThumbnailUrl =>
      categoryImage.isNotEmpty ? categoryImage : storeImage;

  double get effectivePrice =>
      discountedAmount > 0 ? discountedAmount : amount;

  int get discountPercent {
    if (amount <= 0 || discountedAmount <= 0 || discountedAmount >= amount) {
      return 0;
    }
    return (((amount - discountedAmount) / amount) * 100).round();
  }

  static String _firstStoreImagePath(dynamic rawImages) {
    if (rawImages is List) {
      for (final item in rawImages) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty) return s;
      }
      return '';
    }
    final rawStr = rawImages?.toString().trim() ?? '';
    if (rawStr.isEmpty) return '';
    if (rawStr.startsWith('[')) {
      try {
        final decoded = jsonDecode(rawStr);
        if (decoded is List) {
          for (final item in decoded) {
            final s = item?.toString().trim() ?? '';
            if (s.isNotEmpty) return s;
          }
        }
      } catch (_) {}
    }
    return rawStr.split(',').first.trim();
  }

  static int syntheticIdForSalonService(String salonId, String serviceName) =>
      -((salonId.hashCode ^ serviceName.hashCode).abs() + 1);

  factory _SearchServiceItem.fromSalonDynamic(
    SalonEntity salon,
    Map<String, dynamic> map,
  ) {
    final name = (map['name']?.toString() ?? '').trim();
    final parsedId = JsonParse.toInt(map['id']);
    final serviceId =
        parsedId > 0 ? parsedId : syntheticIdForSalonService(salon.id, name);
    final rawPrice = JsonParse.toDouble(map['price']);
    final rawDisc = JsonParse.toDouble(map['discountedPrice']);
    final rawCatImg = map['categoryImage']?.toString().trim() ?? '';
    final storeImg =
        salon.images.isNotEmpty ? salon.images.first : salon.salonImage;
    return _SearchServiceItem(
      serviceId: serviceId,
      serviceName: name,
      amount: rawPrice > 0 ? rawPrice : rawDisc,
      discountedAmount: rawDisc > 0 ? rawDisc : rawPrice,
      duration: map['duration'] is num
          ? (map['duration'] as num).toInt()
          : DurationUtils.parseMinutes(map['duration']?.toString() ?? '30'),
      serviceFor: map['serviceFor']?.toString() ?? salon.salonType ?? 'unisex',
      storeId: JsonParse.toInt(salon.id),
      storeName: salon.salonName,
      storeImage: storeImg,
      categoryName: map['categoryName']?.toString(),
      categoryImage: rawCatImg.isNotEmpty
          ? ImageUrlResolver.resolveCdnAsset(
              path: rawCatImg,
              imageBaseUrl: ApiRoutes.imageBaseUrl,
            )
          : '',
      storeRating: salon.rating,
      distanceKm: salon.distance,
    );
  }

  factory _SearchServiceItem.fromJson(Map<String, dynamic> json) {
    final storeId = JsonParse.toInt(json['store_id']);
    final firstRawImg = _firstStoreImagePath(json['store_images']);
    final storeImage = firstRawImg.isNotEmpty
        ? ImageUrlResolver.resolveStoreImage(
            path: firstRawImg,
            storeId: storeId.toString(),
            imageBaseUrl: ApiRoutes.imageBaseUrl,
          )
        : '';
    final rawCatImg = json['category_image']?.toString().trim() ?? '';
    final categoryImage = rawCatImg.isNotEmpty
        ? ImageUrlResolver.resolveCdnAsset(
            path: rawCatImg,
            imageBaseUrl: ApiRoutes.imageBaseUrl,
          )
        : '';
    final distM = JsonParse.toDouble(json['distance_m']);
    return _SearchServiceItem(
      serviceId: JsonParse.toInt(json['service_id']),
      serviceName: (json['service_name']?.toString() ?? '').trim(),
      // Struck price as on the salon page: the "fake" MRP when it is higher.
      amount: math.max(JsonParse.toDouble(json['amount']),
          JsonParse.toDouble(json['fake_price'])),
      discountedAmount: JsonParse.toDouble(json['discounted_amount']),
      duration: json['duration'] is num
          ? (json['duration'] as num).toInt()
          : DurationUtils.parseMinutes(json['duration']?.toString() ?? '30'),
      serviceFor: json['service_for']?.toString() ?? 'unisex',
      storeId: storeId,
      storeName: json['store_name']?.toString() ?? '',
      storeImage: storeImage,
      categoryName: json['category_name']?.toString(),
      categoryImage: categoryImage,
      storeRating: JsonParse.toDouble(json['store_rating']),
      distanceKm: distM > 0 ? distM / 1000.0 : 0,
      salonCount: JsonParse.toInt(json['salon_count']),
    );
  }
}

class SalonSearchPage extends StatelessWidget {
  /// Text to search for as soon as the page opens (from voice search on Home).
  final String? initialQuery;

  const SalonSearchPage({super.key, this.initialQuery});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SearchBloc>(
      create: (_) => sl<SearchBloc>(),
      child: _SalonSearchView(initialQuery: initialQuery),
    );
  }
}

class _SalonSearchView extends StatefulWidget {
  final String? initialQuery;

  const _SalonSearchView({this.initialQuery});

  @override
  State<_SalonSearchView> createState() => _SalonSearchViewState();
}

class _SalonSearchViewState extends State<_SalonSearchView> {
  static const _recentKey = 'recent_salon_searches';
  static const _maxRecent = 6;
  static const _fallbackSuggestions = [
    'Haircut',
    'Hair spa',
    'Facial',
    'Massage',
  ];

  /// Figma 07d: suggestions near what was searched ("hydra" -> Hydrafacial,
  /// Facial, Skin clean-up), not the same four every time.
  static List<String> relatedSuggestions(String query) {
    final q = query.toLowerCase();
    bool has(List<String> words) => words.any(q.contains);
    if (has(['hydra', 'facial', 'skin', 'clean', 'glow', 'tan', 'bleach'])) {
      return ['Hydrafacial', 'Facial', 'Skin clean-up', 'De-tan'];
    }
    if (has(['beard', 'shave', 'trim', 'moustache'])) {
      return ['Beard trim', 'Shave', 'Haircut', 'Beard styling'];
    }
    if (has(['nail', 'mani', 'pedi'])) {
      return ['Manicure', 'Pedicure', 'Nail art', 'Gel nails'];
    }
    if (has(['massage', 'spa', 'relax'])) {
      return ['Head massage', 'Body massage', 'Hair spa', 'Foot massage'];
    }
    if (has(['makeup', 'make up', 'bridal', 'party'])) {
      return ['Bridal makeup', 'Party makeup', 'Engagement makeup', 'Facial'];
    }
    if (has(['wax', 'thread', 'brow', 'lip'])) {
      return ['Eyebrow threading', 'Waxing', 'Upper lip', 'Facial'];
    }
    if (has(['hair', 'cut', 'colou', 'color', 'keratin', 'smooth', 'blow'])) {
      return ['Haircut', 'Hair spa', 'Hair colour', 'Keratin'];
    }
    return _fallbackSuggestions;
  }

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  Timer? _debounce;
  FilterState _filters = FilterState.empty;
  List<String> _recentSearches = const [];
  List<ServiceCategoryModel> _popularServices = const [];
  List<SalonEntity> _cachedNearbySalons = const [];
  List<SalonEntity> _salonSuggestions = const [];
  List<_SearchServiceItem> _serviceSuggestions = const [];
  List<_SearchServiceItem> _serviceResults = const [];
  final Map<int, _SearchServiceItem> _cartServices = {};
  _SuggestionScope _suggestionScope = _SuggestionScope.all;
  _SearchResultTab _resultTab = _SearchResultTab.services;
  bool _loadingServices = false;
  bool _isFocused = false;
  bool _hasSubmittedSearch = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (mounted) setState(() => _isFocused = _focusNode.hasFocus);
    });
    _scrollController.addListener(_onScroll);
    _loadRecentSearches();
    _loadPopularServices();
    _loadCategoriesIfNeeded();
    _loadNearbySalons();
    // Typing should work immediately, without tapping the field first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final initial = widget.initialQuery?.trim() ?? '';
      if (initial.isNotEmpty) {
        // Opened from voice search on Home: search what was said.
        _searchController.text = initial;
        _runSearch(initial);
      } else {
        _focusNode.requestFocus();
      }
    });
  }

  Future<void> _searchByVoice() async {
    final spoken = await showVoiceSearch(context);
    if (!mounted || spoken == null || spoken.trim().isEmpty) return;
    _searchController.text = spoken.trim();
    _runSearch(spoken.trim());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String get _query => _searchController.text.trim();

  void _loadCategoriesIfNeeded() {
    final bloc = context.read<CategoryBloc>();
    if (bloc.state.categories.isEmpty) {
      bloc.add(const LoadCategoriesEvent());
    }
  }

  Future<void> _loadRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_recentKey) ?? const [];
      if (mounted) setState(() => _recentSearches = saved);
    } catch (_) {}
  }

  Future<void> _saveRecentSearch(String term) async {
    final clean = term.trim();
    if (clean.isEmpty) return;
    final next = [
      clean,
      ..._recentSearches.where((s) => s.toLowerCase() != clean.toLowerCase()),
    ].take(_maxRecent).toList();
    if (mounted) setState(() => _recentSearches = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_recentKey, next);
    } catch (_) {}
  }

  Future<void> _clearRecentSearches() async {
    if (mounted) setState(() => _recentSearches = const []);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_recentKey);
    } catch (_) {}
  }

  Future<void> _loadPopularServices() async {
    try {
      final gender = HomeGenderStore.load();
      final sex = gender.tab == HomeGenderTab.female ? 'female' : 'male';
      final items =
          await sl<ServiceDiscoveryDataSource>().getTopCategories(sex: sex);
      if (mounted) {
        setState(() => _popularServices = items.take(4).toList());
      }
    } catch (_) {}
  }

  void _loadNearbySalons() {
    final loc = context.read<LocationProvider>();
    context.read<SearchBloc>().add(
          LoadNearbySalonsEvent(
            latitude: loc.latitude,
            longitude: loc.longitude,
            limit: 10,
          ),
        );
  }

  void _runSearch(String raw, {bool saveRecent = true}) {
    final q = raw.trim();
    if (q.isEmpty) {
      setState(() {
        _hasSubmittedSearch = false;
        _serviceResults = const [];
      });
      _loadNearbySalons();
      return;
    }
    if (saveRecent) _saveRecentSearch(q);
    setState(() {
      _hasSubmittedSearch = true;
      _loadingServices = true;
    });
    final loc = context.read<LocationProvider>();
    context.read<SearchBloc>().add(
          SearchSalonsEvent(
            latitude: loc.latitude,
            longitude: loc.longitude,
            query: q,
            limit: 20,
            filters: _filters.toRequest(),
          ),
        );
    _fetchServiceResults(q);
  }

  Future<List<_SearchServiceItem>> _queryServicesApi(
    String q, {
    int limit = 20,
  }) async {
    try {
      final loc = context.read<LocationProvider>();
      final gender = HomeGenderStore.load();
      final sex = gender.tab == HomeGenderTab.female ? 'female' : 'male';
      final response = await sl<DioClient>().get(
        ApiRoutes.searchServices,
        queryParameters: {
          'q': q,
          'lat': loc.latitude,
          'lng': loc.longitude,
          'gender': sex,
          'limit': limit,
          'page': 1,
        },
      );
      final data = response.data;
      if (data is Map<String, dynamic> && data['success'] == true) {
        final rawList = (data['data']?['services'] as List?) ?? const [];
        return rawList
            .whereType<Map<String, dynamic>>()
            .map(_SearchServiceItem.fromJson)
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  Future<void> _fetchSuggestions(String q) async {
    final loc = context.read<LocationProvider>();
    final itemsFuture = _queryServicesApi(q, limit: 4);
    final salonsFuture = sl<GetSalonsUseCase>().callPage(
      GetSalonsParams(
        latitude: loc.latitude,
        longitude: loc.longitude,
        search: q,
        limit: 5,
        page: 1,
      ),
    );
    final items = await itemsFuture;
    final salonsResult = await salonsFuture;
    if (!mounted || _query != q) return;
    final remoteSalons = salonsResult.fold(
      (_) => const <SalonEntity>[],
      (p) => p.salons,
    );
    setState(() {
      _serviceSuggestions = items;
      _salonSuggestions = remoteSalons;
    });
  }

  Future<void> _fetchServiceResults(String q) async {
    final items = await _queryServicesApi(q, limit: 25);
    if (!mounted) return;
    setState(() {
      _serviceResults = items;
      _loadingServices = false;
      if (items.isEmpty) {
        _resultTab = _SearchResultTab.salons;
      }
    });
  }

  void _toggleCartService(_SearchServiceItem item) {
    setState(() {
      if (_cartServices.containsKey(item.serviceId)) {
        _cartServices.remove(item.serviceId);
      } else {
        if (_cartServices.isNotEmpty &&
            _cartServices.values.first.storeId != item.storeId) {
          _cartServices.clear();
        }
        _cartServices[item.serviceId] = item;
      }
    });
  }

  void _onQueryChanged(String value) {
    setState(() {
      _hasSubmittedSearch = false;
    });
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _serviceSuggestions = const [];
        _salonSuggestions = const [];
        _serviceResults = const [];
      });
      _loadNearbySalons();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 280), () {
      if (mounted && _searchController.text.trim() == trimmed) {
        _fetchSuggestions(trimmed);
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final remaining = _scrollController.position.maxScrollExtent -
        _scrollController.position.pixels;
    if (remaining <= 200) {
      final state = context.read<SearchBloc>().state;
      if (state is SearchLoaded && state.hasMore) {
        context
            .read<SearchBloc>()
            .add(LoadMoreSalonsEvent(nextPage: state.currentPage + 1));
      }
    }
  }

  Future<int?> _countForFilter(FilterState draft) async {
    final loc = context.read<LocationProvider>();
    final result = await sl<GetSalonsUseCase>().callPage(
      GetSalonsParams(
        latitude: loc.latitude,
        longitude: loc.longitude,
        limit: 1,
        page: 1,
        search: _query.isEmpty ? null : _query,
        filters: draft.toRequest(),
      ),
    );
    return result.fold((_) => null, (p) => p.totalRecords);
  }

  void _onFiltersChanged(FilterState next) {
    if (next == _filters) return;
    setState(() => _filters = next);
    if (_query.isNotEmpty) {
      _runSearch(_query, saveRecent: false);
    }
  }

  Future<void> _openFilters() async {
    final picked = await FiltersSheet.show(
      context,
      initial: _filters,
      countFor: _countForFilter,
      serviceOptions: FiltersSheet.optionsFromCategories(
        context.read<CategoryBloc>().state.categories,
      ),
    );
    if (picked != null) _onFiltersChanged(picked);
  }

  Future<void> _openSort() async {
    final picked = await HomeSortSheet.show(context, _filters.sort);
    if (picked != null) _onFiltersChanged(_filters.copyWith(sort: picked));
  }

  void _openSalon(SalonEntity salon) {
    GoRouter.of(context).push(
      RouteNames.salonDetails,
      extra: {'salonId': salon.id, 'salonName': salon.salonName},
    );
  }

  void _pickTerm(String term) {
    _searchController.text = term;
    _searchController.selection = TextSelection.fromPosition(
      TextPosition(offset: term.length),
    );
    _focusNode.unfocus();
    _runSearch(term);
  }

  /// Opens the `08 Search results` (`Services` tab) view for [term].
  void _pickServiceTerm(String term) {
    _resultTab = _SearchResultTab.services;
    _pickTerm(term);
  }

  int _resolveDynamicServiceId(SalonEntity salon, Map<String, dynamic> map) {
    final parsedId = JsonParse.toInt(map['id']);
    if (parsedId > 0) return parsedId;
    return _SearchServiceItem.syntheticIdForSalonService(
      salon.id,
      map['name']?.toString() ?? '',
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.theme.brightness == Brightness.dark;
    final showInitial = _query.isEmpty && !_hasSubmittedSearch;
    final showSuggestions = _query.isNotEmpty && !_hasSubmittedSearch;

    return BlocListener<SearchBloc, SearchState>(
      listener: (context, state) {
        if (state is SearchLoaded && !state.isSearchActive) {
          _cachedNearbySalons = state.salons;
        }
      },
      child: Scaffold(
        backgroundColor: isDarkMode
            ? AppColors.backgroundDark
            : HomeDesignTokens.pageBackground,
        bottomNavigationBar:
            _cartServices.isNotEmpty ? _buildStickyCartBar() : null,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(isDarkMode),
              Expanded(
                child: BlocBuilder<SearchBloc, SearchState>(
                  builder: (context, state) {
                    if (showInitial) {
                      return _buildInitialContent(state);
                    }
                    if (showSuggestions) {
                      return _buildTypingSuggestions();
                    }
                    if (state is SearchLoading && !_loadingServices) {
                      return SearchShimmer(isDarkMode: isDarkMode);
                    }
                    if (state is SearchFailure && _serviceResults.isEmpty) {
                      return _buildNetworkFailure(state.message);
                    }
                    if (state is SearchEmpty &&
                        !_loadingServices &&
                        _serviceResults.isEmpty) {
                      return _buildNoResults();
                    }
                    if (state is SearchLoaded) {
                      return _buildResults(
                        state.salons,
                        isLoadingMore: false,
                        hasMore: state.hasMore,
                      );
                    }
                    if (state is SearchLoadingMore) {
                      return _buildResults(
                        state.currentSalons,
                        isLoadingMore: true,
                        hasMore: true,
                      );
                    }
                    if (_serviceResults.isNotEmpty) {
                      return _buildResults(const [], isLoadingMore: false);
                    }
                    return SearchShimmer(isDarkMode: isDarkMode);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDarkMode) {
    final surface =
        isDarkMode ? AppColors.surfaceDark : HomeDesignTokens.surface;
    final borderColor = _isFocused
        ? HomeDesignTokens.textSecondary
        : (isDarkMode ? AppColors.borderDark : HomeDesignTokens.border);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        border: Border(
          bottom: BorderSide(
            color: isDarkMode ? AppColors.borderDark : HomeDesignTokens.border,
          ),
        ),
      ),
      padding: EdgeInsets.fromLTRB(8.w, 10.h, 16.w, 12.h),
      child: Row(
        children: [
          IconButton(
            key: const Key('search_back'),
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18.w,
              color: isDarkMode ? Colors.white : HomeDesignTokens.textPrimary,
            ),
            onPressed: () => GoRouter.of(context).pop(),
          ),
          Expanded(
            child: Container(
              height: 44.h,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: borderColor, width: 1),
              ),
              child: TextField(
                key: const Key('search_input'),
                controller: _searchController,
                focusNode: _focusNode,
                textInputAction: TextInputAction.search,
                onChanged: _onQueryChanged,
                onSubmitted: (v) {
                  _focusNode.unfocus();
                  _runSearch(v);
                },
                style: GoogleFonts.inter(
                  fontSize: 14.sp,
                  color:
                      isDarkMode ? Colors.white : HomeDesignTokens.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Search salons or services',
                  hintStyle: GoogleFonts.inter(
                    fontSize: 14.sp,
                    color: HomeDesignTokens.textSecondary,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 20.w,
                    color: HomeDesignTokens.textSecondary,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          key: const Key('search_clear'),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18.w,
                            color: HomeDesignTokens.textSecondary,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            _onQueryChanged('');
                          },
                        )
                      : IconButton(
                          key: const Key('search_mic'),
                          tooltip: 'Search by voice',
                          icon: Icon(
                            Icons.mic_none_rounded,
                            size: 20.w,
                            color: HomeDesignTokens.textSecondary,
                          ),
                          onPressed: _searchByVoice,
                        ),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 11.h),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 07 Search page: Recent searches + Popular services 2x2 + Trending salons
  Widget _buildInitialContent(SearchState state) {
    final trending = state is SearchLoaded
        ? state.salons.take(5).toList()
        : _cachedNearbySalons.take(5).toList();

    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 24.h),
      children: [
        if (_recentSearches.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent searches',
                style: GoogleFonts.inter(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
              GestureDetector(
                key: const Key('recent_clear'),
                onTap: _clearRecentSearches,
                child: Text(
                  'Clear',
                  style: GoogleFonts.inter(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: HomeDesignTokens.accentBlue,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: _recentSearches
                .map(
                  (term) => GestureDetector(
                    onTap: () => _pickTerm(term),
                    child: Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
                      decoration: BoxDecoration(
                        color: HomeDesignTokens.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: HomeDesignTokens.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.history_rounded,
                            size: 14.w,
                            color: HomeDesignTokens.textSecondary,
                          ),
                          SizedBox(width: 6.w),
                          Text(
                            term,
                            style: GoogleFonts.inter(
                              fontSize: 13.sp,
                              color: HomeDesignTokens.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          SizedBox(height: 22.h),
        ],
        if (_popularServices.isNotEmpty) ...[
          Text(
            'Popular services',
            style: GoogleFonts.inter(
              fontSize: 15.sp,
              fontWeight: FontWeight.w700,
              color: HomeDesignTokens.textPrimary,
            ),
          ),
          SizedBox(height: 12.h),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _popularServices.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12.w,
              mainAxisSpacing: 12.h,
              childAspectRatio: 0.98,
            ),
            itemBuilder: (_, index) {
              final item = _popularServices[index];
              final price = item.discountedAmount > 0
                  ? item.discountedAmount
                  : (item.amount ?? 0);
              final resolvedImg = (item.imageUrl ?? '').trim().isNotEmpty
                  ? ImageUrlResolver.resolveCdnAsset(
                      path: item.imageUrl,
                      imageBaseUrl: ApiRoutes.imageBaseUrl,
                    )
                  : '';
              return GestureDetector(
                onTap: () => _pickServiceTerm(item.name),
                child: Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: HomeDesignTokens.surface,
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(color: HomeDesignTokens.border),
                    boxShadow: HomeDesignTokens.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10.r),
                          child: CategoryImage(
                            categoryName: item.searchCategory.isNotEmpty
                                ? item.searchCategory
                                : item.name,
                            imageUrl: resolvedImg,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                          color: HomeDesignTokens.textPrimary,
                        ),
                      ),
                      if (price > 0) ...[
                        SizedBox(height: 2.h),
                        Text(
                          'from ${BookingFormatters.rupees(price)}',
                          style: GoogleFonts.inter(
                            fontSize: 12.sp,
                            color: HomeDesignTokens.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          SizedBox(height: 22.h),
        ],
        if (trending.isNotEmpty) ...[
          Text(
            'Trending salons near you',
            style: GoogleFonts.inter(
              fontSize: 15.sp,
              fontWeight: FontWeight.w700,
              color: HomeDesignTokens.textPrimary,
            ),
          ),
          SizedBox(height: 8.h),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: trending.length,
            itemBuilder: (_, index) => _TrendingSalonRow(
              salon: trending[index],
              onTap: () => _openSalon(trending[index]),
            ),
          ),
        ],
      ],
    );
  }

  /// 07b Search — suggestions while typing
  Widget _buildTypingSuggestions() {
    final qLower = _query.toLowerCase();
    final localMatches = _cachedNearbySalons.where((s) =>
        s.salonName.toLowerCase().contains(qLower) ||
        s.displayAddress.toLowerCase().contains(qLower) ||
        s.categories.any((c) => c.toLowerCase().contains(qLower)));
    final seenIds = <String>{};
    final matchingSalons = <SalonEntity>[
      for (final s in [..._salonSuggestions, ...localMatches])
        if (seenIds.add(s.id)) s,
    ].take(4).toList();

    final categories = context.read<CategoryBloc>().state.categories;
    final matchingCategories = categories
        .where((c) => c.label.toLowerCase().contains(qLower))
        .take(3)
        .toList();

    final city = context.read<LocationProvider>().city;
    final areaLabel =
        city.trim().isNotEmpty ? '$_query in $city' : '$_query near me';

    final scopes = const [
      (_SuggestionScope.all, 'All'),
      (_SuggestionScope.services, 'Services'),
      (_SuggestionScope.salons, 'Salons'),
      (_SuggestionScope.areas, 'Areas'),
      (_SuggestionScope.categories, 'Categories'),
    ];

    final showServices = _suggestionScope == _SuggestionScope.all ||
        _suggestionScope == _SuggestionScope.services;
    final showSalons = _suggestionScope == _SuggestionScope.all ||
        _suggestionScope == _SuggestionScope.salons;
    final showAreas = _suggestionScope == _SuggestionScope.all ||
        _suggestionScope == _SuggestionScope.areas;
    final showCategories = _suggestionScope == _SuggestionScope.all ||
        _suggestionScope == _SuggestionScope.categories;

    return ColoredBox(
      color: HomeDesignTokens.surface,
      child: Column(
        children: [
          SizedBox(
            height: 46.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              itemCount: scopes.length,
              separatorBuilder: (_, __) => SizedBox(width: 8.w),
              itemBuilder: (_, index) {
                final (scope, label) = scopes[index];
                final active = _suggestionScope == scope;
                return GestureDetector(
                  onTap: () => setState(() => _suggestionScope = scope),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 14.w),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active
                          ? HomeDesignTokens.accentBlueBg
                          : HomeDesignTokens.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: active
                            ? HomeDesignTokens.accentBlueBorder
                            : HomeDesignTokens.border,
                      ),
                    ),
                    child: Text(
                      label,
                      style: GoogleFonts.inter(
                        fontSize: 12.sp,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        color: active
                            ? HomeDesignTokens.accentBlue
                            : HomeDesignTokens.textPrimary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1, color: HomeDesignTokens.border),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
              children: [
                if (showServices) ...[
                  _suggestionHeader('SERVICES'),
                  if (_serviceSuggestions.isEmpty)
                    _SuggestionRow(
                      leading: Icon(
                        Icons.search_rounded,
                        size: 18.w,
                        color: HomeDesignTokens.textSecondary,
                      ),
                      title: _query,
                      subtitle: 'Search all matching services',
                      onTap: () => _pickServiceTerm(_query),
                      onPopulate: () => _fillInputOnly(_query),
                    )
                  else
                    for (final s in _serviceSuggestions)
                      _SuggestionRow(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8.r),
                          child: CategoryImage(
                            categoryName: s.categoryName ?? s.serviceName,
                            imageUrl: s.preferredThumbnailUrl,
                            width: 36.w,
                            height: 36.w,
                            fit: BoxFit.cover,
                          ),
                        ),
                        title: s.serviceName,
                        subtitle: [
                          if (s.salonCount > 0)
                            '${s.salonCount} ${s.salonCount == 1 ? 'salon' : 'salons'}'
                          else
                            s.storeName,
                          'from ${BookingFormatters.rupees(s.effectivePrice)}',
                        ].join(' · '),
                        onTap: () => _pickServiceTerm(s.serviceName),
                        onPopulate: () => _fillInputOnly(s.serviceName),
                      ),
                  SizedBox(height: 16.h),
                ],
                if (showSalons && matchingSalons.isNotEmpty) ...[
                  _suggestionHeader('SALONS'),
                  for (final salon in matchingSalons)
                    _SuggestionRow(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8.r),
                        child: CategoryImage(
                          categoryName: salon.categories.isNotEmpty
                              ? salon.categories.first
                              : salon.salonName,
                          imageUrl: salon.images.isNotEmpty
                              ? salon.images.first
                              : salon.salonImage,
                          width: 36.w,
                          height: 36.w,
                          fit: BoxFit.cover,
                        ),
                      ),
                      title: salon.salonName,
                      subtitle: [
                        if (salon.distance > 0)
                          '${salon.distance.toStringAsFixed(1)} km',
                        if (salon.rating > 0)
                          '${salon.rating.toStringAsFixed(1)} ★',
                      ].join(' · '),
                      trailing: _OpenStatusBadge(isOpen: salon.isOpen),
                      onTap: () => _openSalon(salon),
                    ),
                  SizedBox(height: 16.h),
                ],
                if (showAreas) ...[
                  _suggestionHeader('AREAS'),
                  _SuggestionRow(
                    leading: Container(
                      width: 36.w,
                      height: 36.w,
                      decoration: const BoxDecoration(
                        color: HomeDesignTokens.pageBackground,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.location_on_outlined,
                        size: 18.w,
                        color: HomeDesignTokens.textSecondary,
                      ),
                    ),
                    title: areaLabel,
                    subtitle: 'Search nearby salons',
                    onTap: () {
                      _resultTab = _SearchResultTab.salons;
                      _pickTerm(_query);
                    },
                  ),
                  SizedBox(height: 16.h),
                ],
                if (showCategories && matchingCategories.isNotEmpty) ...[
                  _suggestionHeader('CATEGORIES'),
                  for (final cat in matchingCategories)
                    _SuggestionRow(
                      leading: ClipOval(
                        child: CategoryImage(
                          categoryName: cat.label,
                          imageUrl: cat.imageUrl,
                          width: 36.w,
                          height: 36.w,
                          fit: BoxFit.cover,
                        ),
                      ),
                      title: cat.label,
                      subtitle: 'Browse category',
                      onTap: () => GoRouter.of(context).push(
                        RouteNames.category,
                        extra: {
                          'categoryName': cat.label,
                          'categoryId': cat.id,
                        },
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _fillInputOnly(String term) {
    _searchController.text = term;
    _searchController.selection = TextSelection.fromPosition(
      TextPosition(offset: term.length),
    );
    _onQueryChanged(term);
  }

  Widget _suggestionHeader(String label) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 11.sp,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.7,
          color: HomeDesignTokens.textHint,
        ),
      ),
    );
  }

  /// 07c / 08 Search — results with Services/Salons tabs + promoted + cards
  Widget _buildResults(
    List<SalonEntity> salons, {
    required bool isLoadingMore,
    bool hasMore = false,
  }) {
    // Only the first page is loaded while more can be scrolled in: "20+" until
    // the end, so the tab doesn't claim 20 when the filter sheet says 182.
    final countLabel = '${salons.length}${hasMore ? '+' : ''}';
    final promotedIndex = salons.indexWhere((s) => s.isPremium);
    final promoted = promotedIndex >= 0 ? salons[promotedIndex] : null;
    final rest = promoted != null
        ? [
            for (var i = 0; i < salons.length; i++)
              if (i != promotedIndex) salons[i],
          ]
        : salons;

    final showTabs = _serviceResults.isNotEmpty || _loadingServices;

    return Column(
      children: [
        if (showTabs)
          Container(
            color: HomeDesignTokens.surface,
            child: Row(
              children: [
                _buildTabButton(
                  label: 'Services (${_serviceResults.length})',
                  active: _resultTab == _SearchResultTab.services,
                  onTap: () =>
                      setState(() => _resultTab = _SearchResultTab.services),
                ),
                _buildTabButton(
                  label: 'Salons ($countLabel)',
                  active: _resultTab == _SearchResultTab.salons,
                  onTap: () =>
                      setState(() => _resultTab = _SearchResultTab.salons),
                ),
              ],
            ),
          ),
        if (_resultTab == _SearchResultTab.salons || !showTabs)
          Container(
            decoration: const BoxDecoration(
              color: HomeDesignTokens.surface,
              border: Border(
                bottom: BorderSide(color: HomeDesignTokens.border),
              ),
            ),
            padding: EdgeInsets.symmetric(vertical: 10.h),
            child: SalonListHeader(
              showHeading: false,
              showNearestChip: false,
              showGenderChip: true,
              showOpenNowChip: true,
              totalRecords: null,
              filters: _filters,
              onChanged: _onFiltersChanged,
              onSortTap: _openSort,
              onFiltersTap: _openFilters,
            ),
          ),
        Expanded(
          child: (_resultTab == _SearchResultTab.services && showTabs)
              ? _buildServiceResultsList()
              : ListView(
                  controller: _scrollController,
                  padding: EdgeInsets.fromLTRB(
                    16.w,
                    12.h,
                    16.w,
                    _cartServices.isNotEmpty ? 96.h : 24.h,
                  ),
                  children: [
                    Text(
                      '$countLabel ${salons.length == 1 && !hasMore ? 'salon matches' : 'salons match'} "$_query"',
                      style: GoogleFonts.inter(
                        fontSize: 12.sp,
                        color: HomeDesignTokens.textSecondary,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    if (promoted != null) ...[
                      _PromotedSearchCard(
                        salon: promoted,
                        onTap: () => _openSalon(promoted),
                        isServiceAdded: (svc) => _cartServices
                            .containsKey(_resolveDynamicServiceId(promoted, svc)),
                        onServiceTap: _pickServiceTerm,
                        onAddService: (svc) => _toggleCartService(
                          _SearchServiceItem.fromSalonDynamic(promoted, svc),
                        ),
                      ),
                      SizedBox(height: 12.h),
                    ],
                    for (final salon in rest) ...[
                      _StandardSearchCard(
                        salon: salon,
                        onTap: () => _openSalon(salon),
                      ),
                      SizedBox(height: 12.h),
                    ],
                    if (isLoadingMore)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        child:
                            const Center(child: CircularProgressIndicator()),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildTabButton({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 12.h),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active
                    ? HomeDesignTokens.textPrimary
                    : HomeDesignTokens.border,
                width: active ? 2 : 1,
              ),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13.sp,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active
                  ? HomeDesignTokens.textPrimary
                  : HomeDesignTokens.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildServiceResultsList() {
    if (_loadingServices && _serviceResults.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        16.w,
        12.h,
        16.w,
        _cartServices.isNotEmpty ? 96.h : 24.h,
      ),
      itemCount: _serviceResults.length,
      separatorBuilder: (_, __) => SizedBox(height: 12.h),
      itemBuilder: (_, index) {
        final item = _serviceResults[index];
        final isAdded = _cartServices.containsKey(item.serviceId);
        return _ServiceSearchResultCard(
          item: item,
          isAdded: isAdded,
          onToggle: () => _toggleCartService(item),
          onOpenSalon: () => GoRouter.of(context).push(
            RouteNames.salonDetails,
            extra: {'salonId': item.storeId.toString()},
          ),
        );
      },
    );
  }

  Widget _buildStickyCartBar() {
    final first = _cartServices.values.first;
    final total = _cartServices.values
        .fold<double>(0, (sum, item) => sum + item.effectivePrice);
    final count = _cartServices.length;
    return SafeArea(
      top: false,
      child: Container(
        margin: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 12.h),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
        decoration: BoxDecoration(
          color: HomeDesignTokens.textPrimary,
          borderRadius: BorderRadius.circular(14.r),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$count ${count == 1 ? 'service' : 'services'} · ${first.storeName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      color: Colors.white70,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    BookingFormatters.rupees(total),
                    style: GoogleFonts.inter(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () => GoRouter.of(context).push(
                RouteNames.salonDetails,
                extra: {'salonId': first.storeId.toString()},
              ),
              child: Row(
                children: [
                  Text(
                    'Select slot',
                    style: GoogleFonts.inter(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(width: 4.w),
                  Icon(Icons.chevron_right_rounded,
                      size: 18.w, color: Colors.white),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 07d Search — no results
  Widget _buildNoResults() {
    return ColoredBox(
      color: HomeDesignTokens.surface,
      child: ListView(
        padding: EdgeInsets.fromLTRB(20.w, 40.h, 20.w, 24.h),
        children: [
          Center(
            child: Container(
              width: 72.w,
              height: 72.w,
              decoration: const BoxDecoration(
                color: HomeDesignTokens.pageBackground,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.search_rounded,
                size: 32.w,
                color: HomeDesignTokens.textHint,
              ),
            ),
          ),
          SizedBox(height: 16.h),
          Text(
            'No matches for "$_query"',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 16.sp,
              fontWeight: FontWeight.w700,
              color: HomeDesignTokens.textPrimary,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            'Check the spelling or try a broader word.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13.sp,
              color: HomeDesignTokens.textSecondary,
            ),
          ),
          SizedBox(height: 28.h),
          Text(
            'TRY SEARCHING FOR',
            style: GoogleFonts.inter(
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
              color: HomeDesignTokens.textHint,
            ),
          ),
          SizedBox(height: 10.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: relatedSuggestions(_query)
                .map(
                  (term) => GestureDetector(
                    onTap: () => _pickTerm(term),
                    child: Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                      decoration: BoxDecoration(
                        color: HomeDesignTokens.surface,
                        borderRadius: BorderRadius.circular(10.r),
                        border: Border.all(color: HomeDesignTokens.border),
                      ),
                      child: Text(
                        term,
                        style: GoogleFonts.inter(
                          fontSize: 13.sp,
                          color: HomeDesignTokens.textPrimary,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          SizedBox(height: 20.h),
          SizedBox(
            height: 46.h,
            child: OutlinedButton.icon(
              key: const Key('search_explore_city'),
              onPressed: () => GoRouter.of(context).push(
                RouteNames.category,
                extra: const {'categoryName': 'All', 'categoryIndex': 0, 'categoryId': 'all'},
              ),
              icon: Icon(Icons.location_city_rounded, size: 18.w),
              label: Text(
                'Search in ${context.read<LocationProvider>().city}',
                style: GoogleFonts.inter(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: HomeDesignTokens.textPrimary,
                side: const BorderSide(color: HomeDesignTokens.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
            ),
          ),
          SizedBox(height: 28.h),
          BlocBuilder<CategoryBloc, CategoryState>(
            builder: (context, catState) {
              final cats = catState.categories.take(4).toList();
              if (cats.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'POPULAR CATEGORIES',
                    style: GoogleFonts.inter(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.7,
                      color: HomeDesignTokens.textHint,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: cats
                        .map((c) => _CategoryAvatarItem(
                              category: c,
                              onTap: () => GoRouter.of(context).push(
                                RouteNames.category,
                                extra: {
                                  'categoryName': c.label,
                                  'categoryId': c.id,
                                },
                              ),
                            ))
                        .toList(),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// 07e Search — network failure
  Widget _buildNetworkFailure(String message) {
    final offlineSalons = _cachedNearbySalons.take(3).toList();
    return ColoredBox(
      color: HomeDesignTokens.surface,
      child: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    // Figma: one calm message, not the raw "No internet connection".
                    "You're offline · results may be out of date",
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      color: const Color(0xFF4B5563),
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => _runSearch(_query, saveRecent: false),
                  child: Text(
                    'Retry',
                    style: GoogleFonts.inter(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF4B5563),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 44.h),
          Center(
            child: Icon(
              Icons.wifi_off_rounded,
              size: 48.w,
              color: const Color(0xFF9CA3AF),
            ),
          ),
          SizedBox(height: 16.h),
          Text(
            'Search needs a connection',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 16.sp,
              fontWeight: FontWeight.w700,
              color: HomeDesignTokens.textPrimary,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            _query.isNotEmpty
                ? 'We\'ll run "$_query" as soon as you\'re back online.'
                : 'Check your connection and try again.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13.sp,
              color: HomeDesignTokens.textSecondary,
            ),
          ),
          SizedBox(height: 20.h),
          SizedBox(
            height: 46.h,
            child: ElevatedButton(
              key: const Key('search_retry'),
              onPressed: () => _runSearch(_query, saveRecent: false),
              style: ElevatedButton.styleFrom(
                backgroundColor: HomeDesignTokens.textPrimary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              child: Text(
                'Try again',
                style: GoogleFonts.inter(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (offlineSalons.isNotEmpty) ...[
            SizedBox(height: 28.h),
            Text(
              'AVAILABLE OFFLINE',
              style: GoogleFonts.inter(
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.7,
                color: HomeDesignTokens.textHint,
              ),
            ),
            SizedBox(height: 8.h),
            for (final s in offlineSalons) ...[
              _TrendingSalonRow(salon: s, onTap: () => _openSalon(s)),
              const Divider(height: 1, color: HomeDesignTokens.border),
            ],
          ],
        ],
      ),
    );
  }
}

/// Light Open / Closed pill (the dark offer-badge token made "Open" unreadable).
class _OpenStatusBadge extends StatelessWidget {
  final bool? isOpen;
  final String openLabel;
  const _OpenStatusBadge({required this.isOpen, this.openLabel = 'Open'});

  @override
  Widget build(BuildContext context) {
    final open = isOpen != false;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: open ? const Color(0xFFE6F5EC) : const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Text(
        open ? openLabel : 'Closed',
        style: GoogleFonts.inter(
          fontSize: 11.sp,
          fontWeight: FontWeight.w600,
          color: open ? const Color(0xFF1E7E45) : const Color(0xFFD93025),
        ),
      ),
    );
  }
}

class _TrendingSalonRow extends StatelessWidget {
  final SalonEntity salon;
  final VoidCallback onTap;

  const _TrendingSalonRow({required this.salon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final image =
        salon.images.isNotEmpty ? salon.images.first : salon.salonImage;
    final meta = [
      HomeSalonCard.formatGenderLabel(salon.salonType),
      if (salon.distance > 0) '${salon.distance.toStringAsFixed(1)} km',
      if (salon.rating > 0) '${salon.rating.toStringAsFixed(1)} ★',
    ].whereType<String>().join(' · ');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 10.h),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10.r),
              child: CategoryImage(
                categoryName: salon.categories.isNotEmpty
                    ? salon.categories.first
                    : salon.salonName,
                imageUrl: image,
                width: 44.w,
                height: 44.w,
                fit: BoxFit.cover,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    salon.salonName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                      color: HomeDesignTokens.textPrimary,
                    ),
                  ),
                  if (meta.isNotEmpty) ...[
                    SizedBox(height: 2.h),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.sp,
                        color: HomeDesignTokens.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20.w,
              color: HomeDesignTokens.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _PromotedSearchCard extends StatelessWidget {
  final SalonEntity salon;
  final VoidCallback onTap;
  final bool Function(Map<String, dynamic> service)? isServiceAdded;
  final ValueChanged<String>? onServiceTap;
  final ValueChanged<Map<String, dynamic>>? onAddService;

  const _PromotedSearchCard({
    required this.salon,
    required this.onTap,
    this.isServiceAdded,
    this.onServiceTap,
    this.onAddService,
  });

  String _miniServiceImageUrl(Map<String, dynamic> s, int index) {
    final catImg = s['categoryImage']?.toString().trim() ?? '';
    if (ImageUrlResolver.isAbsoluteUrl(catImg)) return catImg;

    final catOrName =
        (s['categoryName'] ?? s['name'] ?? '').toString().trim();
    // Prefer distinct bundled category imagery when no specific category URL
    // was returned by the backend so the 3 cards don't duplicate the salon hero.
    if (catOrName.isNotEmpty &&
        CategoryImageResolver.localAssetForCategory(catOrName) != null) {
      return '';
    }
    if (salon.images.isNotEmpty) {
      return salon.images[index % salon.images.length];
    }
    return salon.salonImage;
  }

  @override
  Widget build(BuildContext context) {
    final services =
        (salon.dynamicServices ?? const <Map<String, dynamic>>[])
            .take(3)
            .toList(growable: false);
    final subtitle = [
      if (salon.displayAddress.trim().isNotEmpty) salon.displayAddress.trim(),
      if (salon.distance > 0) '${salon.distance.toStringAsFixed(1)} km',
      if (salon.categories.isNotEmpty) salon.categories.take(3).join(', '),
    ].join(' · ');

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: HomeDesignTokens.surface,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: HomeDesignTokens.accentBlueBorder,
          width: 1,
        ),
        boxShadow: HomeDesignTokens.salonCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (salon.offerBadge != null) ...[
                Text(
                  salon.offerBadge!.label.toUpperCase(),
                  style: GoogleFonts.inter(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w700,
                    color: HomeDesignTokens.offerGreen,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6.w),
                  child: Text(
                    '·',
                    style: GoogleFonts.inter(
                      fontSize: 11.sp,
                      color: HomeDesignTokens.textHint,
                    ),
                  ),
                ),
              ],
              Container(
                padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.5.h),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5.r),
                  border: Border.all(color: const Color(0xFFD9DDE2)),
                ),
                child: Text(
                  'Promoted',
                  style: GoogleFonts.inter(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: HomeDesignTokens.textHint,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 4.h),
          Row(
            children: [
              Expanded(
                child: Text(
                  salon.salonName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                    color: HomeDesignTokens.textPrimary,
                  ),
                ),
              ),
              if (salon.isOpen != null) ...[
                _OpenStatusBadge(isOpen: salon.isOpen, openLabel: 'Open now'),
                SizedBox(width: 6.w),
              ],
              if (salon.rating > 0)
                Container(
                  height: 22.h,
                  padding: EdgeInsets.symmetric(horizontal: 7.w),
                  decoration: BoxDecoration(
                    color: HomeDesignTokens.ratingPillBg,
                    borderRadius: BorderRadius.circular(7.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        salon.rating.toStringAsFixed(1),
                        style: GoogleFonts.inter(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(width: 3.w),
                      Icon(Icons.star_rounded, size: 11.w, color: Colors.white),
                    ],
                  ),
                ),
            ],
          ),
          if (subtitle.isNotEmpty) ...[
            SizedBox(height: 2.h),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 12.sp,
                color: HomeDesignTokens.textSecondary,
              ),
            ),
          ],
          if (services.isNotEmpty) ...[
            SizedBox(height: 12.h),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i < 2 ? 10.w : 0),
                      child: i < services.length
                          ? _buildMiniServiceItem(services[i], i)
                          : const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
          ],
          SizedBox(height: 12.h),
          SizedBox(
            width: double.infinity,
            height: 42.h,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: HomeDesignTokens.accentBlueBg,
                foregroundColor: HomeDesignTokens.accentBlue,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                ),
              ),
              child: Text(
                'View salon',
                style: GoogleFonts.inter(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniServiceItem(Map<String, dynamic> s, int index) {
    final name = s['name']?.toString() ?? '';
    final discPrice = JsonParse.toDouble(s['discountedPrice']);
    final mrpPrice = JsonParse.toDouble(s['price']);
    final effective = discPrice > 0 ? discPrice : mrpPrice;
    final hasStrike = discPrice > 0 && mrpPrice > discPrice;
    final added = isServiceAdded?.call(s) ?? false;
    final categoryHint = (s['categoryName'] ?? name).toString();
    final imageUrl = _miniServiceImageUrl(s, index);

    return GestureDetector(
      onTap: name.isNotEmpty && onServiceTap != null
          ? () => onServiceTap!(name)
          : onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12.r),
                child: Container(
                  width: double.infinity,
                  height: 84.h,
                  color: const Color(0xFFEEF0F3),
                  child: CategoryImage(
                    categoryName: categoryHint,
                    imageUrl: imageUrl,
                    width: double.infinity,
                    height: 84.h,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              Positioned(
                right: 6.w,
                bottom: 6.h,
                child: GestureDetector(
                  key: Key('promoted_mini_add_$index'),
                  onTap: onAddService != null ? () => onAddService!(s) : null,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 26.w,
                    height: 26.w,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: added ? HomeDesignTokens.textPrimary : Colors.white,
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(
                        color: added
                            ? HomeDesignTokens.textPrimary
                            : HomeDesignTokens.accentBlueBorder,
                      ),
                    ),
                    child: Icon(
                      added ? Icons.check_rounded : Icons.add_rounded,
                      size: 14.w,
                      color: added ? Colors.white : HomeDesignTokens.accentBlue,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 5.h),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: HomeDesignTokens.textPrimary,
            ),
          ),
          SizedBox(height: 2.h),
          Row(
            children: [
              Text(
                effective > 0 ? BookingFormatters.rupees(effective) : '',
                style: GoogleFonts.inter(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: HomeDesignTokens.textPrimary,
                ),
              ),
              if (hasStrike) ...[
                SizedBox(width: 4.w),
                Flexible(
                  child: Text(
                    BookingFormatters.rupees(mrpPrice),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11.sp,
                      color: HomeDesignTokens.textHint,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StandardSearchCard extends StatelessWidget {
  final SalonEntity salon;
  final VoidCallback onTap;

  const _StandardSearchCard({required this.salon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final image =
        salon.images.isNotEmpty ? salon.images.first : salon.salonImage;
    final services = HomeSalonCard.servicesLine(salon);
    final meta = [
      if (salon.distance > 0) '${salon.distance.toStringAsFixed(1)} km',
      if ((salon.salonType ?? '').trim().isNotEmpty) salon.salonType!.trim(),
      if (salon.displayAddress.trim().isNotEmpty && (salon.salonType ?? '').trim().isEmpty)
        salon.displayAddress.trim(),
    ].join(' · ');

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: HomeDesignTokens.surface,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: HomeDesignTokens.border),
          boxShadow: HomeDesignTokens.cardShadow,
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12.r),
              child: CategoryImage(
                categoryName: salon.categories.isNotEmpty
                    ? salon.categories.first
                    : (salon.serviceName ?? salon.salonName),
                imageUrl: image,
                width: 72.w,
                height: 72.w,
                fit: BoxFit.cover,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    salon.salonName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w700,
                      color: HomeDesignTokens.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      if (salon.rating > 0) ...[
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 6.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: HomeDesignTokens.ratingPillBg,
                            borderRadius: BorderRadius.circular(6.r),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                salon.rating.toStringAsFixed(1),
                                style: GoogleFonts.inter(
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 2.w),
                              Icon(Icons.star_rounded,
                                  size: 11.w, color: Colors.white),
                            ],
                          ),
                        ),
                        SizedBox(width: 6.w),
                      ],
                      if (meta.isNotEmpty)
                        Flexible(
                          child: Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12.sp,
                              color: HomeDesignTokens.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (services.isNotEmpty || salon.servicePrice != null) ...[
                    SizedBox(height: 4.h),
                    Text(
                      salon.servicePrice != null
                          ? '${salon.serviceName ?? services} from ${BookingFormatters.rupees(salon.servicePrice!)}'
                          : services,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        color: HomeDesignTokens.textPrimary,
                      ),
                    ),
                  ],
                  if ((salon.nextSlot ?? '').trim().isNotEmpty) ...[
                    SizedBox(height: 2.h),
                    Text(
                      'Next slot ${salon.nextSlot!.trim()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11.sp,
                        color: HomeDesignTokens.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryAvatarItem extends StatelessWidget {
  final CategoryEntity category;
  final VoidCallback onTap;

  const _CategoryAvatarItem({required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 72.w,
        child: Column(
          children: [
            ClipOval(
              child: CategoryImage(
                categoryName: category.label,
                imageUrl: category.imageUrl,
                width: 56.w,
                height: 56.w,
                fit: BoxFit.cover,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              category.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
                color: HomeDesignTokens.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;
  final VoidCallback? onPopulate;

  const _SuggestionRow({
    required this.leading,
    required this.title,
    required this.subtitle,
    this.trailing,
    required this.onTap,
    this.onPopulate,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        child: Row(
          children: [
            leading,
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: HomeDesignTokens.textPrimary,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    SizedBox(height: 2.h),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.sp,
                        color: HomeDesignTokens.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              SizedBox(width: 8.w),
              trailing!,
            ],
            if (onPopulate != null)
              IconButton(
                onPressed: onPopulate,
                icon: Icon(
                  Icons.north_west_rounded,
                  size: 16.w,
                  color: HomeDesignTokens.textSecondary,
                ),
                constraints: const BoxConstraints(),
                padding: EdgeInsets.all(6.w),
              ),
          ],
        ),
      ),
    );
  }
}

class _ServiceSearchResultCard extends StatelessWidget {
  final _SearchServiceItem item;
  final bool isAdded;
  final VoidCallback onToggle;
  final VoidCallback onOpenSalon;

  const _ServiceSearchResultCard({
    required this.item,
    required this.isAdded,
    required this.onToggle,
    required this.onOpenSalon,
  });

  @override
  Widget build(BuildContext context) {
    final lowerGender = item.serviceFor.toLowerCase();
    final isFemale = lowerGender.contains('female');
    final isMale = lowerGender.contains('male') && !isFemale;
    final genderLabel = isFemale ? 'Female' : (isMale ? 'Male' : 'Unisex');
    final genderColor = isFemale
        ? const Color(0xFFDB2777)
        : (isMale ? HomeDesignTokens.accentBlue : HomeDesignTokens.textSecondary);

    final meta = [
      '${item.duration} min',
      item.storeName,
      if (item.distanceKm > 0) '${item.distanceKm.toStringAsFixed(1)} km',
    ].join(' · ');

    final hasStrike = item.discountedAmount > 0 && item.amount > item.discountedAmount;
    final pct = item.discountPercent;

    return GestureDetector(
      onTap: onOpenSalon,
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: HomeDesignTokens.surface,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(
            color: isAdded
                ? HomeDesignTokens.textPrimary
                : HomeDesignTokens.border,
          ),
          boxShadow: HomeDesignTokens.cardShadow,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isFemale
                            ? Icons.female_rounded
                            : (isMale ? Icons.male_rounded : Icons.people_outline_rounded),
                        size: 13.w,
                        color: genderColor,
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        genderLabel,
                        style: GoogleFonts.inter(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          color: genderColor,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    item.serviceName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w700,
                      color: HomeDesignTokens.textPrimary,
                    ),
                  ),
                  SizedBox(height: 3.h),
                  Row(
                    children: [
                      Icon(
                        Icons.access_time_rounded,
                        size: 12.w,
                        color: HomeDesignTokens.textSecondary,
                      ),
                      SizedBox(width: 4.w),
                      Expanded(
                        child: Text(
                          meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12.sp,
                            color: HomeDesignTokens.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  Row(
                    children: [
                      Text(
                        BookingFormatters.rupees(item.effectivePrice),
                        style: GoogleFonts.inter(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w700,
                          color: HomeDesignTokens.textPrimary,
                        ),
                      ),
                      if (hasStrike) ...[
                        SizedBox(width: 6.w),
                        Text(
                          BookingFormatters.rupees(item.amount),
                          style: GoogleFonts.inter(
                            fontSize: 12.sp,
                            color: HomeDesignTokens.textHint,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ],
                      if (pct > 0) ...[
                        SizedBox(width: 6.w),
                        Text(
                          '$pct% off',
                          style: GoogleFonts.inter(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            color: HomeDesignTokens.accentBlue,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            SizedBox(
              width: 92.w,
              height: 86.h,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12.r),
                    child: Container(
                      width: 92.w,
                      height: 68.h,
                      color: const Color(0xFFEEF0F3),
                      child: CategoryImage(
                        categoryName: item.categoryName ?? item.serviceName,
                        imageUrl: item.preferredThumbnailUrl,
                        width: 92.w,
                        height: 68.h,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    child: GestureDetector(
                      onTap: onToggle,
                      child: Container(
                        width: 76.w,
                        height: 30.h,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isAdded
                              ? HomeDesignTokens.textPrimary
                              : HomeDesignTokens.surface,
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(
                            color: isAdded
                                ? HomeDesignTokens.textPrimary
                                : HomeDesignTokens.border,
                          ),
                          boxShadow: HomeDesignTokens.cardShadow,
                        ),
                        child: Text(
                          isAdded ? 'ADDED' : 'ADD +',
                          style: GoogleFonts.inter(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                            color: isAdded
                                ? Colors.white
                                : HomeDesignTokens.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
